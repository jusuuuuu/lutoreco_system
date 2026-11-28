import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lutoreco_system/app_theme.dart';

void main() {
  setUp(() {
    AppColors.setDark(false);
  });

  tearDown(() {
    AppColors.setDark(false);
  });

  test('original light and dark palettes are preserved', () {
    AppColors.setDark(false);

    expect(AppColors.background, const Color(0xFFFAF4EE));

    expect(AppTheme.current.scaffoldBackgroundColor, AppColors.background);

    AppColors.setDark(true);

    expect(AppColors.background, const Color(0xFF1C1715));

    expect(AppTheme.current.scaffoldBackgroundColor, AppColors.background);
  });

  testWidgets('custom palette and Flutter theme animate together', (
    tester,
  ) async {
    await tester.pumpWidget(
      AppThemeTransition(
        builder: (context, dark) {
          return const SizedBox.shrink();
        },
      ),
    );

    final light = AppColors.background;

    AppColors.setDark(true);

    await tester.pump();

    await tester.pump(const Duration(milliseconds: 150));

    expect(AppColors.transitionProgress, greaterThan(0.0));

    expect(AppColors.transitionProgress, lessThan(1.0));

    expect(AppColors.background, isNot(light));

    expect(AppTheme.current.scaffoldBackgroundColor, AppColors.background);

    expect(AppTheme.current.colorScheme.primary, AppColors.primary);

    await tester.pumpAndSettle();

    expect(AppColors.transitionProgress, 1.0);

    expect(AppColors.background, const Color(0xFF1C1715));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('rapid theme reversal continues from current progress', (
    tester,
  ) async {
    await tester.pumpWidget(
      AppThemeTransition(
        builder: (context, dark) {
          return const SizedBox.shrink();
        },
      ),
    );

    AppColors.setDark(true);

    await tester.pump();

    await tester.pump(const Duration(milliseconds: 120));

    final before = AppColors.transitionProgress;

    expect(before, greaterThan(0.0));
    expect(before, lessThan(1.0));

    AppColors.setDark(false);

    await tester.pump();

    expect(AppColors.transitionProgress, closeTo(before, 0.01));

    await tester.pumpAndSettle();

    expect(AppColors.transitionProgress, 0.0);

    expect(AppColors.background, const Color(0xFFFAF4EE));

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
