import 'package:flutter/material.dart';

import 'admin_dashboard_page.dart';
import 'app_theme.dart';

void main() {
  runApp(const AdminPreviewApp());
}

class AdminPreviewApp extends StatefulWidget {
  const AdminPreviewApp({super.key});

  @override
  State<AdminPreviewApp> createState() => _AdminPreviewAppState();
}

class _AdminPreviewAppState extends State<AdminPreviewApp> {
  void _toggleTheme() {
    AppColors.setDark(!AppColors.isDark);

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LutoReco Admin Preview',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.current,
      home: AdminDashboardPage(onThemeChanged: _toggleTheme),
    );
  }
}
