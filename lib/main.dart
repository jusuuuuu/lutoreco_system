import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'api_client.dart';
import 'app_theme.dart';
import 'favorites.dart';
import 'login_page.dart';
import 'scan_history.dart';
import 'splash_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    HardwareKeyboard.instance.addHandler(_handleKey);

    ApiClient.sessionExpired.addListener(_sessionExpired);

    final lifecycle = WidgetsBinding.instance.lifecycleState;

    ApiClient.sessionActivity.setForeground(
      lifecycle == null || lifecycle == AppLifecycleState.resumed,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    HardwareKeyboard.instance.removeHandler(_handleKey);

    ApiClient.sessionExpired.removeListener(_sessionExpired);

    super.dispose();
  }

  bool _handleKey(KeyEvent event) {
    if (event is KeyDownEvent) {
      ApiClient.sessionActivity.activity();
    }

    return false;
  }

  void _recordActivity() {
    ApiClient.sessionActivity.activity();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ApiClient.sessionActivity.setForeground(state == AppLifecycleState.resumed);
  }

  void _sessionExpired() {
    Favorites.clear();
    ScanHistory.clear();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginPage()),
        (route) => false,
      );
    });

    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppColors.darkMode,
      builder: (context, dark, child) {
        return MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'LutoReco',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.current,

          builder: (context, child) {
            final content = Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) => _recordActivity(),
              onPointerUp: (_) => _recordActivity(),
              onPointerSignal: (_) => _recordActivity(),
              child: child ?? const SizedBox.shrink(),
            );

            if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
              return content;
            }

            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: dark
                    ? Brightness.light
                    : Brightness.dark,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarIconBrightness: dark
                    ? Brightness.light
                    : Brightness.dark,
              ),
              child: ColoredBox(
                color: AppColors.background,
                child: SafeArea(
                  top: false,
                  left: false,
                  right: false,
                  child: content,
                ),
              ),
            );
          },

          home: !kIsWeb && defaultTargetPlatform == TargetPlatform.android
              ? const LutoSplashPage()
              : const LoginPage(),
        );
      },
    );
  }
}
