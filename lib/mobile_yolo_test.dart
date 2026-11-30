import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MobileYoloTestApp());
}

class MobileYoloTestApp extends StatelessWidget {
  const MobileYoloTestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'LutoReco YOLO Test',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
      ),
      home: const MobileYoloTestPage(),
    );
  }
}

class MobileYoloTestPage extends StatefulWidget {
  const MobileYoloTestPage({super.key});

  @override
  State<MobileYoloTestPage> createState() => _MobileYoloTestPageState();
}

class _MobileYoloTestPageState extends State<MobileYoloTestPage> {
  static const MethodChannel _channel = MethodChannel('lutoreco/native_yolo');

  final ImagePicker _picker = ImagePicker();

  Uint8List? _imageBytes;

  bool _isLoading = false;
  bool _passed = false;

  String _output = 'Select or capture an ingredient photo.';

  Future<void> _runSelfTest() async {
    setState(() {
      _isLoading = true;
      _passed = false;
      _output = 'Running native self-test...';
    });

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'selfTest',
      );

      if (!mounted) return;

      if (result == null) {
        throw StateError('No result returned');
      }

      setState(() {
        _passed = result['success'] == true;

        _output =
            '''
NATIVE SELF-TEST PASSED

Model: ${result['model']}
Runtime: ${result['runtime']}
Device: ${result['device']}

Input: ${result['inputShape']}
Output: ${result['outputShape']}
Classes: ${result['classCount']}

Inference: ${result['inferenceMs']} ms
Total time: ${result['totalMs']} ms
''';
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _passed = false;
        _output = 'SELF-TEST FAILED\n\n$error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _pickAndDetect(ImageSource source) async {
    setState(() {
      _isLoading = true;
      _passed = false;
      _output = 'Selecting image...';
    });

    try {
      final image = await _picker.pickImage(source: source);

      if (image == null) {
        if (!mounted) return;

        setState(() {
          _output = 'No image selected.';
        });

        return;
      }

      if (await image.length() > 25 * 1024 * 1024) {
        throw StateError('Image exceeds the 25 MB limit.');
      }

      final bytes = await image.readAsBytes();

      if (!mounted) return;

      setState(() {
        _imageBytes = bytes;
        _output = 'Detecting ingredients on device...';
      });

      final result = await _channel.invokeMapMethod<String, dynamic>(
        'detectImage',
        {'imageBytes': bytes},
      );

      if (!mounted) return;

      if (result == null) {
        throw StateError('No detection result');
      }

      final ingredients = result['ingredients'] as List? ?? [];

      final detections = result['detections'] as List? ?? [];

      final output = StringBuffer();

      output.writeln('INGREDIENT DETECTION');
      output.writeln('========================');
      output.writeln();

      output.writeln('Image: ${image.name}');
      output.writeln('Device: ${result['device']}');

      output.writeln('Detected objects: ${result['detectionCount']}');

      output.writeln();

      if (ingredients.isEmpty) {
        output.writeln('No recognized ingredients.');
      } else {
        output.writeln('DETECTED INGREDIENTS:');
        output.writeln();

        for (final item in detections) {
          final detection = item as Map;

          final confidence = (detection['confidence'] as num) * 100;

          output.writeln(
            '${detection['name']}: '
            '${confidence.toStringAsFixed(2)}%',
          );
        }

        output.writeln();
        output.writeln('Unique ingredients: ${ingredients.join(', ')}');
      }

      output.writeln();
      output.writeln('Inference: ${result['inferenceMs']} ms');
      output.writeln('Total processing: ${result['totalMs']} ms');

      output.writeln();
      output.writeln('ON-DEVICE INFERENCE COMPLETED');

      setState(() {
        _passed = result['success'] == true;
        _output = output.toString();
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _passed = false;
        _output = 'DETECTION FAILED\n\n$error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('LutoReco YOLO Test')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.document_scanner, size: 52, color: Colors.green),
              const SizedBox(height: 12),
              const Text(
                'On-Device Ingredient Detection',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'YOLO11n • 10 ingredient classes\n'
                'No internet required for detection',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),

              Container(
                height: 240,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: _imageBytes == null
                    ? const Center(
                        child: Icon(
                          Icons.image_outlined,
                          size: 64,
                          color: Colors.grey,
                        ),
                      )
                    : Image.memory(
                        _imageBytes!,
                        fit: BoxFit.contain,
                        cacheWidth: 800,
                      ),
              ),

              const SizedBox(height: 20),

              FilledButton.icon(
                onPressed: _isLoading
                    ? null
                    : () => _pickAndDetect(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Select Ingredient Photo'),
              ),

              const SizedBox(height: 10),

              FilledButton.tonalIcon(
                onPressed: _isLoading
                    ? null
                    : () => _pickAndDetect(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Capture Photo'),
              ),

              const SizedBox(height: 10),

              OutlinedButton.icon(
                onPressed: _isLoading ? null : _runSelfTest,
                icon: const Icon(Icons.bug_report),
                label: const Text('Run Runtime Self-Test'),
              ),

              if (_isLoading) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
              ],

              const SizedBox(height: 20),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SelectableText(
                    _output,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 13,
                      height: 1.5,
                      color: _passed ? Colors.green : null,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
