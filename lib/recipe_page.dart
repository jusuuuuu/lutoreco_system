import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'dish_image.dart';
import 'dish_data.dart';
import 'photo_background.dart';

class RecipePage extends StatelessWidget {
  final DishResult result;

  const RecipePage({super.key, required this.result});

  Widget _banner() {
    final fallback = Container(
      color: AppColors.chip,
      alignment: Alignment.center,
      child: Icon(result.dish.icon, size: 48, color: AppColors.primary),
    );
    final path = result.dish.image;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: 16 / 7,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (path == null)
              fallback
            else
              DishImage(
                path,
                fit: BoxFit.cover,
                semanticLabel: result.dish.name,
                errorBuilder: (context, error, stackTrace) => fallback,
              ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text, IconData icon) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.accentSoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.text, size: 19),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: AppColors.text,
            ),
          ),
        ),
      ],
    );
  }

  Widget _ingredientRow(String item) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Icon(Icons.circle, size: 7, color: AppColors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              item,
              style: TextStyle(
                fontSize: 14,
                color: AppColors.text,
                height: 1.55,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepRow(int number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(
              '$number',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.onAccent,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.55,
                  color: AppColors.text,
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
    final dish = result.dish;
    final ingredients = dish.ingredientsRaw;
    final steps = dish.steps;

    return Scaffold(
      appBar: AppBar(title: Text(dish.name)),
      body: PhotoBackground(
        imagePath: AppImages.dashboardBackground,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _banner(),
                const SizedBox(height: 14),
                Text(
                  dish.name,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.65,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Lutong may pagmamahal.',
                  style: TextStyle(
                    color: AppColors.accent,
                    fontSize: 16,
                    fontFamily: 'Georgia',
                    fontFamilyFallback: const ['Noto Serif', 'serif'],
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 18),
                _sectionTitle('Ingredients', Icons.restaurant_menu_rounded),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Column(
                      children: [
                        if (ingredients.isEmpty)
                          const Text('Full ingredient list unavailable.')
                        else
                          for (final item in ingredients) _ingredientRow(item),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                _sectionTitle('Steps', Icons.soup_kitchen_outlined),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 2),
                    child: Column(
                      children: [
                        if (steps.isEmpty)
                          const Text('Cooking instructions unavailable.')
                        else
                          for (var i = 0; i < steps.length; i++)
                            _stepRow(i + 1, steps[i]),
                      ],
                    ),
                  ),
                ),
                if (steps.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.restaurant_rounded,
                          color: AppColors.accent,
                          size: 24,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Kain tayo!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.accent,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Georgia',
                            fontFamilyFallback: const ['Noto Serif', 'serif'],
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Enjoy your home-cooked meal.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textSoft,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
