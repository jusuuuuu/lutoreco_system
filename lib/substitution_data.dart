import 'package:flutter/material.dart';

import 'app_theme.dart';

class LutoLogo extends StatelessWidget {
  final double size;
  final bool withCircle;

  const LutoLogo({super.key, this.size = 56, this.withCircle = true});

  @override
  Widget build(BuildContext context) {
    final hat = CustomPaint(
      painter: _ChefHatPainter(withCircle ? AppColors.onPrimary : Colors.white),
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

// Sample substitution ideas (later, these come from the database).
// The key is the missing ingredient name, in lowercase.

class Substitute {
  final String name;
  final String note;

  const Substitute(this.name, this.note);
}

const Map<String, List<Substitute>> _substitutes = {
  'radish': [
    Substitute('Turnip', 'Mild and slightly sweet. Works well in sour soups.'),
    Substitute('Green papaya', 'Soft and light. Add it a little later.'),
  ],
  'mung beans': [
    Substitute('Lentils', 'Cook faster. The texture is close.'),
    Substitute('Black-eyed peas', 'A bit firmer. Boil a little longer.'),
  ],
  'potato': [
    Substitute('Sweet potato', 'Sweeter. Cut into bigger pieces.'),
    Substitute('Taro (gabi)', 'Makes the sauce thick and creamy.'),
  ],
  'carrot': [
    Substitute('Red bell pepper', 'Adds color and a light sweet taste.'),
    Substitute('Squash (kalabasa)', 'Soft and sweet. Add it near the end.'),
  ],
  'soy sauce': [
    Substitute('Fish sauce (patis)', 'Saltier. Use less than the soy sauce.'),
    Substitute('Oyster sauce', 'Sweeter and thicker.'),
  ],
  'vinegar': [
    Substitute('Calamansi juice', 'Fresh and sour. Use a little more.'),
    Substitute('Lemon juice', 'Sour like vinegar. Add it at the end.'),
  ],
  'tamarind': [
    Substitute('Calamansi', 'Gives a fresh sour taste.'),
    Substitute('Kamias', 'A very sour fruit. Use fewer pieces.'),
  ],
  'papaya': [
    Substitute(
      'Chayote (sayote)',
      'Mild and soft. Cooks in about the same time.',
    ),
    Substitute('Green squash', 'Light taste. Do not cook it too long.'),
  ],
  'ginger': [Substitute('Ground ginger', 'Stronger. Use only a small pinch.')],
  'pepper': [Substitute('Chili flakes', 'Spicy. Start with a small amount.')],
  'tomato': [Substitute('Tomato sauce', 'Use a small amount, about 2 spoons.')],
  'onion': [Substitute('Shallots', 'A little sweeter. Use 2 or 3 pieces.')],
  'pork': [Substitute('Chicken', 'Cooks faster. Reduce the simmer time.')],
};

// Ideas for one ingredient. Empty list if there are none yet.
List<Substitute> substitutesFor(String ingredient) {
  return _substitutes[ingredient.toLowerCase().trim()] ?? const [];
}
