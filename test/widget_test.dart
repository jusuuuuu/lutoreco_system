import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:lutoreco_system/main.dart';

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

    expect(find.text('Welcome! 👋'), findsOneWidget);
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

    expect(find.text('Welcome! 👋'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));

    expect(tester.takeException(), isNull);
  });

  testWidgets('LutoReco mobile login page has no overflow', (
    WidgetTester tester,
  ) async {
    await setScreenSize(tester, const Size(390, 844));

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome! 👋'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));

    expect(tester.takeException(), isNull);
  });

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
