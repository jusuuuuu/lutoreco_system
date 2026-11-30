import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'app_theme.dart';
import 'dish_image.dart';

Future<bool> showAdminRecipeForm(
  BuildContext context,
  AdminRecipeItem? existing,
) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AdminRecipeForm(existing: existing),
    ) ??
    false;

class _AdminRecipeForm extends StatefulWidget {
  final AdminRecipeItem? existing;
  const _AdminRecipeForm({this.existing});
  @override
  State<_AdminRecipeForm> createState() => _AdminRecipeFormState();
}

class _AdminRecipeFormState extends State<_AdminRecipeForm> {
  late final _name = TextEditingController(
    text: widget.existing?.dishName ?? '',
  );
  late final _category = TextEditingController(
    text: widget.existing?.category ?? 'Main dish',
  );
  late final _description = TextEditingController(
    text: widget.existing?.description ?? '',
  );
  late final _instructions = TextEditingController(
    text: widget.existing?.instructions ?? '',
  );
  late final _main = TextEditingController(
    text: widget.existing?.mainIngredient ?? '',
  );
  late final _ingredients = TextEditingController(
    text: widget.existing?.ingredientsRaw.join('\n') ?? '',
  );
  final _form = GlobalKey<FormState>();
  Uint8List? _image;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [
      _name,
      _category,
      _description,
      _instructions,
      _main,
      _ingredients,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null) return;
      if (await file.length() > 5 * 1024 * 1024) {
        throw Exception('Choose an image up to 5 MB.');
      }
      final bytes = await file.readAsBytes();
      if (mounted) setState(() => _image = bytes);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    if (widget.existing == null && _image == null) {
      setState(() => _error = 'Please choose a dish image.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ingredients = _ingredients.text
          .split('\n')
          .map((x) => x.trim())
          .where((x) => x.isNotEmpty)
          .toList();
      if (widget.existing == null) {
        await ApiClient.createAdminRecipe(
          dishName: _name.text,
          category: _category.text,
          description: _description.text,
          instructions: _instructions.text,
          mainIngredient: _main.text,
          ingredientsRaw: ingredients,
          imageBytes: _image,
        );
      } else {
        await ApiClient.updateAdminRecipe(
          dishId: widget.existing!.dishId,
          dishName: _name.text,
          category: _category.text,
          description: _description.text,
          instructions: _instructions.text,
          mainIngredient: _main.text,
          ingredientsRaw: ingredients,
          imageBytes: _image,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    String title,
    TextEditingController controller, {
    int lines = 1,
    bool mandatory = false,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextFormField(
      controller: controller,
      enabled: !_busy,
      maxLines: lines,
      decoration: InputDecoration(
        labelText:
            MediaQuery.sizeOf(context).width < 600 &&
                title.startsWith('Cooking instructions')
            ? 'Cooking instructions'
            : title,
        helperText:
            MediaQuery.sizeOf(context).width < 600 &&
                title.startsWith('Cooking instructions')
            ? 'One step per line'
            : null,
        alignLabelWithHint: lines > 1,
        filled: true,
        fillColor: AppColors.background,
      ),
      validator: mandatory
          ? (v) => (v ?? '').trim().isEmpty ? 'This field is required.' : null
          : null,
    ),
  );

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final existing = widget.existing;
    final placeholder = Center(
      child: Icon(Icons.image_outlined, color: AppColors.accent, size: 42),
    );
    final image = _image;
    final path = existing?.imageUrl;
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        backgroundColor: AppColors.surface,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: SizedBox(
          width: 540,
          child: SingleChildScrollView(
            padding: EdgeInsets.all(
              MediaQuery.sizeOf(context).width < 600 ? 18 : 24,
            ),
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    existing == null ? 'Add Filipino Dish' : 'Edit Dish',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: ColoredBox(
                        color: AppColors.accentSoft,
                        child: image != null
                            ? Image.memory(
                                image,
                                fit: BoxFit.cover,
                                errorBuilder: (_, error, stack) => placeholder,
                              )
                            : path != null && path.isNotEmpty
                            ? DishImage(
                                path,
                                errorBuilder: (_, error, stack) => placeholder,
                              )
                            : placeholder,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      backgroundColor: AppColors.chip,
                      foregroundColor: AppColors.text,
                      side: BorderSide(color: AppColors.border),
                    ),
                    onPressed: _busy ? null : _pick,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(
                      existing == null
                          ? 'Choose dish image'
                          : 'Choose new image',
                    ),
                  ),
                  Text(
                    'JPG, PNG or WEBP • up to 5 MB',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSoft, fontSize: 12),
                  ),
                  _field('Dish name', _name, mandatory: true),
                  _field('Category', _category, mandatory: true),
                  _field('Description', _description, lines: 2),
                  _field('Main ingredient', _main, mandatory: true),
                  _field(
                    'Ingredients (one per line)',
                    _ingredients,
                    lines: 4,
                    mandatory: true,
                  ),
                  _field(
                    'Cooking instructions (one step per line)',
                    _instructions,
                    lines: 4,
                    mandatory: true,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: AppColors.error)),
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 46),
                    ),
                    onPressed: _busy ? null : _save,
                    child: Text(
                      _busy
                          ? 'Please wait…'
                          : existing == null
                          ? 'Save dish'
                          : 'Update dish',
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
