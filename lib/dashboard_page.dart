import 'app_navigation.dart';

import 'package:flutter/foundation.dart';
import 'package:camera/camera.dart' hide XFile;
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api_client.dart';
import 'scan_history.dart';

import 'app_theme.dart';
import 'dish_card.dart';
import 'dish_data.dart';
import 'dish_skeleton.dart';
import 'favorites.dart';
import 'history_page.dart';
import 'login_page.dart';
import 'user_dashboard_shell.dart';
import 'profile_page.dart';
import 'results_page.dart';
import 'logout_confirmation_dialog.dart';

class DashboardPage extends StatefulWidget {
  final int? webTab;

  const DashboardPage({super.key, this.webTab});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _selectedIndex = 0;

  final List<String> _ingredients = [];
  final Set<String> _manualIngredients = {};
  final Map<String, double> _confidence = {};

  // Live dish recommendations loaded from PostgreSQL
  List<DishResult> _topDishes = [];
  bool _loadingDishes = false;
  bool _recommendationFailed = false;
  int _recommendationRequest = 0;

  static const double _sureLevel = 0.8;

  // Photos kept visible before and after scanning (up to 10 at a time)
  final ImagePicker _picker = ImagePicker();
  final List<PickedPhoto> _pickedPhotos = [];
  bool _scanning = false;
  bool _hasScannedOnce = false;
  String? _scanError;
  bool _noIngredientsDetected = false;
  bool _dragging = false;

  CameraController? _cameraController;
  bool _cameraStarting = false;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.webTab ?? 0;
    ApiClient.profileRevision.addListener(_profileChanged);
    Favorites.refresh();
    ScanHistory.refresh();
    _refreshRecommendations();
  }

  @override
  void didUpdateWidget(covariant DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    final tab = widget.webTab;

    if (tab != null && tab != _selectedIndex) {
      _selectTab(tab, fromRouter: true);
    }
  }

  void _profileChanged() {
    if (mounted) {
      _refreshRecommendations();
    }
  }

  @override
  void dispose() {
    ApiClient.profileRevision.removeListener(_profileChanged);
    _cameraController?.dispose();
    super.dispose();
  }

  // Fetches ranked Filipino dishes (with photos, ingredients, and steps) from PostgreSQL
  Future<void> _refreshRecommendations({
    List<int> historyIds = const [],
  }) async {
    final request = ++_recommendationRequest;
    final selected = List<String>.of(_ingredients);
    setState(() {
      _topDishes = [];
      _recommendationFailed = false;
      _loadingDishes = selected.isNotEmpty;
    });
    if (selected.isEmpty) return;
    try {
      final results = await ApiClient.recommend(
        selected,
        historyIds: historyIds,
      );
      if (!mounted || request != _recommendationRequest) return;
      setState(() {
        _topDishes = results;
        _loadingDishes = false;
      });
    } catch (_) {
      if (!mounted || request != _recommendationRequest) return;
      setState(() {
        _loadingDishes = false;
        _recommendationFailed = true;
      });
    }
  }

  void _selectTab(int index, {bool fromRouter = false}) {
    if (!fromRouter &&
        AppNavigation.web?.selectSection('user', index) == true) {
      return;
    }

    if (index == 2 || index == 3) {
      ScanHistory.refresh();
    }

    if (index == 3) {
      Favorites.refresh();
    }

    setState(() {
      _selectedIndex = index;
    });
  }

  Future<void> _logout() async {
    final confirmed = await showLogoutConfirmation(context);

    if (!mounted || !confirmed) return;

    await ApiClient.logout();
    Favorites.clear();
    ScanHistory.clear();

    if (!mounted) return;

    if (AppNavigation.signOut()) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
      (route) => false,
    );
  }

  Future<void> _openCamera() async {
    setState(() => _cameraStarting = true);
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw Exception('No camera found on this device');
      }

      // Prefer rear cameras on mobile devices and
      // front-facing webcams on desktop browsers.
      final mobileDevice =
          defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS;

      final preferredDirection = mobileDevice
          ? CameraLensDirection.back
          : CameraLensDirection.front;

      CameraDescription? preferredCamera;

      for (final camera in cameras) {
        if (camera.lensDirection == preferredDirection) {
          preferredCamera = camera;
          break;
        }
      }

      // Some browsers do not report lens direction.
      // Use descriptive device labels as a fallback.
      if (preferredCamera == null) {
        final pattern = mobileDevice
            ? RegExp(r'\b(back|rear|environment|world)\b', caseSensitive: false)
            : RegExp(r'\b(front|user|facetime)\b', caseSensitive: false);

        for (final camera in cameras) {
          if (pattern.hasMatch(camera.name)) {
            preferredCamera = camera;
            break;
          }
        }
      }

      final selectedCamera = preferredCamera ?? cameras.first;

      final controller = CameraController(
        selectedCamera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _cameraStarting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _cameraStarting = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not open camera: $e')));
    }
  }

  Future<void> _closeCamera() async {
    final controller = _cameraController;
    setState(() => _cameraController = null);
    await controller?.dispose();
  }

  Future<void> _captureAndScan() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    try {
      final picture = await controller.takePicture();
      final bytes = await picture.readAsBytes();

      await _closeCamera();
      if (!mounted) return;

      setState(() {
        _scanError = null;
        _noIngredientsDetected = false;
        _pickedPhotos.add(
          PickedPhoto(bytes: bytes, filename: 'camera_scan.jpg'),
        );
      });

      await _startScan();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Capture failed: $e')));
    }
  }

  // Handles 1 or more picked/dropped photos (up to 10 total) and triggers YOLOv11 scan
  Future<void> _addPhotoFiles(
    List<XFile> files, {
    bool checkType = false,
  }) async {
    if (files.isEmpty) return;

    final remaining = 10 - _pickedPhotos.length;
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum of 10 photos reached.')),
      );
      return;
    }

    const validEndings = ['.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp'];
    final validFiles = checkType
        ? files
              .where((f) => validEndings.any(f.name.toLowerCase().endsWith))
              .toList()
        : files;

    if (validFiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please drop a photo (JPG, PNG, or WEBP)'),
        ),
      );
      return;
    }

    final toAdd = validFiles.take(remaining).toList();
    final loaded = <PickedPhoto>[];
    for (final file in toAdd) {
      loaded.add(
        PickedPhoto(bytes: await file.readAsBytes(), filename: file.name),
      );
    }
    if (!mounted) return;

    setState(() {
      _scanError = null;
      _noIngredientsDetected = false;
      _pickedPhotos.addAll(loaded);
    });

    if (validFiles.length > remaining) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Added up to the 10-photo limit.')),
      );
    }

    await _startScan();
  }

  Future<void> _pickPhoto() async {
    try {
      final files = await _picker.pickMultiImage();
      await _addPhotoFiles(files);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the photo picker')),
      );
    }
  }

  // Scans all visible photos via FastAPI + YOLOv11 and updates PostgreSQL dishes
  Future<void> _startScan() async {
    if (_pickedPhotos.isEmpty) {
      setState(() {
        _scanError = null;
        _noIngredientsDetected = false;
        _ingredients
          ..clear()
          ..addAll(_manualIngredients);
        _confidence.clear();
      });
      await _refreshRecommendations();
      return;
    }

    setState(() {
      _scanning = true;
      _scanError = null;
      _noIngredientsDetected = false;
    });

    try {
      final scanResult = await ApiClient.scanPhotosWithHistory(
        photos: _pickedPhotos,
      );

      if (!mounted) return;

      final detectedMap = scanResult.ingredients;

      setState(() {
        _scanning = false;
        _noIngredientsDetected = detectedMap.isEmpty;
        _hasScannedOnce = true;
        _selectedIndex = 0; // Switch to Home so user sees detected ingredients
        _ingredients
          ..clear()
          ..addAll(_manualIngredients);
        _confidence.clear();

        detectedMap.forEach((key, value) {
          final name = key.toString();
          final conf = (value as num).toDouble();
          if (!_ingredients.contains(name)) {
            _ingredients.add(name);
          }
          final prev = _confidence[name] ?? 0.0;
          if (conf > prev) {
            _confidence[name] = conf;
          }
        });
      });

      AppNavigation.web?.selectSection('user', 0);

      await _refreshRecommendations(historyIds: scanResult.historyIds);

      if (!mounted) return;

      if (ApiClient.currentUser?.role == 'user') {
        await ScanHistory.refresh();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _scanError = 'Could not scan or save your photos. Check your photo and server connection, then try again.';
      });
    }
  }

  void _findDishes() {
    if (_ingredients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one ingredient first')),
      );
      return;
    }

    final selected = List<String>.of(_ingredients);

    AppNavigation.push<void>(
      context,
      'recommendations',
      (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => ResultsPage(ingredients: List.of(selected)),
      ),
    );
  }

  Future<void> _addIngredient() async {
    final controller = TextEditingController();

    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add ingredient'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Example: ginger'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    if (result != null && result.trim().isNotEmpty) {
      final cleaned = result.trim().toLowerCase();
      setState(() {
        _manualIngredients.add(cleaned);
        if (!_ingredients.contains(cleaned)) {
          _ingredients.add(cleaned);
        }
      });
      await _refreshRecommendations();
    }
  }

  double _scoreOf(String item) => _confidence[item] ?? 1.0;

  bool _isSure(String item) => _scoreOf(item) >= _sureLevel;

  Widget _dot(bool sure) {
    final color = sure ? AppColors.good : AppColors.medium;
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: sure ? color : Colors.transparent,
        border: Border.all(color: color, width: 2),
      ),
    );
  }

  Widget _legendItem(bool sure, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _dot(sure),
        const SizedBox(width: 5),
        Text(text, style: TextStyle(fontSize: 13, color: AppColors.textSoft)),
      ],
    );
  }

  Future<void> _checkIngredient(String item) async {
    final percent = (_scoreOf(item) * 100).round();

    final answer = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Check ingredient'),
          content: Text(
            'We are only $percent% sure this is "$item". Is it correct?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Remove'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes, it is correct'),
            ),
          ],
        );
      },
    );

    if (answer == null) return;

    setState(() {
      if (answer) {
        _confidence[item] = 1.0;
      } else {
        _ingredients.remove(item);
        _confidence.remove(item);
        _manualIngredients.remove(item);
      }
    });

    if (!answer) {
      await _refreshRecommendations();
    }
  }

  Widget _ingredientChip(String item) {
    final sure = _isSure(item);
    final percent = (_scoreOf(item) * 100).round();

    return InputChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: sure
                ? 'Sure ($percent%)'
                : 'Not sure ($percent%). Tap to check.',
            child: _dot(sure),
          ),
          const SizedBox(width: 6),
          Text(item),
        ],
      ),
      backgroundColor: AppColors.chip,
      labelStyle: TextStyle(
        color: AppColors.text,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
      side: BorderSide(color: AppColors.primary.withValues(alpha: 0.18)),
      deleteIcon: const Icon(Icons.close, size: 16),
      deleteIconColor: AppColors.textSoft,
      onPressed: sure ? null : () => _checkIngredient(item),
      onDeleted: () async {
        setState(() {
          _ingredients.remove(item);
          _confidence.remove(item);
          _manualIngredients.remove(item);
        });
        await _refreshRecommendations();
      },
    );
  }

  Widget _noDetectionCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.search_off_rounded,
              color: AppColors.accent,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No ingredients detected',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'The scan is complete, but we could not '
                  'recognize any supported ingredients '
                  'in your photos.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: AppColors.textSoft,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Try taking a clearer photo with good '
                  'lighting, upload another image, or '
                  'add ingredients manually.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: AppColors.textSoft,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _addIngredient,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add ingredient manually'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _scanErrorCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: AppColors.error),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'We could not scan your photo',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _scanError ?? '',
                  style: TextStyle(fontSize: 14, color: AppColors.textSoft),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _startScan,
                    child: const Text('Try again'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _uploadBox() {
    return DropTarget(
      onDragEntered: (_) => setState(() => _dragging = true),
      onDragExited: (_) => setState(() => _dragging = false),
      onDragDone: (detail) {
        setState(() => _dragging = false);
        _addPhotoFiles(detail.files, checkType: true);
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
        decoration: BoxDecoration(
          color: _dragging ? AppColors.chip : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _dragging
                ? AppColors.primary
                : AppColors.primary.withValues(alpha: 0.55),
            width: _dragging ? 2.5 : 1.5,
          ),
        ),
        child: Column(
          children: [
            AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              width: 60,
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _dragging ? AppColors.accentSoft : AppColors.chip,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                _dragging
                    ? Icons.file_download_outlined
                    : Icons.photo_camera_outlined,
                size: 30,
                color: _dragging ? AppColors.accent : AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _dragging
                  ? 'Drop your photos here'
                  : 'Scan or upload ingredients',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _dragging
                  ? 'Let go to scan up to 10 photos'
                  : MediaQuery.sizeOf(context).width < 600
                  ? 'Take a photo or choose up to 10 photos from your gallery.'
                  : 'Point your camera, drag and drop, or upload up to 10 photos',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.textSoft),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: _cameraStarting ? null : _openCamera,
                  icon: const Icon(Icons.videocam_outlined, size: 18),
                  label: Text(
                    _cameraStarting ? 'Opening...' : 'Scan with Camera',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _pickPhoto,
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Upload Photos'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _cameraView() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 280,
              child: !kIsWeb && defaultTargetPlatform == TargetPlatform.android
                  ? ColoredBox(
                      color: Colors.black,
                      child: Center(child: CameraPreview(_cameraController!)),
                    )
                  : CameraPreview(_cameraController!),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _closeCamera,
                  icon: const Icon(Icons.close, size: 18),
                  label: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _captureAndScan,
                  icon: const Icon(Icons.camera_alt, size: 18),
                  label: Text(
                    MediaQuery.sizeOf(context).width < 600
                        ? 'Scan now'
                        : 'Capture & Scan',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _photoPreview() {
    final compact = MediaQuery.sizeOf(context).width < 600;
    final photoSize = compact ? 100.0 : 140.0;
    return DropTarget(
      onDragEntered: (_) => setState(() => _dragging = true),
      onDragExited: (_) => setState(() => _dragging = false),
      onDragDone: (detail) {
        setState(() => _dragging = false);
        _addPhotoFiles(detail.files, checkType: true);
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _dragging ? AppColors.chip : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _dragging ? AppColors.primary : AppColors.border,
            width: _dragging ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: photoSize,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _pickedPhotos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final photo = _pickedPhotos[index];
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(
                          photo.bytes,
                          width: photoSize,
                          height: photoSize,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: InkWell(
                          onTap: () async {
                            setState(() => _pickedPhotos.removeAt(index));
                            if (_hasScannedOnce) {
                              await _startScan();
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '${_pickedPhotos.length} / 10 photos added',
              style: TextStyle(fontSize: 13, color: AppColors.textSoft),
            ),
            if (_pickedPhotos.length < 10) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: _cameraStarting ? null : _openCamera,
                    icon: const Icon(Icons.videocam_outlined, size: 18),
                    label: Text(_cameraStarting ? 'Opening...' : 'Camera'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _pickPhoto,
                    icon: const Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 18,
                    ),
                    label: const Text('Add photos'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _scanningView() {
    return [
      Text(
        'Scanning ingredients...',
        style: TextStyle(fontSize: 13, color: AppColors.textSoft),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 70,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.track,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
        ],
      ),
      const SizedBox(height: 18),
      const DishSkeletonGrid(count: 3),
    ];
  }

  Widget _homeTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UserHomeOverview(
                ingredientCount: _ingredients.length,
                matchCount: _topDishes.length,
                loading: _loadingDishes || _scanning,
                onScan: () => _selectTab(1),
              ),
              const SizedBox(height: 24),

              if (_scanning)
                ..._scanningView()
              else ...[
                if (_scanError != null) ...[
                  _scanErrorCard(),
                  const SizedBox(height: 12),
                ] else if (_noIngredientsDetected) ...[
                  _noDetectionCard(),
                  const SizedBox(height: 12),
                ],
                if (_cameraController != null &&
                    _cameraController!.value.isInitialized)
                  _cameraView()
                else if (_pickedPhotos.isNotEmpty)
                  _photoPreview(),
                const SizedBox(height: 18),

                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Detected ingredients',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                    _legendItem(true, 'Sure'),
                    _legendItem(false, 'Not sure'),
                    if (_ingredients.isNotEmpty || _pickedPhotos.isNotEmpty)
                      InkWell(
                        onTap: () {
                          setState(() {
                            _pickedPhotos.clear();
                            _ingredients.clear();
                            _confidence.clear();
                            _manualIngredients.clear();
                            _topDishes = [];
                            _recommendationRequest++;
                            _recommendationFailed = false;
                            _loadingDishes = false;
                            _scanError = null;
                            _noIngredientsDetected = false;
                            _hasScannedOnce = true;
                          });
                        },
                        child: Text(
                          'Clear all',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final item in _ingredients) _ingredientChip(item),
                    ActionChip(
                      label: const Text('+ Add'),
                      backgroundColor: AppColors.accentSoft,
                      labelStyle: TextStyle(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w700,
                      ),
                      side: BorderSide(
                        color: AppColors.accent.withValues(alpha: 0.35),
                      ),
                      onPressed: _addIngredient,
                    ),
                  ],
                ),
                if (_ingredients.any((item) => !_isSure(item))) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Tap an ingredient with an empty dot to check it.',
                    style: TextStyle(fontSize: 13, color: AppColors.textSoft),
                  ),
                ],
                const SizedBox(height: 18),

                Text(
                  'Recommended dishes',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 8),
                if (_loadingDishes)
                  const DishSkeletonGrid(count: 3)
                else if (_recommendationFailed)
                  Column(
                    children: [
                      const Text(
                        'Could not load recipes. Check your connection.',
                      ),
                      TextButton(
                        onPressed: _refreshRecommendations,
                        child: const Text('Retry'),
                      ),
                    ],
                  )
                else if (_topDishes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _ingredients.isEmpty
                          ? 'Add ingredients to see dishes.'
                          : 'No recommended dishes found.',
                      style: TextStyle(color: AppColors.textSoft),
                    ),
                  )
                else
                  DishGrid(results: _topDishes.take(3).toList()),
                const SizedBox(height: 8),

                ElevatedButton(
                  onPressed: _findDishes,
                  child: const Text('See all dishes'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _tip(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 14, color: AppColors.text),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tipsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tips for a good photo',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 12),
            _tip(Icons.wb_sunny_outlined, 'Use good light. Daylight is best.'),
            _tip(
              Icons.grid_view,
              'Spread the ingredients so each one can be seen.',
            ),
            _tip(
              Icons.center_focus_strong_outlined,
              'Hold the camera steady and keep it close.',
            ),
          ],
        ),
      ),
    );
  }

  // The Scan tab: a focused page for scanning or uploading photos
  Widget _scanTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Scan ingredients',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: AppColors.text,
                ),
              ),
              Text(
                'Anong meron sa kusina?',
                style: TextStyle(
                  color: AppColors.accent,
                  fontSize: 15,
                  fontFamily: 'Georgia',
                  fontFamilyFallback: const ['Noto Serif', 'serif'],
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                "Point your camera or upload up to 10 photos of what's in your kitchen.",
                style: TextStyle(color: AppColors.textSoft),
              ),
              const SizedBox(height: 16),
              if (_scanning)
                ..._scanningView()
              else ...[
                if (_scanError != null) ...[
                  _scanErrorCard(),
                  const SizedBox(height: 12),
                ] else if (_noIngredientsDetected) ...[
                  _noDetectionCard(),
                  const SizedBox(height: 12),
                ],
                if (_cameraController != null &&
                    _cameraController!.value.isInitialized)
                  _cameraView()
                else if (_pickedPhotos.isEmpty)
                  _uploadBox()
                else
                  _photoPreview(),
                const SizedBox(height: 18),
                _tipsCard(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);

    final Widget page = switch (_selectedIndex) {
      0 => _homeTab(),
      1 => _scanTab(),
      2 => HistoryPage(onGoHome: () => _selectTab(1)),
      3 => ProfilePage(onLogout: _logout),
      _ => _homeTab(),
    };

    return UserDashboardShell(
      selectedIndex: _selectedIndex,
      username: ApiClient.currentUser?.username ?? 'Home Cook',
      onSelectTab: _selectTab,
      onLogout: _logout,
      content: page,
    );
  }
}
