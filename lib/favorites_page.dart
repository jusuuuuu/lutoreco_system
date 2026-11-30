import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'saved_activity_status.dart';
import 'dish_card.dart';
import 'dish_data.dart';
import 'favorites.dart';
import 'photo_background.dart';

/// Shows the dishes the user saved with the heart button.
class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key});

  // Friendly screen when nothing is saved yet
  Widget _empty(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.favorite_border, size: 44, color: AppColors.textSoft),
            const SizedBox(height: 10),
            Text(
              'No saved dishes yet',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Tap the heart on a dish to save it here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSoft),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 220,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Go back'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(List<DishResult> results) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Your saved dishes',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              results.length == 1 ? '1 dish' : '${results.length} dishes',
              style: TextStyle(color: AppColors.textSoft),
            ),
            const SizedBox(height: 16),
            DishGrid(results: results),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Saved dishes')),
      body: PhotoBackground(
        imagePath: AppImages.dashboardBackground,
        // Rebuilds when a heart is tapped, so a removed dish disappears
        child: ValueListenableBuilder<List<DishResult>>(
          valueListenable: Favorites.items,
          builder: (context, results, _) {
            if (!Favorites.store.ready || Favorites.store.failed) {
              return SavedActivityStatus(
                failed: Favorites.store.failed && !Favorites.store.busy,
                onRetry: () {
                  Favorites.refresh();
                },
              );
            }
            if (results.isEmpty) return _empty(context);
            return _list(results);
          },
        ),
      ),
    );
  }
}
