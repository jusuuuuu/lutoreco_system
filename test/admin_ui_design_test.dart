import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lutoreco_system/admin_account_tools.dart';
import 'package:lutoreco_system/admin_recipe_form.dart';
import 'package:lutoreco_system/app_theme.dart';

void main() {
  for (final dark in [false, true]) {
    for (final width in [320.0, 1280.0]) {
      testWidgets('Admin dialogs at $width, dark $dark', (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = Size(width, width < 600 ? 640 : 900);

        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(() => AppColors.setDark(false));

        AppColors.setDark(dark);

        bool? confirmed;
        bool? recipeSaved;
        bool? passwordChanged;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.current,
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    TextButton(
                      onPressed: () async {
                        confirmed = await confirmUserAction(
                          context,
                          title: 'Delete user?',
                          message: 'Confirm account deletion.',
                          action: 'Yes, delete user',
                          destructive: true,
                        );
                      },
                      child: const Text('Test confirmation'),
                    ),
                    TextButton(
                      onPressed: () async {
                        recipeSaved = await showAdminRecipeForm(context, null);
                      },
                      child: const Text('Test recipe form'),
                    ),
                    TextButton(
                      onPressed: () async {
                        passwordChanged = await showAdminPasswordChange(
                          context,
                        );
                      },
                      child: const Text('Test password form'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        Future<void> tapVisible(String label) async {
          final target = find.text(label);
          expect(target, findsOneWidget);

          await tester.ensureVisible(target);
          await tester.pumpAndSettle();

          expect(target.hitTestable(), findsOneWidget);
          await tester.tap(target.hitTestable());
          await tester.pumpAndSettle();
        }

        await tapVisible('Test confirmation');
        expect(find.text('Delete user?'), findsOneWidget);
        await tapVisible('Cancel');
        expect(confirmed, false);

        await tapVisible('Test confirmation');
        await tapVisible('Yes, delete user');
        expect(confirmed, true);

        await tapVisible('Test recipe form');
        expect(find.text('Add Filipino Dish'), findsOneWidget);
        expect(find.text('Choose dish image'), findsOneWidget);

        await tapVisible('Save dish');

        expect(find.text('This field is required.'), findsWidgets);

        expect(recipeSaved, isNull);
        expect(tester.takeException(), isNull);

        await tapVisible('Cancel');
        expect(recipeSaved, false);

        await tapVisible('Test password form');
        expect(find.text('Change admin password'), findsOneWidget);

        await tapVisible('Send verification code');

        expect(find.text('Enter current password.'), findsOneWidget);

        expect(passwordChanged, isNull);
        expect(tester.takeException(), isNull);

        await tapVisible('Cancel');
        expect(passwordChanged, false);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
