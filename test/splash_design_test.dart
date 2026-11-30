import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lutoreco_system/splash_page.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets('Splash renders correctly in ${dark ? "dark" : "light"} mode', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = dark
          ? const Size(320, 480)
          : const Size(390, 844);

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: dark ? Brightness.dark : Brightness.light,
          ),
          home: const LutoSplashPage(),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2100));

      expect(find.text('Sarap ng lutong bahay.'), findsOneWidget);

      expect(find.text('MADE FOR EVERY KUSINA'), findsOneWidget);

      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
