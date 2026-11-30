import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lutoreco_system/app_theme.dart';
import 'package:lutoreco_system/user_dashboard_shell.dart';

void main() {
  for (final dark in [false, true]) {
    for (final width in [320.0, 1280.0]) {
      testWidgets('Dashboard renders at $width in dark mode $dark', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = Size(width, width < 600 ? 640 : 900);

        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(() => AppColors.setDark(false));

        AppColors.setDark(dark);

        var scans = 0;
        var selectedTab = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.current,
            home: UserDashboardShell(
              selectedIndex: 0,
              username: 'Home Cook',
              onSelectTab: (index) => selectedTab = index,
              onLogout: () {},
              content: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: UserHomeOverview(
                  ingredientCount: 3,
                  matchCount: 5,
                  loading: false,
                  onScan: () => scans++,
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Kumusta, Kusinero!'), findsOneWidget);

        expect(
          find.byKey(const ValueKey('dashboard-culinary-photo')),
          findsOneWidget,
        );

        expect(find.text('Your kitchen overview'), findsOneWidget);

        final scanButton = find.byKey(const ValueKey('dashboard-scan-action'));

        expect(scanButton, findsOneWidget);

        await tester.ensureVisible(scanButton);
        await tester.tap(scanButton);
        await tester.pumpAndSettle();

        expect(scans, 1);

        await tester.tap(find.text('Scan'));
        await tester.pumpAndSettle();

        expect(selectedTab, 1);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
