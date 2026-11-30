import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api_client.dart';
import 'otp_resend_cooldown.dart';
import 'app_theme.dart';

Future<bool> showAdminPasswordChange(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _AdminPasswordDialog(),
    ) ??
    false;

class _AdminPasswordDialog extends StatefulWidget {
  const _AdminPasswordDialog();
  @override
  State<_AdminPasswordDialog> createState() => _AdminPasswordDialogState();
}

class _AdminPasswordDialogState extends State<_AdminPasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  final _otp = TextEditingController();
  final _hidden = [true, true, true];
  String? _challenge;

  late final OtpResendCooldown _resendCooldown = OtpResendCooldown(() {
    if (mounted) setState(() {});
  });
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    _resendCooldown.dispose();
    _otp.dispose();
    super.dispose();
  }

  String? _validatePassword(String? value) {
    final p = value ?? '';
    if (p.runes.length < 8 ||
        p.runes.length > 64 ||
        !RegExp(r'[A-Z]').hasMatch(p) ||
        !RegExp(r'[a-z]').hasMatch(p) ||
        !RegExp(r'[0-9]').hasMatch(p) ||
        !RegExp(r'[^A-Za-z0-9]').hasMatch(p)) {
      return 'Use 8–64 characters, uppercase, lowercase, number and symbol.';
    }
    if (p == _current.text) return 'Choose a different password.';
    return null;
  }

  Future<void> _submit({bool resend = false}) async {
    if (_busy ||
        (resend && _resendCooldown.active) ||
        (!resend && !(_form.currentState?.validate() ?? false))) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_challenge == null || resend) {
        final challenge = await ApiClient.requestAdminPassword(
          currentPassword: _current.text,
          newPassword: _next.text,
        );
        if (!mounted) return;
        setState(() {
          _challenge = challenge;
          _otp.clear();
        });

        _resendCooldown.start();
      } else {
        await ApiClient.verifyAdminPassword(
          challengeId: _challenge!,
          otp: _otp.text,
        );
        if (!mounted) return;
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    String label,
    TextEditingController controller,
    int i,
    String? Function(String?) validator,
  ) => TextFormField(
    controller: controller,
    obscureText: _hidden[i],
    enabled: !_busy,
    autocorrect: false,
    enableSuggestions: false,
    validator: validator,
    decoration: InputDecoration(
      labelText: label,
      hintText: label,
      errorMaxLines: 3,
      filled: true,
      fillColor: AppColors.background,
      suffixIcon: IconButton(
        tooltip: _hidden[i] ? 'Show password' : 'Hide password',
        onPressed: _busy
            ? null
            : () => setState(() => _hidden[i] = !_hidden[i]),
        icon: Icon(
          _hidden[i]
              ? Icons.visibility_off_outlined
              : Icons.visibility_outlined,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final verify = _challenge != null;
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        backgroundColor: AppColors.surface,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(26),
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.accentSoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(
                        verify
                            ? Icons.mark_email_read_outlined
                            : Icons.lock_outline,
                        color: AppColors.accent,
                        size: 30,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    verify ? 'Verify password change' : 'Change admin password',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.text,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    verify
                        ? 'Enter the six-digit code sent to ${ApiClient.currentUser?.email ?? 'your registered email'}. It expires in 5 minutes.'
                        : 'Verify your current password and choose a new one. Email verification is required.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSoft),
                  ),
                  const SizedBox(height: 20),
                  if (!verify) ...[
                    _field(
                      'Current password',
                      _current,
                      0,
                      (v) =>
                          (v ?? '').isEmpty ? 'Enter current password.' : null,
                    ),
                    const SizedBox(height: 12),
                    _field('New password', _next, 1, _validatePassword),
                    const SizedBox(height: 12),
                    _field(
                      'Confirm new password',
                      _confirm,
                      2,
                      (v) => v != _next.text || (v ?? '').isEmpty
                          ? 'Passwords do not match.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '8–64 characters • Uppercase • Lowercase • Number • Symbol',
                      style: TextStyle(color: AppColors.textSoft, fontSize: 12),
                    ),
                  ] else ...[
                    TextFormField(
                      controller: _otp,
                      enabled: !_busy,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Verification code',
                        hintText: 'Enter six-digit code',
                        prefixIcon: Icon(Icons.pin_outlined),
                      ),
                      validator: (v) => RegExp(r'^[0-9]{6}$').hasMatch(v ?? '')
                          ? null
                          : 'Enter the six-digit code.',
                    ),
                    TextButton(
                      onPressed: _busy || _resendCooldown.active
                          ? null
                          : () => _submit(resend: true),
                      child: Text(_resendCooldown.label),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: AppColors.error)),
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: _busy ? null : () => _submit(),
                    child: Text(
                      _busy
                          ? 'Please wait…'
                          : verify
                          ? 'Verify and change password'
                          : 'Send verification code',
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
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

Future<bool> confirmUserAction(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  required bool destructive,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.surface,
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: SizedBox(
          width: 390,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 70,
                    height: 70,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: destructive
                          ? AppColors.error.withValues(alpha: 0.10)
                          : AppColors.goodSoft,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Icon(
                      destructive
                          ? Icons.warning_amber_rounded
                          : Icons.check_circle_outline,
                      color: destructive ? AppColors.error : AppColors.good,
                      size: 34,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSoft, height: 1.5),
                ),
                const SizedBox(height: 22),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                  ),
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    foregroundColor: destructive
                        ? AppColors.error
                        : AppColors.primary,
                    side: BorderSide(
                      color: destructive
                          ? AppColors.error.withValues(alpha: 0.45)
                          : AppColors.primary,
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(action),
                ),
              ],
            ),
          ),
        ),
      ),
    ) ??
    false;
