import 'app_navigation.dart';

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'dish_image.dart';
import 'dish_data.dart';
import 'favorites.dart';
import 'recipe_page.dart';

class DishCard extends StatefulWidget {
  final DishResult result;

  const DishCard({super.key, required this.result});

  @override
  State<DishCard> createState() => _DishCardState();
}

class _DishCardState extends State<DishCard> {
  DishResult get result => widget.result;

  // Heart button: saved or not (the list is shared, see favorites.dart)
  bool get _favorite => Favorites.isSaved(result.dish.id);

  @override
  void initState() {
    super.initState();
    Favorites.items.addListener(_refresh);
  }

  @override
  void dispose() {
    Favorites.items.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  // Photo on top. If there is no photo (or the file is missing), show the icon.
  Widget _photo() {
    final fallback = Container(
      color: AppColors.chip,
      alignment: Alignment.center,
      child: Icon(result.dish.icon, size: 34, color: AppColors.primary),
    );
    final path = result.dish.image;

    return AspectRatio(
      aspectRatio: 16 / 10,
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
          // Heart (favorite) button
          Positioned(
            top: 8,
            left: 8,
            child: Material(
              color: AppColors.surface,
              shape: const CircleBorder(),
              elevation: 2,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: Favorites.store.busy
                    ? null
                    : () async {
                        try {
                          await Favorites.toggle(result);
                        } catch (_) {
                          if (!mounted) return;

                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Could not update saved dishes. '
                                'Open Saved dishes and retry.',
                              ),
                            ),
                          );
                        }
                      },
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    transitionBuilder: (child, animation) =>
                        ScaleTransition(scale: animation, child: child),
                    child: Icon(
                      _favorite ? Icons.favorite : Icons.favorite_border,
                      key: ValueKey(_favorite),
                      semanticLabel: _favorite
                          ? 'Remove from saved dishes'
                          : 'Save dish',
                      size: 20,
                      color: _favorite ? AppColors.accent : AppColors.text,
                    ),
                  ),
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
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _photo(),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Dish name
                  Text(
                    result.dish.name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.25,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 6),

                  const Spacer(),

                  // Cook this button
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        backgroundColor: AppColors.chip,
                        foregroundColor: AppColors.primary,
                        side: BorderSide(color: AppColors.border),
                        textStyle: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      onPressed: () {
                        final selectedDish = result;

                        AppNavigation.push<void>(
                          context,
                          'recipe',
                          (settings) => MaterialPageRoute<void>(
                            settings: settings,
                            builder: (_) => RecipePage(result: selectedDish),
                          ),
                        );
                      },
                      child: const Text('Cook this'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Puts the dish cards side by side (3 on wide screens, 2 or 1 on small ones)
class DishGrid extends StatelessWidget {
  final List<DishResult> results;

  const DishGrid({super.key, required this.results});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final compact = MediaQuery.sizeOf(context).width < 600;
        final readable = MediaQuery.textScalerOf(context).scale(14) <= 17;
        final twoColumns = compact ? width >= 300 && readable : width >= 360;

        final columns = width >= 560 ? 3 : (twoColumns ? 2 : 1);
        final rows = <Widget>[];

        for (var i = 0; i < results.length; i += columns) {
          final children = <Widget>[];

          for (var j = 0; j < columns; j++) {
            if (j > 0) children.add(const SizedBox(width: 12));

            final index = i + j;
            children.add(
              Expanded(
                child: index < results.length
                    ? DishCard(result: results[index])
                    : const SizedBox(),
              ),
            );
          }

          rows.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          );
        }

        return Column(children: rows);
      },
    );
  }
}
