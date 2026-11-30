import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'dish_grid_layout.dart';

/// Loading placeholder for the dish cards.
/// It uses the same columns as DishGrid (3 on wide screens, 2 or 1 on small
/// ones) and the same card shape, so nothing jumps when the real dishes appear.
/// The gray blocks fade in and out softly while it loads.
class DishSkeletonGrid extends StatefulWidget {
  /// How many placeholder cards to show.
  final int count;

  const DishSkeletonGrid({super.key, this.count = 6});

  @override
  State<DishSkeletonGrid> createState() => _DishSkeletonGridState();
}

class _DishSkeletonGridState extends State<DishSkeletonGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _pulse = Tween<double>(
      begin: 0.45,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    if (reduceMotion) {
      _controller.stop();
      _controller.value = 1.0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // One gray block
  Widget _block({double? width, required double height, Color? color}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color ?? AppColors.track,
        borderRadius: BorderRadius.circular(height > 30 ? 20 : 6),
      ),
    );
  }

  // One placeholder card (same parts as the real DishCard)
  Widget _card() {
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.border),
      ),
      child: FadeTransition(
        opacity: _pulse,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Photo area
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Container(color: AppColors.chip),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Dish name
                  _block(width: 110, height: 16),
                  const SizedBox(height: 10),
                  // Cook this button
                  _block(height: 36),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Same rule as DishGrid in dish_card.dart
        final columns = dishGridColumnCount(
          width: constraints.maxWidth,
          compact: MediaQuery.sizeOf(context).width < 600,
          scaledTextSize: MediaQuery.textScalerOf(context).scale(14),
        );
        final rows = <Widget>[];

        for (var i = 0; i < widget.count; i += columns) {
          final children = <Widget>[];

          for (var j = 0; j < columns; j++) {
            if (j > 0) children.add(const SizedBox(width: 12));

            final index = i + j;
            children.add(
              Expanded(
                child: index < widget.count ? _card() : const SizedBox(),
              ),
            );
          }

          rows.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              ),
            ),
          );
        }

        return Column(children: rows);
      },
    );
  }
}
