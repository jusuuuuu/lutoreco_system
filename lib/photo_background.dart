import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Photo paths for the app. Keep a path as null to use the soft colored
/// circles instead of a photo.
/// Example when you have a photo:
///   static const String? loginBackground = 'assets/images/login_bg.jpg';
class AppImages {
  AppImages._();

  static const String? loginBackground = null;
  static const String? dashboardBackground = null;
}

/// A soft background for pages with little text (Login, Register).
/// Layers from bottom to top:
///   1. cream color
///   2. your photo (or soft colored circles if there is no photo)
///   3. a cream layer (about 86%) so the photo stays gentle on the eyes
///   4. the page content
class PhotoBackground extends StatelessWidget {
  final Widget child;
  final String? imagePath;

  const PhotoBackground({super.key, required this.child, this.imagePath});

  // The page color at about 86% strength (cream in light mode, dark brown in
  // dark mode). Use a smaller number than 0xDB (for example 0xB3) to show
  // more of the photo.
  static Color get _creamLayer => AppColors.background.withAlpha(0xDB);

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: AppColors.background),
        if (imagePath != null)
          Image.asset(
            imagePath!,
            fit: BoxFit.cover,
            // If the photo file is missing, show the soft circles instead.
            errorBuilder: (context, error, stackTrace) => const _SoftCircles(),
          )
        else
          const _SoftCircles(),
        ColoredBox(color: _creamLayer),
        child,
      ],
    );
  }
}

// Soft colored circles, like blurred tomato, mango, wood and herbs.
class _SoftCircles extends StatelessWidget {
  const _SoftCircles();

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final s = w < h ? w : h;

        Widget dot(
          double size,
          Color color, {
          double? left,
          double? right,
          double? top,
          double? bottom,
        }) {
          return Positioned(
            left: left,
            right: right,
            top: top,
            bottom: bottom,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          );
        }

        return Stack(
          children: [
            dot(
              s * 0.55,
              const Color(0xFFC8553D),
              left: -s * 0.10,
              top: -s * 0.08,
            ),
            dot(
              s * 0.40,
              const Color(0xFFE8C27A),
              right: -s * 0.08,
              top: s * 0.12,
            ),
            dot(
              s * 0.50,
              const Color(0xFF8A6A4A),
              left: s * 0.15,
              bottom: -s * 0.18,
            ),
            dot(
              s * 0.30,
              const Color(0xFF6F8F5A),
              right: s * 0.08,
              bottom: s * 0.06,
            ),
          ],
        );
      },
    );
  }
}
