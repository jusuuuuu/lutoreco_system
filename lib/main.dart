import 'app_navigation.dart';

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
  late final _webRouter = LutoWebRouter(_navigatorKey);

  @override
  void initState() {
    super.initState();

    if (kIsWeb) {
      AppNavigation.web = _webRouter;
    }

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
    if (kIsWeb) {
      AppNavigation.web = null;
      _webRouter.dispose();
    }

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

      if (AppNavigation.signOut()) return;

      _navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginPage()),
        (route) => false,
      );
    });

    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    return AppThemeTransition(
      builder: (context, dark) {
        if (kIsWeb) {
          return MaterialApp.router(
            title: 'LutoReco',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.current,
            themeAnimationDuration: Duration.zero,
            routeInformationParser: const LutoRouteParser(),
            routerDelegate: _webRouter,
            builder: (context, child) => Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) => _recordActivity(),
              onPointerUp: (_) => _recordActivity(),
              onPointerSignal: (_) => _recordActivity(),
              child: child ?? const SizedBox.shrink(),
            ),
          );
        }

        return MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'LutoReco',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.current,
          themeAnimationDuration: Duration.zero,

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

          home: defaultTargetPlatform == TargetPlatform.android
              ? const LutoSplashPage()
              : const LoginPage(),
        );
      },
    );
  }
}
