import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api_client.dart';
import 'otp_resend_cooldown.dart';
import 'pending_registration.dart';
import 'app_theme.dart';
import 'login_page.dart';
import 'lutoreco_auth_shell.dart';

class RegisterPage extends StatefulWidget {
  final PendingRegistration? initialPending;

  const RegisterPage({super.key, this.initialPending});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _confirmFieldKey = GlobalKey<FormFieldState<String>>();

  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _hidePassword = true;
  bool _hideConfirm = true;
  bool _agreeToTerms = false;
  bool _loading = false;
  final _otpController = TextEditingController();
  String? _challengeId;
  PendingRegistration? _pending;

  late final OtpResendCooldown _resendCooldown = OtpResendCooldown(() {
    if (mounted) setState(() {});
  });

  @override
  void initState() {
    super.initState();
    if (!PendingRegistration.enabled) return;
    final initial = widget.initialPending;
    if (initial != null) {
      _applyPending(initial);
    } else {
      _loading = true;
      _restorePending();
    }
  }

  Future<void> _restorePending() async {
    final pending = await PendingRegistration.load();
    if (!mounted) return;
    if (pending != null) _applyPending(pending);
    setState(() => _loading = false);
  }

  void _applyPending(PendingRegistration pending) {
    setState(() {
      _pending = pending;
      _challengeId = pending.challengeId;
      _usernameController.text = pending.username;
      _emailController.text = pending.email;
      _passwordController.clear();
      _confirmController.clear();
      _otpController.clear();
    });
    _resendCooldown.start(deadline: pending.retryAt);
  }

  @override
  void dispose() {
    _resendCooldown.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  String? _validateUsername(String? value) {
    final username = value?.trim() ?? '';
    if (username.isEmpty) {
      return 'Username is required';
    }
    if (username.length < 6) {
      return 'Username must have at least 6 characters';
    }
    if (username.length > 20) {
      return 'Username must not exceed 20 characters';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) {
      return 'Email address is required';
    }
    final pattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    if (!pattern.hasMatch(email)) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'Password is required';
    }
    if (password.length < 8 || password.length > 64) {
      return 'Password must be 8–64 characters';
    }
    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      return 'Add at least one uppercase letter';
    }
    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return 'Add at least one lowercase letter';
    }
    if (!RegExp(r'[0-9]').hasMatch(password)) {
      return 'Add at least one number';
    }
    if (!RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      return 'Add at least one symbol';
    }
    return null;
  }

  String? _validateConfirm(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }
    if (value != _passwordController.text) {
      return 'Passwords do not match';
    }
    return null;
  }

  int get _passwordStrength {
    final password = _passwordController.text;
    if (password.isEmpty) return 0;

    int types = 0;
    if (RegExp(r'[A-Z]').hasMatch(password)) types++;
    if (RegExp(r'[a-z]').hasMatch(password)) types++;
    if (RegExp(r'[0-9]').hasMatch(password)) types++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) types++;

    if (password.length < 8 || types <= 2) return 1;
    if (password.length >= 12 && password.length <= 64 && types == 4) {
      return 5;
    }
    return 3;
  }

  String get _strengthLabel {
    switch (_passwordStrength) {
      case 0:
        return '—';
      case 1:
        return 'Weak';
      case 3:
        return 'Medium';
      default:
        return 'Strong';
    }
  }

  Color get _strengthColor {
    switch (_passwordStrength) {
      case 0:
        return AppColors.textSoft;
      case 1:
        return AppColors.error;
      case 3:
        return AppColors.medium;
      default:
        return AppColors.good;
    }
  }

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _register() async {
    if (_loading) return;
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    if (!_agreeToTerms) {
      _showMessage('Please check the agreement box to continue.');
      return;
    }

    await _sendCode();
  }

  Future<void> _sendCode() async {
    if (_loading || (_challengeId != null && _resendCooldown.active)) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      if (PendingRegistration.enabled) {
        final pending = _pending;
        final next = pending != null
            ? await pending.resend()
            : await PendingRegistration.request(
                username: _usernameController.text,
                email: _emailController.text,
                password: _passwordController.text,
              );
        var saved = true;
        try {
          await next.save();
        } catch (_) {
          saved = false;
        }
        if (!mounted) return;
        _applyPending(next);
        final message = next.codeSent
            ? 'Verification code sent. Check your email.'
            : 'Registration restored. Use the latest code or resend when available.';
        _showMessage(
          saved
              ? message
              : '$message Keep this screen open; secure recovery storage was unavailable.',
        );
        return;
      }
      final challenge = await ApiClient.register(
        username: _usernameController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
      if (!mounted) return;
      setState(() {
        _challengeId = challenge;
        _otpController.clear();
      });
      _resendCooldown.start();
      _showMessage('Verification code sent. Check your email.');
    } catch (e) {
      if (!mounted) return;
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyCode() async {
    final challenge = _challengeId;
    if (_loading || challenge == null) return;
    final code = _otpController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _showMessage('Enter the six-digit code.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      await ApiClient.verifyRegistration(challengeId: challenge, otp: code);
      if (PendingRegistration.enabled) {
        try {
          await PendingRegistration.clear();
        } catch (_) {
          // Account creation succeeded; a local storage failure must not undo it.
        }
      }
      if (!mounted) return;
      _pending = null;
      _challengeId = null;
      _passwordController.clear();
      _confirmController.clear();
      _otpController.clear();
      if (PendingRegistration.enabled) setState(() => _loading = false);
      _showMessage('Account created! Please log in with your credentials.');
      await _goToLogin();
    } catch (e) {
      if (mounted) _showMessage(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _otpForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: AppColors.chip,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(
            Icons.mark_email_unread_outlined,
            size: 30,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Verify your email',
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Enter the six-digit code sent to ${_emailController.text.trim()}.',
          style: TextStyle(color: AppColors.textSoft, height: 1.5),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _otpController,
          enabled: !_loading,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 6,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            letterSpacing: 8,
            color: AppColors.text,
          ),
          decoration: _inputDecoration(
            hint: '000000',
            icon: Icons.lock_outline,
          ),
          onSubmitted: (_) => _verifyCode(),
        ),
        Text(
          'Codes expire after 5 minutes. If expired, request another code.',
          style: TextStyle(color: AppColors.textSoft),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: _loading ? null : _verifyCode,
            child: Text(
              _loading ? 'Please wait...' : 'Verify & create account',
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: _loading || _resendCooldown.active ? null : _sendCode,
          child: Text(_resendCooldown.label),
        ),
        TextButton(
          onPressed: _loading ? null : _editDetails,
          child: const Text('Edit registration details'),
        ),
        if (PendingRegistration.enabled)
          TextButton(
            onPressed: _loading ? null : _goToLogin,
            child: const Text('Cancel registration'),
          ),
      ],
    );
  }

  Future<void> _editDetails() async {
    if (_loading) return;
    if (PendingRegistration.enabled) {
      setState(() => _loading = true);
      try {
        await PendingRegistration.clear();
      } catch (_) {
        if (mounted) {
          setState(() => _loading = false);
          _showMessage('Unable to clear saved registration. Try again.');
        }
        return;
      }
      if (!mounted) return;
    }
    setState(() {
      _pending = null;
      _challengeId = null;
      _otpController.clear();
      _loading = false;
    });
    if (PendingRegistration.enabled) _resendCooldown.dispose();
  }

  Future<void> _goToLogin() async {
    if (PendingRegistration.enabled && _challengeId != null) {
      if (_loading) return;
      setState(() => _loading = true);
      try {
        await PendingRegistration.clear();
      } catch (_) {
        if (mounted) {
          setState(() => _loading = false);
          _showMessage('Unable to clear saved registration. Try again.');
        }
        return;
      }
      if (!mounted) return;
      setState(() => _loading = false);
    }
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    final navigator = Navigator.of(context);

    if (navigator.canPop()) {
      navigator.pop();
      return;
    }

    navigator.pushReplacement<void, void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 380),
        pageBuilder: (context, animation, secondaryAnimation) {
          return const LoginPage();
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );

          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(-0.035, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    final normalBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: AppColors.border),
    );

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: AppColors.textSoft, fontSize: 13),
      prefixIcon: Icon(icon, size: 18, color: AppColors.textSoft),
      suffixIcon: suffix,
      suffixIconConstraints: const BoxConstraints(minWidth: 48, minHeight: 44),
      filled: true,
      fillColor: AppColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      border: normalBorder,
      enabledBorder: normalBorder,
      focusedBorder: normalBorder.copyWith(
        borderSide: BorderSide(color: AppColors.primary, width: 1.8),
      ),
      errorBorder: normalBorder.copyWith(
        borderSide: BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: normalBorder.copyWith(
        borderSide: BorderSide(color: AppColors.error, width: 1.8),
      ),
      counterText: '',
    );
  }

  Widget _fieldLabel(String text, {String? limit}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ),
          if (limit != null)
            Text(
              limit,
              style: TextStyle(fontSize: 11, color: AppColors.textSoft),
            ),
        ],
      ),
    );
  }

  Widget _visibilityButton({
    required bool hidden,
    required VoidCallback onPressed,
  }) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      child: Text(
        hidden ? 'Show' : 'Hide',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
    );
  }

  Widget _passwordField({required bool confirmation}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(confirmation ? 'Confirm password' : 'Password'),
        TextFormField(
          enabled: !_loading,
          key: confirmation ? _confirmFieldKey : null,
          controller: confirmation ? _confirmController : _passwordController,
          validator: confirmation ? _validateConfirm : _validatePassword,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          obscureText: confirmation ? _hideConfirm : _hidePassword,
          enableSuggestions: false,
          autocorrect: false,
          maxLength: confirmation ? null : 64,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: confirmation
              ? TextInputAction.done
              : TextInputAction.next,
          onFieldSubmitted: confirmation ? (_) => _register() : null,
          onChanged: confirmation
              ? null
              : (_) {
                  setState(() {});
                  if (_confirmController.text.isNotEmpty) {
                    _confirmFieldKey.currentState?.validate();
                  }
                },
          style: TextStyle(color: AppColors.text),
          decoration: _inputDecoration(
            hint: confirmation ? 'Confirm password' : 'Create a password',
            icon: Icons.lock_outline_rounded,
            suffix: _visibilityButton(
              hidden: confirmation ? _hideConfirm : _hidePassword,
              onPressed: () {
                setState(() {
                  if (confirmation) {
                    _hideConfirm = !_hideConfirm;
                  } else {
                    _hidePassword = !_hidePassword;
                  }
                });
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _passwordStrengthBar() {
    final strength = _passwordStrength;
    final color = _strengthColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  for (int i = 0; i < 5; i++) ...[
                    if (i > 0) const SizedBox(width: 5),
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 230),
                        height: 5,
                        decoration: BoxDecoration(
                          color: i < strength ? color : AppColors.track,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 55,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: Text(
                  _strengthLabel,
                  key: ValueKey(_strengthLabel),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        Text(
          '8–64 characters. Include uppercase, lowercase, '
          'a number, and a symbol.',
          style: TextStyle(
            fontSize: 11,
            height: 1.5,
            color: AppColors.textSoft,
          ),
        ),
      ],
    );
  }

  Widget _passwordSection() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final sideBySide = constraints.maxWidth >= 340;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (sideBySide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _passwordField(confirmation: false)),
                  const SizedBox(width: 12),
                  Expanded(child: _passwordField(confirmation: true)),
                ],
              )
            else ...[
              _passwordField(confirmation: false),
              const SizedBox(height: 18),
              _passwordField(confirmation: true),
            ],
            const SizedBox(height: 14),
            _passwordStrengthBar(),
          ],
        );
      },
    );
  }

  Widget _sectionDivider() {
    return Row(
      children: [
        Expanded(child: Divider(color: AppColors.border)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            'already have an account?',
            style: TextStyle(fontSize: 12, color: AppColors.textSoft),
          ),
        ),
        Expanded(child: Divider(color: AppColors.border)),
      ],
    );
  }

  Widget _registerForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Create your LutoReco account',
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Join LutoReco and discover your next dish.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.textSoft,
            ),
          ),
          const SizedBox(height: 26),
          _fieldLabel('Username', limit: '6–20 characters'),
          TextFormField(
            enabled: !_loading,
            controller: _usernameController,
            validator: _validateUsername,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            autocorrect: false,
            maxLength: 20,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username],
            style: TextStyle(color: AppColors.text),
            decoration: _inputDecoration(
              hint: 'Choose a username',
              icon: Icons.person_outline_rounded,
            ),
          ),
          const SizedBox(height: 18),
          _fieldLabel('Email address'),
          TextFormField(
            enabled: !_loading,
            controller: _emailController,
            validator: _validateEmail,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            maxLength: 254,
            autofillHints: const [AutofillHints.email],
            style: TextStyle(color: AppColors.text),
            decoration: _inputDecoration(
              hint: 'you@email.com',
              icon: Icons.mail_outline_rounded,
            ),
          ),
          const SizedBox(height: 19),
          _passwordSection(),
          const SizedBox(height: 18),
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () {
              setState(() {
                _agreeToTerms = !_agreeToTerms;
              });
            },
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Checkbox(
                  value: _agreeToTerms,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (value) {
                    setState(() {
                      _agreeToTerms = value ?? false;
                    });
                  },
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'I agree to the Terms of Service '
                    'and Privacy Policy.',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.5,
                      color: AppColors.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _loading ? null : _register,
              style: ElevatedButton.styleFrom(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              child: _loading
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: AppColors.primary,
                      ),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Send verification code',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 24),
          _sectionDivider(),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: _loading ? null : _goToLogin,
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text(
                'Back to login',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final page = LutoRecoAuthShell(
      isRegistration: true,
      onSwitch: _goToLogin,
      child: _challengeId == null ? _registerForm() : _otpForm(),
    );
    return PendingRegistration.enabled
        ? PopScope(canPop: !_loading, child: page)
        : page;
  }
}
