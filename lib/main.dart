import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'login_page.dart';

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
          home: const LoginPage(),
        );
      },
    );
  }
}
