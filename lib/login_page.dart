import 'app_navigation.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'admin_dashboard_page.dart';
import 'api_client.dart';
import 'captcha_checkbox.dart';
import 'captcha_checkbox_android.dart';
import 'app_theme.dart';
import 'dashboard_page.dart';
import 'scan_history.dart';
import 'favorites.dart';
import 'lutoreco_auth_shell.dart';
import 'register_page.dart';
import 'forgot_password_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();

  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _hidePassword = true;
  bool _loading = false;
  String? _captchaToken;
  int _captchaReset = 0;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validateUsername(String? value) {
    if ((value ?? '').trim().isEmpty) {
      return 'Username or email is required';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'Password is required';
    }
    if (password.length < 6) {
      return 'Password must be at least 6 characters';
    }
    return null;
  }

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _login() async {
    if (_loading) return;
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final token = _captchaToken;
    if (token == null || token.isEmpty) {
      _showMessage('Please complete the CAPTCHA.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);

    try {
      final user = await ApiClient.login(
        identifier: _usernameController.text,
        password: _passwordController.text,
        captchaToken: token,
      );
      if (!mounted) return;
      ScanHistory.clear();
      Favorites.clear();
      if (AppNavigation.signIn(user.role)) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (context) => user.role == 'admin'
              ? const AdminDashboardPage()
              : const DashboardPage(),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _captchaToken = null;
        _captchaReset++;
      });
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openRegister() {
    FocusScope.of(context).unfocus();

    AppNavigation.push<void>(
      context,
      'register',
      (settings) => PageRouteBuilder<void>(
        settings: settings,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (context, animation, secondaryAnimation) {
          return const RegisterPage();
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );

          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.035, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  Future<void> _openForgotPassword() async {
    if (_loading) return;

    FocusScope.of(context).unfocus();

    final identifier = _usernameController.text.trim();

    final success = await AppNavigation.push<bool>(
      context,
      'forgot-password',
      (settings) => MaterialPageRoute<bool>(
        settings: settings,
        builder: (_) => ForgotPasswordPage(
          initialEmail: identifier.contains('@') ? identifier : '',
        ),
      ),
    );

    if (!mounted) return;

    setState(() {
      _captchaToken = null;
      _captchaReset++;
    });

    if (success == true) {
      _passwordController.clear();

      _showMessage(
        'Password reset successfully. '
        'Please log in using your new password.',
      );
    }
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
      hintStyle: TextStyle(fontSize: 13, color: AppColors.textSoft),
      prefixIcon: Icon(icon, size: 19, color: AppColors.textSoft),
      suffixIcon: suffix,
      suffixIconConstraints: const BoxConstraints(minWidth: 54, minHeight: 44),
      filled: true,
      fillColor: AppColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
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
    );
  }

  Widget _fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
      ),
    );
  }

  Widget _passwordToggle() {
    return TextButton(
      onPressed: () {
        setState(() {
          _hidePassword = !_hidePassword;
        });
      },
      style: TextButton.styleFrom(
        minimumSize: const Size(54, 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      child: Text(
        _hidePassword ? 'Show' : 'Hide',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
    );
  }

  Widget _sectionDivider() {
    return Row(
      children: [
        Expanded(child: Divider(color: AppColors.border)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'new to LutoReco?',
            style: TextStyle(fontSize: 12, color: AppColors.textSoft),
          ),
        ),
        Expanded(child: Divider(color: AppColors.border)),
      ],
    );
  }

  Widget _loginForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Welcome to LutoReco',
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            "Let's find something delicious to cook.",
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.textSoft,
            ),
          ),
          const SizedBox(height: 28),
          _fieldLabel('Username or email address'),
          TextFormField(
            controller: _usernameController,
            validator: _validateUsername,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username],
            autocorrect: false,
            style: TextStyle(color: AppColors.text),
            decoration: _inputDecoration(
              hint: 'Username or email address',
              icon: Icons.person_outline_rounded,
            ),
          ),
          const SizedBox(height: 20),
          _fieldLabel('Password'),
          TextFormField(
            key: kIsWeb
                ? ValueKey('login-password-$_hidePassword-$_captchaReset')
                : null,
            controller: _passwordController,
            validator: _validatePassword,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            obscureText: _hidePassword,
            enableSuggestions: false,
            autocorrect: false,
            autofillHints: const [AutofillHints.password],
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _login(),
            style: TextStyle(color: AppColors.text),
            decoration: _inputDecoration(
              hint: 'Enter your password',
              icon: Icons.lock_outline_rounded,
              suffix: _passwordToggle(),
            ),
          ),
          const SizedBox(height: 7),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _loading ? null : _openForgotPassword,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 6),
              ),
              child: Text(
                'Forgot password?',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
            AndroidCaptchaCheckbox(
              resetVersion: _captchaReset,
              onToken: (token) {
                if (mounted) {
                  setState(() => _captchaToken = token);
                }
              },
            )
          else
            CaptchaCheckbox(
              resetVersion: _captchaReset,
              onToken: (token) {
                if (mounted) {
                  setState(() => _captchaToken = token);
                }
              },
            ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _loading ? null : _login,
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
                          "Let's cook",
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
          if (_loading) ...[
            const SizedBox(height: 10),
            Text(
              'Connecting securely. The cloud server may take '
              'a moment to wake up.',
              style: TextStyle(fontSize: 12, color: AppColors.textSoft),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 26),
          _sectionDivider(),
          const SizedBox(height: 17),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: _loading ? null : _openRegister,
              icon: const Icon(Icons.add, size: 18),
              label: const Text(
                'Create an account',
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
    return LutoRecoAuthShell(
      isRegistration: false,
      onSwitch: _openRegister,
      child: _loginForm(),
    );
  }
}
