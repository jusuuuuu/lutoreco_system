import 'package:flutter/material.dart';

import 'api_client.dart';
import 'app_theme.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();

  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _hideCurrent = true;
  bool _hideNew = true;
  bool _hideConfirm = true;

  bool _saving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  // ===================================================
  // PASSWORD REQUIREMENTS
  // ===================================================

  bool get _validLength =>
      _newController.text.runes.length >= 8 &&
      _newController.text.runes.length <= 64;

  bool get _hasUppercase => RegExp(r'[A-Z]').hasMatch(_newController.text);

  bool get _hasLowercase => RegExp(r'[a-z]').hasMatch(_newController.text);

  bool get _hasNumber => RegExp(r'[0-9]').hasMatch(_newController.text);

  bool get _hasSymbol => RegExp(r'[^A-Za-z0-9]').hasMatch(_newController.text);

  String? _validateCurrentPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Current password is required';
    }

    return null;
  }

  String? _validateNewPassword(String? value) {
    final password = value ?? '';

    if (password.isEmpty) {
      return 'New password is required';
    }

    if (!_validLength) {
      return 'Password must be 8–64 characters';
    }

    if (!_hasUppercase) {
      return 'Add at least one uppercase letter';
    }

    if (!_hasLowercase) {
      return 'Add at least one lowercase letter';
    }

    if (!_hasNumber) {
      return 'Add at least one number';
    }

    if (!_hasSymbol) {
      return 'Add at least one symbol';
    }

    if (password == _currentController.text) {
      return 'New password must be different from your current password';
    }

    return null;
  }

  String? _validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your new password';
    }

    if (value != _newController.text) {
      return 'Passwords do not match';
    }

    return null;
  }

  // ===================================================
  // UPDATE PASSWORD
  // ===================================================

  Future<void> _updatePassword() async {
    if (_saving) return;

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    try {
      await ApiClient.changePassword(
        currentPassword: _currentController.text,
        newPassword: _newController.text,
      );

      if (!mounted) return;

      _currentController.clear();
      _newController.clear();
      _confirmController.clear();

      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // ===================================================
  // PASSWORD FIELD
  // ===================================================

  Widget _passwordField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required bool hidden,
    required VoidCallback onToggle,
    required String? Function(String?) validator,
    bool isNewPassword = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.text,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: hidden,
          enabled: !_saving,
          validator: validator,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: TextInputType.visiblePassword,
          onChanged: (_) {
            if (isNewPassword || _errorMessage != null) {
              setState(() {
                _errorMessage = null;
              });
            }
          },
          decoration: InputDecoration(
            hintText: hint,
            errorMaxLines: 3,
            prefixIcon: const Icon(Icons.lock_outline, size: 20),
            suffixIcon: IconButton(
              tooltip: hidden ? 'Show password' : 'Hide password',
              onPressed: _saving ? null : onToggle,
              icon: Icon(
                hidden
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: AppColors.primary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ===================================================
  // PASSWORD REQUIREMENT INDICATORS
  // ===================================================

  Widget _requirement(String label, bool satisfied) {
    final color = satisfied ? AppColors.good : AppColors.textSoft;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            satisfied ? Icons.check_circle : Icons.radio_button_unchecked,
            color: color,
            size: 17,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 13, color: color)),
          ),
        ],
      ),
    );
  }

  Widget _requirementsPanel() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Password requirements',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 8),
          _requirement('8–64 characters', _validLength),
          _requirement('At least one uppercase letter', _hasUppercase),
          _requirement('At least one lowercase letter', _hasLowercase),
          _requirement('At least one number', _hasNumber),
          _requirement('At least one symbol', _hasSymbol),
        ],
      ),
    );
  }

  Widget _errorPanel(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: AppColors.error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: AppColors.error, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  // ===================================================
  // PAGE LAYOUT
  // ===================================================

  @override
  Widget build(BuildContext context) {
    Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Change password')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                child: Padding(
                  padding: EdgeInsets.all(
                    MediaQuery.sizeOf(context).width < 600 ? 16 : 24,
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: AppColors.accentSoft,
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: Icon(
                            Icons.lock_outline,
                            color: AppColors.accent,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Keep your account secure',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Enter your current password and '
                          'choose a new password for your '
                          'LutoReco account.',
                          style: TextStyle(
                            color: AppColors.textSoft,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 28),

                        _passwordField(
                          label: 'Current password',
                          hint: MediaQuery.sizeOf(context).width < 600
                              ? 'Current password'
                              : 'Enter current password',
                          controller: _currentController,
                          hidden: _hideCurrent,
                          validator: _validateCurrentPassword,
                          onToggle: () {
                            setState(() {
                              _hideCurrent = !_hideCurrent;
                            });
                          },
                        ),

                        const SizedBox(height: 22),
                        const Divider(),
                        const SizedBox(height: 22),

                        _passwordField(
                          label: 'New password',
                          hint: 'Enter new password',
                          controller: _newController,
                          hidden: _hideNew,
                          validator: _validateNewPassword,
                          isNewPassword: true,
                          onToggle: () {
                            setState(() {
                              _hideNew = !_hideNew;
                            });
                          },
                        ),

                        const SizedBox(height: 20),

                        _passwordField(
                          label: 'Confirm new password',
                          hint: MediaQuery.sizeOf(context).width < 600
                              ? 'Repeat password'
                              : 'Confirm new password',
                          controller: _confirmController,
                          hidden: _hideConfirm,
                          validator: _validateConfirmPassword,
                          onToggle: () {
                            setState(() {
                              _hideConfirm = !_hideConfirm;
                            });
                          },
                        ),

                        const SizedBox(height: 20),
                        _requirementsPanel(),

                        if (_errorMessage != null) ...[
                          const SizedBox(height: 20),
                          _errorPanel(_errorMessage!),
                        ],

                        const SizedBox(height: 24),

                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                            ),
                            onPressed: _saving ? null : _updatePassword,
                            icon: _saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.verified_user_outlined),
                            label: Text(
                              _saving
                                  ? 'Updating password...'
                                  : 'Update password',
                            ),
                          ),
                        ),

                        const SizedBox(height: 10),

                        SizedBox(
                          width: double.infinity,
                          child: TextButton(
                            onPressed: _saving
                                ? null
                                : () => Navigator.of(context).pop(false),
                            child: const Text('Cancel'),
                          ),
                        ),
                      ],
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
