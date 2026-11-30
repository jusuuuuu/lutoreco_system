import 'package:flutter/material.dart';

import 'admin_dashboard_page.dart';
import 'api_client.dart';
import 'app_theme.dart';
import 'dashboard_page.dart';
import 'favorites.dart';
import 'login_page.dart';
import 'pending_registration.dart';
import 'register_page.dart';
import 'scan_history.dart';

class SessionGate extends StatefulWidget {
  final ValueChanged<AuthUser?>? onRestored;

  const SessionGate({super.key, this.onRestored});

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late Future<AuthUser?> _restoration;

  bool _discarding = false;
  PendingRegistration? _pendingRegistration;

  @override
  void initState() {
    super.initState();

    _restoration = _restore();
  }

  Future<AuthUser?> _restore() async {
    final user = await ApiClient.restoreSession();

    if (user != null) {
      Favorites.clear();
      ScanHistory.clear();
    } else if (PendingRegistration.enabled) {
      _pendingRegistration = await PendingRegistration.load();
    }

    if (mounted) {
      widget.onRestored?.call(user);
    }

    return user;
  }

  void _retry() {
    if (_discarding) return;

    setState(() {
      _restoration = _restore();
    });
  }

  Future<void> _signInInstead() async {
    if (_discarding) return;

    setState(() => _discarding = true);

    await ApiClient.logout();

    if (!mounted) return;

    setState(() {
      _discarding = false;
      _restoration = Future<AuthUser?>.value(null);
    });

    widget.onRestored?.call(null);
  }

  Widget _loading() {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppColors.primary),
              const SizedBox(height: 24),
              Text(
                'Restoring your kitchen...',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Securely checking your session.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSoft),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _connectionError() {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.wifi_off_rounded,
                    color: AppColors.primary,
                    size: 56,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Unable to restore your session',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'We could not verify your session. '
                    'Check your connection and try again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSoft, height: 1.6),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _discarding ? null : _retry,
                      child: const Text('Try again'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _discarding ? null : _signInInstead,
                    child: const Text('Sign in instead'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return FutureBuilder<AuthUser?>(
      future: _restoration,
      builder: (context, snapshot) {
        if (_discarding || snapshot.connectionState != ConnectionState.done) {
          return _loading();
        }

        if (snapshot.hasError) {
          return _connectionError();
        }

        final user = snapshot.data;

        if (user == null || ApiClient.currentUser == null) {
          final pending = _pendingRegistration;
          if (PendingRegistration.enabled && pending != null) {
            return RegisterPage(initialPending: pending);
          }
          return const LoginPage();
        }

        return user.role == 'admin'
            ? const AdminDashboardPage()
            : const DashboardPage();
      },
    );
  }
}
