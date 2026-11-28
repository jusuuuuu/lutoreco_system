import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';
import 'login_page.dart';
import 'splash_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppColors.darkMode,
      builder: (context, dark, child) {
        return MaterialApp(
          title: 'LutoReco',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.current,

          builder: (context, child) {
            final content = child ?? const SizedBox.shrink();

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
