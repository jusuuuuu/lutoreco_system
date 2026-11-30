import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lutoreco_system/app_theme.dart';
import 'package:lutoreco_system/dish_grid_layout.dart';
import 'package:lutoreco_system/dish_skeleton.dart';

void main() {
  setUp(() => AppColors.setDark(false));

  tearDown(() => AppColors.setDark(false));

  test('Normal text preserves existing responsive grid rules', () {
    int columns(double width, bool compact) {
      return dishGridColumnCount(
        width: width,
        compact: compact,
        scaledTextSize: 14,
      );
    }

    expect(columns(280, true), 1);
    expect(columns(300, true), 2);
    expect(columns(350, false), 1);
    expect(columns(360, false), 2);
    expect(columns(560, false), 3);
    expect(columns(760, false), 3);
  });

  test('Enlarged text receives additional horizontal space', () {
    int columns(double width, double textSize) {
      return dishGridColumnCount(
        width: width,
        compact: width < 600,
        scaledTextSize: textSize,
      );
    }

    expect(columns(320, 28), 1);
    expect(columns(600, 28), 1);
    expect(columns(760, 28), 2);
    expect(columns(760, 32), 1);
    expect(columns(1280, 28), 2);
  });

  testWidgets('Reduced motion disables theme transition delay', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: AppThemeTransition(
          builder: (context, dark) => const SizedBox.shrink(),
        ),
      ),
    );

    expect(AppColors.transitionProgress, 0.0);

    AppColors.setDark(true);

    await tester.pump();
    await tester.pump();

    expect(AppColors.transitionProgress, 1.0);

    expect(AppTheme.current.scaffoldBackgroundColor, AppColors.background);

    AppColors.setDark(false);

    await tester.pump();
    await tester.pump();

    expect(AppColors.transitionProgress, 0.0);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Reduced motion produces static loading placeholders', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(320, 640);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.current,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: true, textScaler: TextScaler.linear(2)),
          child: child!,
        ),
        home: const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: DishSkeletonGrid(count: 3),
          ),
        ),
      ),
    );

    await tester.pump();

    final fades = find.descendant(
      of: find.byType(DishSkeletonGrid),
      matching: find.byType(FadeTransition),
    );

    expect(fades, findsNWidgets(3));

    for (final widget in tester.widgetList<FadeTransition>(fades)) {
      expect(widget.opacity.value, 1.0);
    }

    await tester.pump(const Duration(milliseconds: 600));

    for (final widget in tester.widgetList<FadeTransition>(fades)) {
      expect(widget.opacity.value, 1.0);
    }

    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Normal motion preserves loading animation', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.current,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: false),
          child: child!,
        ),
        home: const Scaffold(
          body: SingleChildScrollView(child: DishSkeletonGrid(count: 1)),
        ),
      ),
    );

    final fade = find.descendant(
      of: find.byType(DishSkeletonGrid),
      matching: find.byType(FadeTransition),
    );

    expect(fade, findsOneWidget);

    final before = tester.widget<FadeTransition>(fade).opacity.value;

    await tester.pump(const Duration(milliseconds: 450));

    final after = tester.widget<FadeTransition>(fade).opacity.value;

    expect(after, isNot(closeTo(before, 0.01)));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
