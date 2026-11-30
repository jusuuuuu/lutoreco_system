import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:lutoreco_system/main.dart';
import 'package:lutoreco_system/app_theme.dart';
import 'package:lutoreco_system/lutoreco_auth_shell.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  Future<void> setScreenSize(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('LutoReco desktop login page loads correctly', (
    WidgetTester tester,
  ) async {
    await setScreenSize(tester, const Size(1280, 800));

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome to LutoReco'), findsOneWidget);
    expect(find.text("Let's cook"), findsOneWidget);
    expect(find.text('Create an account'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));

    expect(tester.takeException(), isNull);
  });

  testWidgets('LutoReco tablet login page has no overflow', (
    WidgetTester tester,
  ) async {
    await setScreenSize(tester, const Size(800, 600));

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome to LutoReco'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));

    expect(tester.takeException(), isNull);
  });

  testWidgets('LutoReco mobile login page has no overflow', (
    WidgetTester tester,
  ) async {
    await setScreenSize(tester, const Size(390, 844));

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome to LutoReco'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));

    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets(
      'Registration branding renders in ${dark ? "dark" : "light"} mode',
      (tester) async {
        await setScreenSize(
          tester,
          dark ? const Size(320, 568) : const Size(1280, 900),
        );

        AppColors.setDark(dark);

        addTearDown(() => AppColors.setDark(false));

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.current,
            home: LutoRecoAuthShell(
              isRegistration: true,
              onSwitch: () {},
              child: const Text('Registration form placeholder'),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Maligayang pagdating!'), findsOneWidget);

        expect(
          find.byKey(const ValueKey('auth-culinary-photo')),
          findsOneWidget,
        );

        expect(find.text('Registration form placeholder'), findsOneWidget);

        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('LutoReco validates empty login fields', (
    WidgetTester tester,
  ) async {
    await setScreenSize(tester, const Size(1280, 800));

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    final loginButton = find.text("Let's cook");

    await tester.ensureVisible(loginButton);
    await tester.tap(loginButton);
    await tester.pumpAndSettle();

    expect(find.text('Username or email is required'), findsOneWidget);

    expect(find.text('Password is required'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });
}
