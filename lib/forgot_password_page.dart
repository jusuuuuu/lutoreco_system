import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api_client.dart';
import 'app_theme.dart';
import 'otp_resend_cooldown.dart';

class ForgotPasswordPage extends StatefulWidget {
  final String initialEmail;

  const ForgotPasswordPage({super.key, this.initialEmail = ''});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _emailController;

  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  late final OtpResendCooldown _cooldown;

  String? _challengeId;
  String? _message;

  bool _loading = false;
  bool _messageIsError = false;

  bool _hidePassword = true;
  bool _hideConfirm = true;

  bool get _codeRequested => _challengeId != null;

  @override
  void initState() {
    super.initState();

    _emailController = TextEditingController(text: widget.initialEmail);

    _cooldown = OtpResendCooldown(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _cooldown.dispose();

    _emailController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();

    super.dispose();
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;

    setState(() {
      _message = message;
      _messageIsError = error;
    });
  }

  String? _validateEmail(String? value) {
    final email = (value ?? '').trim();

    if (email.isEmpty) {
      return 'Email address is required.';
    }

    if (email.length > 254 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }

    return null;
  }

  String? _validateOtp(String? value) {
    if (!RegExp(r'^[0-9]{6}$').hasMatch((value ?? '').trim())) {
      return 'Enter the six-digit verification code.';
    }

    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';

    if (password.length < 8 || password.length > 64) {
      return 'Password must be 8–64 characters.';
    }

    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      return 'Add an uppercase letter.';
    }

    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return 'Add a lowercase letter.';
    }

    if (!RegExp(r'[0-9]').hasMatch(password)) {
      return 'Add a number.';
    }

    if (!RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      return 'Add a symbol.';
    }

    return null;
  }

  String? _validateConfirm(String? value) {
    if ((value ?? '').isEmpty) {
      return 'Confirm your new password.';
    }

    if (value != _passwordController.text) {
      return 'Passwords do not match.';
    }

    return null;
  }

  Future<void> _sendCode() async {
    if (_loading || _cooldown.active) return;

    if (!_codeRequested && !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
      _message = null;
    });

    try {
      final challenge = await ApiClient.requestPasswordReset(
        email: _emailController.text.trim(),
      );

      if (!mounted) return;

      setState(() {
        _challengeId = challenge;
        _otpController.clear();
      });

      _cooldown.start();

      _showMessage(
        'If an eligible account uses this email, '
        'a verification code will be sent. '
        'Please check your inbox and spam folder.',
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _resetPassword() async {
    final challenge = _challengeId;

    if (_loading || challenge == null) return;

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
      _message = null;
    });

    try {
      await ApiClient.confirmPasswordReset(
        challengeId: challenge,
        otp: _otpController.text.trim(),
        newPassword: _passwordController.text,
      );

      if (!mounted) return;

      _otpController.clear();
      _passwordController.clear();
      _confirmController.clear();

      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;

      _showMessage(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _changeEmail() {
    if (_loading) return;

    _cooldown.dispose();

    setState(() {
      _challengeId = null;
      _message = null;

      _otpController.clear();
      _passwordController.clear();
      _confirmController.clear();

      _hidePassword = true;
      _hideConfirm = true;
    });
  }

  InputDecoration _decoration({
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.background,
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: AppColors.accentSoft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(
            _codeRequested
                ? Icons.verified_user_outlined
                : Icons.lock_reset_rounded,
            color: AppColors.accent,
            size: 32,
          ),
        ),

        const SizedBox(height: 22),

        Text(
          _codeRequested ? 'Reset your password' : 'Forgot password?',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
            color: AppColors.text,
          ),
        ),

        const SizedBox(height: 9),

        Text(
          _codeRequested
              ? 'Enter your verification code and '
                    'choose a new password.'
              : 'Enter the email address associated '
                    'with your LutoReco account.',
          style: TextStyle(
            fontSize: 14,
            height: 1.6,
            color: AppColors.textSoft,
          ),
        ),
      ],
    );
  }

  Widget _stepIndicator() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),

            const SizedBox(width: 8),

            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 4,
                decoration: BoxDecoration(
                  color: _codeRequested ? AppColors.primary : AppColors.track,
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '1. Request code',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),

            Text(
              '2. Reset password',
              style: TextStyle(
                fontSize: 12,
                color: _codeRequested ? AppColors.primary : AppColors.textSoft,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _feedback() {
    final message = _message;

    if (message == null) {
      return const SizedBox.shrink();
    }

    final color = _messageIsError ? AppColors.error : AppColors.good;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 18),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            _messageIsError ? Icons.error_outline : Icons.info_outline,
            color: color,
            size: 20,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, fontSize: 13, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: _loading ? null : onPressed,
        child: _loading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.primary,
                ),
              )
            : Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _requestForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: _emailController,
          enabled: !_loading,
          validator: _validateEmail,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          autocorrect: false,
          decoration: _decoration(
            label: 'Email address',
            hint: 'Enter your registered email',
            icon: Icons.email_outlined,
          ),
          onFieldSubmitted: (_) => _sendCode(),
        ),

        const SizedBox(height: 22),

        _actionButton(label: 'Send verification code', onPressed: _sendCode),
      ],
    );
  }

  Widget _passwordStrength() {
    final password = _passwordController.text;

    int types = 0;

    if (RegExp(r'[A-Z]').hasMatch(password)) {
      types++;
    }

    if (RegExp(r'[a-z]').hasMatch(password)) {
      types++;
    }

    if (RegExp(r'[0-9]').hasMatch(password)) {
      types++;
    }

    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      types++;
    }

    final valid = _validatePassword(password) == null;

    final int level = password.isEmpty
        ? 0
        : password.length < 8 || types <= 2 || password.length > 64
        ? 1
        : valid && password.length >= 12
        ? 3
        : 2;

    final color = level == 3
        ? AppColors.good
        : level == 2
        ? AppColors.medium
        : AppColors.error;

    final label = level == 0
        ? 'Password strength'
        : level == 1
        ? 'Weak'
        : level == 2
        ? 'Medium'
        : 'Strong';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(3, (index) {
            return Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: EdgeInsets.only(right: index == 2 ? 0 : 5),
                height: 4,
                decoration: BoxDecoration(
                  color: index < level ? color : AppColors.track,
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            );
          }),
        ),

        const SizedBox(height: 7),

        Text(
          label,
          style: TextStyle(
            color: level == 0 ? AppColors.textSoft : color,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _resetForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.chip,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Recovery email',
                style: TextStyle(color: AppColors.textSoft, fontSize: 12),
              ),

              const SizedBox(height: 5),

              Text(
                _emailController.text.trim(),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),

              TextButton(
                onPressed: _loading ? null : _changeEmail,
                child: const Text('Change email'),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        TextFormField(
          controller: _otpController,
          enabled: !_loading,
          validator: _validateOtp,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            letterSpacing: 7,
            fontWeight: FontWeight.w700,
          ),
          decoration: _decoration(
            label: 'Verification code',
            hint: '000000',
            icon: Icons.pin_outlined,
          ),
        ),

        Align(
          alignment: Alignment.center,
          child: TextButton(
            onPressed: _loading || _cooldown.active ? null : _sendCode,
            child: Text(_cooldown.label),
          ),
        ),

        Text(
          'Verification codes expire after 5 minutes.',
          style: TextStyle(fontSize: 12, color: AppColors.textSoft),
        ),

        const SizedBox(height: 20),

        TextFormField(
          controller: _passwordController,
          enabled: !_loading,
          validator: _validatePassword,
          obscureText: _hidePassword,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: (_) => setState(() {}),
          decoration: _decoration(
            label: 'New password',
            hint: 'Enter new password',
            icon: Icons.lock_outline,
            suffix: IconButton(
              tooltip: _hidePassword ? 'Show password' : 'Hide password',
              onPressed: () {
                setState(() {
                  _hidePassword = !_hidePassword;
                });
              },
              icon: Icon(
                _hidePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),

        const SizedBox(height: 10),

        _passwordStrength(),

        const SizedBox(height: 10),

        Text(
          'Use 8–64 characters with uppercase and '
          'lowercase letters, a number, and a symbol.',
          style: TextStyle(
            color: AppColors.textSoft,
            fontSize: 12,
            height: 1.5,
          ),
        ),

        const SizedBox(height: 18),

        TextFormField(
          controller: _confirmController,
          enabled: !_loading,
          validator: _validateConfirm,
          obscureText: _hideConfirm,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.newPassword],
          decoration: _decoration(
            label: 'Confirm password',
            hint: 'Repeat new password',
            icon: Icons.lock_outline,
            suffix: IconButton(
              tooltip: _hideConfirm ? 'Show password' : 'Hide password',
              onPressed: () {
                setState(() {
                  _hideConfirm = !_hideConfirm;
                });
              },
              icon: Icon(
                _hideConfirm
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
          onFieldSubmitted: (_) => _resetPassword(),
        ),

        const SizedBox(height: 24),

        _actionButton(label: 'Reset password', onPressed: _resetPassword),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final compact = MediaQuery.sizeOf(context).width < 600;

    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        title: const Text('Account recovery'),
        leading: IconButton(
          tooltip: 'Back to login',
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 18 : 32,
            vertical: compact ? 20 : 40,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Container(
                padding: EdgeInsets.all(compact ? 22 : 32),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.border),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _header(),

                      const SizedBox(height: 24),

                      _stepIndicator(),

                      _feedback(),

                      const SizedBox(height: 26),

                      if (_codeRequested) _resetForm() else _requestForm(),

                      if (_loading) ...[
                        const SizedBox(height: 14),

                        Text(
                          'Connecting securely. '
                          'Please do not close this page.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textSoft,
                            fontSize: 12,
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),

                      Center(
                        child: TextButton(
                          onPressed: _loading
                              ? null
                              : () {
                                  Navigator.of(context).pop();
                                },
                          child: const Text('Back to login'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
