import 'package:flutter/material.dart';

import 'api_client.dart';
import 'app_theme.dart';

Future<void> showEditProfile(BuildContext context) =>
    _openProfileTool(context, false);
Future<void> showFoodPreferences(BuildContext context) =>
    _openProfileTool(context, true);

Future<void> _openProfileTool(BuildContext context, bool preferences) async {
  final user = ApiClient.currentUser;
  if (user == null || user.role != 'user') {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Please log in again.')));
    return;
  }
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ProfileTool(preferences: preferences, user: user),
  );
  if (!context.mounted || saved != true) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        preferences
            ? 'Food preferences saved.'
            : 'Profile updated successfully.',
      ),
    ),
  );
}

class _ProfileTool extends StatefulWidget {
  final bool preferences;
  final AuthUser user;
  const _ProfileTool({required this.preferences, required this.user});

  @override
  State<_ProfileTool> createState() => _ProfileToolState();
}

class _ProfileToolState extends State<_ProfileTool> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _username;
  final _password = TextEditingController();
  late final Set<String> _meals;
  bool _hidden = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _username = TextEditingController(text: widget.user.username);
    _meals = ApiClient.preferredMeals.toSet();
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.preferences) {
        await ApiClient.saveMealPreferences(_meals.toList());
      } else {
        await ApiClient.updateUsername(_username.text.trim(), _password.text);
      }
      if (!mounted) return;
      _password.clear();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _saving = false;
      });
    }
  }

  Widget _editFields() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextFormField(
        controller: _username,
        enabled: !_saving,
        decoration: const InputDecoration(
          labelText: 'Username',
          hintText: 'Enter your username',
          helperText: '6–20 characters',
          prefixIcon: Icon(Icons.person_outline),
        ),
        validator: (value) {
          final name = value?.trim() ?? '';
          if (name.length < 6 ||
              name.length > 20 ||
              name.contains('@') ||
              name.runes.any((c) => c < 32)) {
            return 'Use 6–20 characters without @ or control characters.';
          }
          return null;
        },
      ),
      const SizedBox(height: 18),
      InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Email address',
          prefixIcon: Icon(Icons.mail_outline),
          suffixIcon: Icon(Icons.lock_outline),
        ),
        child: SelectableText(
          widget.user.email,
          style: TextStyle(color: AppColors.textSoft),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        'Your registered email is protected by email verification.',
        style: TextStyle(fontSize: 12, color: AppColors.textSoft),
      ),
      const SizedBox(height: 18),
      TextFormField(
        controller: _password,
        enabled: !_saving,
        obscureText: _hidden,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(
          labelText: 'Current password',
          hintText: 'Enter your current password',
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            tooltip: _hidden ? 'Show password' : 'Hide password',
            onPressed: _saving
                ? null
                : () => setState(() => _hidden = !_hidden),
            icon: Icon(
              _hidden
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
          ),
        ),
        validator: (value) => value == null || value.isEmpty
            ? 'Enter your current password'
            : null,
      ),
    ],
  );

  Widget _mealFields() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Preferred meal times',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 10),
      for (final meal in const ['Breakfast', 'Lunch', 'Dinner'])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: _meals.contains(meal) ? AppColors.chip : AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: _meals.contains(meal)
                    ? AppColors.primary
                    : AppColors.border,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: CheckboxListTile(
              title: Text(meal),
              secondary: Icon(
                meal == 'Breakfast'
                    ? Icons.coffee_outlined
                    : meal == 'Lunch'
                    ? Icons.wb_sunny_outlined
                    : Icons.dark_mode_outlined,
                color: _meals.contains(meal)
                    ? AppColors.primary
                    : AppColors.textSoft,
              ),
              value: _meals.contains(meal),
              onChanged: _saving
                  ? null
                  : (checked) => setState(() {
                      if (checked == true) {
                        _meals.add(meal);
                      } else {
                        _meals.remove(meal);
                      }
                    }),
            ),
          ),
        ),
      Text(
        'Preferred meals appear first among ingredient-matched recipes. Leave all options unselected for the original order.',
        style: TextStyle(color: AppColors.textSoft, fontSize: 13, height: 1.5),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: _saving ? null : () => setState(_meals.clear),
          child: const Text('Reset preferences'),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return PopScope(
      canPop: !_saving,
      child: Dialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: SizedBox(
          width: 430,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CircleAvatar(
                      radius: 27,
                      backgroundColor: AppColors.accentSoft,
                      child: Icon(
                        widget.preferences
                            ? Icons.restaurant_outlined
                            : Icons.edit_outlined,
                        color: AppColors.accent,
                        size: 26,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    widget.preferences ? 'Food preferences' : 'Edit profile',
                    style: TextStyle(
                      color: AppColors.text,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.preferences
                        ? 'Personalize the dishes recommended to you.'
                        : 'Manage your LutoReco account information.',
                    style: TextStyle(color: AppColors.textSoft),
                  ),
                  const SizedBox(height: 24),
                  if (widget.preferences) _mealFields() else _editFields(),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      _error!,
                      style: TextStyle(color: AppColors.error, fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 22),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            widget.preferences
                                ? 'Save preferences'
                                : 'Save changes',
                          ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(false),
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
