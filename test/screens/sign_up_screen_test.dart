import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/sign_up_screen.dart';

import '../helpers/test_app.dart';

void main() {
  Future<void> pumpSignUp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(buildTestApp(const SignUpScreen()));
    await tester.pumpAndSettle();
  }

  // Field order: 0 name, 1 email, 2 phone, 3 password, 4 confirm password.
  Future<void> fill(WidgetTester tester, int index, String text) =>
      tester.enterText(find.byType(TextField).at(index), text);

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(find.text('Continue →'));
    await tester.pumpAndSettle();
  }

  group('SignUpScreen', () {
    testWidgets('shows title and form labels', (tester) async {
      await pumpSignUp(tester);
      expect(find.text('Create account'), findsOneWidget);
      expect(find.text('Step 1 of 2 — Your details'), findsOneWidget);
      expect(find.text('Male'), findsOneWidget);
      expect(find.text('Female'), findsOneWidget);
      expect(find.text('Continue →'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(5));
    });

    testWidgets('empty form shows all required errors', (tester) async {
      await pumpSignUp(tester);
      await submit(tester);
      expect(find.text('Please enter your full name'), findsOneWidget);
      expect(find.text('Please enter your email'), findsOneWidget);
      expect(find.text('Please enter your phone number'), findsOneWidget);
      expect(find.text('Please enter your password'), findsOneWidget);
      expect(find.text('Please select your gender'), findsOneWidget);
    });

    testWidgets('invalid email is rejected', (tester) async {
      await pumpSignUp(tester);
      await fill(tester, 1, 'bad-email');
      await submit(tester);
      expect(find.text('Please enter a valid email'), findsOneWidget);
    });

    testWidgets('invalid phone number is rejected', (tester) async {
      await pumpSignUp(tester);
      await fill(tester, 2, '123');
      await submit(tester);
      expect(
        find.text('Enter a valid Bangladeshi mobile number'),
        findsOneWidget,
      );
    });

    testWidgets('valid phone number is accepted', (tester) async {
      await pumpSignUp(tester);
      await fill(tester, 2, '01712345678');
      await submit(tester);
      expect(find.text('Enter a valid Bangladeshi mobile number'), findsNothing);
      expect(find.text('Please enter your phone number'), findsNothing);
    });

    testWidgets('short password is rejected', (tester) async {
      await pumpSignUp(tester);
      await fill(tester, 3, 'abc');
      await submit(tester);
      expect(
        find.text('Password must be at least 8 characters'),
        findsOneWidget,
      );
    });

    testWidgets('mismatching confirm password is rejected', (tester) async {
      await pumpSignUp(tester);
      await fill(tester, 3, 'password1');
      await fill(tester, 4, 'password2');
      await submit(tester);
      expect(find.text('Passwords do not match'), findsOneWidget);
    });

    testWidgets('selecting a gender removes the gender error', (tester) async {
      await pumpSignUp(tester);
      await submit(tester);
      expect(find.text('Please select your gender'), findsOneWidget);
      await tester.tap(find.text('Male'));
      await tester.pumpAndSettle();
      expect(find.text('Please select your gender'), findsNothing);
    });

    testWidgets('password visibility icon toggles', (tester) async {
      await pumpSignUp(tester);
      expect(find.byIcon(Icons.visibility_outlined), findsNWidgets(2));
      await tester.tap(find.byIcon(Icons.visibility_outlined).first);
      await tester.pump();
      expect(find.byIcon(Icons.visibility_off_outlined), findsNWidgets(2));
    });

    testWidgets('Sign In link closes the screen', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(buildTestApp(Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SignUpScreen()),
            ),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(SignUpScreen), findsOneWidget);
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();
      expect(find.byType(SignUpScreen), findsNothing);
    });
  });
}