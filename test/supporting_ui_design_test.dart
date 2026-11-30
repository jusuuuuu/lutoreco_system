import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lutoreco_system/app_theme.dart';
import 'package:lutoreco_system/logout_confirmation_dialog.dart';
import 'package:lutoreco_system/profile_page.dart';
import 'package:lutoreco_system/saved_activity_status.dart';

void main() {
  for (final dark in [false, true]) {
    for (final width in [320.0, 1280.0]) {
      testWidgets('Profile and logout at $width, dark $dark', (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = Size(width, width < 600 ? 640 : 900);

        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(() => AppColors.setDark(false));

        AppColors.setDark(dark);

        bool? result;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.current,
            home: Scaffold(
              body: Builder(
                builder: (context) => ProfilePage(
                  onLogout: () async {
                    result = await showLogoutConfirmation(context);
                  },
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Your profile'), findsOneWidget);
        expect(find.text('Ang iyong kusina.'), findsOneWidget);
        expect(tester.takeException(), isNull);

        final logout = find.text('Logout');

        await tester.scrollUntilVisible(
          logout,
          100,
          scrollable: find.byType(Scrollable),
        );

        await tester.pumpAndSettle();
        await tester.ensureVisible(logout);
        await tester.pumpAndSettle();

        expect(logout.hitTestable(), findsOneWidget);
        await tester.tap(logout.hitTestable());
        await tester.pumpAndSettle();

        expect(find.byType(LogoutConfirmationDialog), findsOneWidget);

        final stay = find.text('Stay on Dashboard');

        await tester.ensureVisible(stay);
        await tester.tap(stay);
        await tester.pumpAndSettle();

        expect(result, false);

        await tester.ensureVisible(logout);
        await tester.pumpAndSettle();
        await tester.ensureVisible(logout);
        await tester.pumpAndSettle();

        expect(logout.hitTestable(), findsOneWidget);
        await tester.tap(logout.hitTestable());
        await tester.pumpAndSettle();

        final confirm = find.text('Yes, log out');

        await tester.ensureVisible(confirm);
        await tester.tap(confirm);
        await tester.pumpAndSettle();

        expect(result, true);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }

  testWidgets('Saved activity error retains its retry action', (tester) async {
    var retries = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SavedActivityStatus(failed: true, onRetry: () => retries++),
        ),
      ),
    );

    expect(
      find.text('Could not load saved activity. Please try again.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Retry'));
    await tester.pump();

    expect(retries, 1);
    expect(tester.takeException(), isNull);
  });
}
