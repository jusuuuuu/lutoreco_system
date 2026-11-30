import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lutoreco_system/app_theme.dart';
import 'package:lutoreco_system/dish_card.dart';
import 'package:lutoreco_system/dish_data.dart';
import 'package:lutoreco_system/favorites.dart';
import 'package:lutoreco_system/recipe_page.dart';

void main() {
  final result = DishResult(
    const Dish(
      'Chicken Adobo',
      Icons.restaurant,
      ['chicken', 'garlic'],
      id: 1,
      ingredientsRaw: ['500 g chicken', '4 cloves garlic', '3 tbsp soy sauce'],
      steps: [
        'Prepare the ingredients.',
        'Simmer until the chicken is cooked.',
      ],
    ),
    0.85,
    [],
  );

  final secondResult = DishResult(
    const Dish('Ginataang Pritong Tilapia', Icons.restaurant, [
      'tilapia',
    ], id: 2),
    0.75,
    [],
  );

  for (final dark in [false, true]) {
    for (final width in [320.0, 1280.0]) {
      testWidgets('Recipe layout and navigation at $width, dark $dark', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = Size(width, width < 600 ? 640 : 900);

        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(() => AppColors.setDark(false));

        Favorites.clear();
        AppColors.setDark(dark);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.current,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(8),
                child: DishGrid(results: [result, secondResult]),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Chicken Adobo'), findsOneWidget);
        expect(find.text('Ginataang Pritong Tilapia'), findsOneWidget);

        expect(find.byIcon(Icons.favorite_border), findsNWidgets(2));

        expect(tester.takeException(), isNull);

        final cookButton = find.text('Cook this').first;

        await tester.ensureVisible(cookButton);
        await tester.tap(cookButton);
        await tester.pumpAndSettle();

        expect(find.byType(RecipePage), findsOneWidget);
        expect(find.text('Lutong may pagmamahal.'), findsOneWidget);

        final ingredient = find.text('500 g chicken');

        await tester.scrollUntilVisible(
          ingredient,
          100,
          scrollable: find.byType(Scrollable),
        );

        expect(ingredient, findsOneWidget);

        final instruction = find.text('Simmer until the chicken is cooked.');

        await tester.scrollUntilVisible(
          instruction,
          100,
          scrollable: find.byType(Scrollable),
        );

        expect(instruction, findsOneWidget);

        final footer = find.text('Kain tayo!');

        await tester.scrollUntilVisible(
          footer,
          120,
          scrollable: find.byType(Scrollable).last,
          maxScrolls: 50,
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(footer);
        await tester.pumpAndSettle();

        expect(footer, findsOneWidget);
        expect(footer.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
