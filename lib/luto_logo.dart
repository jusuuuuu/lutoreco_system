import 'package:flutter/material.dart';

import 'app_theme.dart';

class LutoLogo extends StatelessWidget {
  final double size;
  final bool withCircle;
  final Color? foreground;

  const LutoLogo({
    super.key,
    this.size = 56,
    this.withCircle = true,
    this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final hat = CustomPaint(
      painter: _ChefHatPainter(
        foreground ?? (withCircle ? AppColors.onPrimary : Colors.white),
      ),
    );

    if (!withCircle) {
      return SizedBox(width: size, height: size, child: hat);
    }

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.16),
      decoration: BoxDecoration(
        color: AppColors.primary,
        shape: BoxShape.circle,
      ),
      child: hat,
    );
  }
}

class _ChefHatPainter extends CustomPainter {
  final Color color;

  _ChefHatPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Three puffs on top
    canvas.drawCircle(Offset(w * 0.28, h * 0.36), w * 0.19, paint);
    canvas.drawCircle(Offset(w * 0.50, h * 0.27), w * 0.22, paint);
    canvas.drawCircle(Offset(w * 0.72, h * 0.36), w * 0.19, paint);

    // Hat body
    canvas.drawRRect(
      RRect.fromLTRBR(
        w * 0.22,
        h * 0.38,
        w * 0.78,
        h * 0.66,
        Radius.circular(w * 0.04),
      ),
      paint,
    );

    // Band at the bottom
    canvas.drawRRect(
      RRect.fromLTRBR(
        w * 0.22,
        h * 0.72,
        w * 0.78,
        h * 0.86,
        Radius.circular(w * 0.05),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _ChefHatPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
