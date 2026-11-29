import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/forgot_password_screen.dart';
import 'package:messlife/screens/login_screen.dart';
import 'package:messlife/screens/sign_up_screen.dart';

import '../helpers/test_app.dart';

void main() {
  Future<void> pumpLogin(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(buildTestApp(const LoginScreen()));
    await tester.pumpAndSettle();
  }

  group('LoginScreen', () {
    testWidgets('shows title, banner and main buttons', (tester) async {
      await pumpLogin(tester);
      expect(find.text('Welcome back!'), findsOneWidget);
      expect(find.text('Sign in to manage your mess'), findsOneWidget);
      expect(
        find.text('Sign in or register to create and manage your mess.'),
        findsOneWidget,
      );
      expect(find.text('Sign In'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Forgot password?'), findsOneWidget);
      expect(find.text('Sign Up'), findsOneWidget);
    });

    testWidgets('empty form shows email and password required errors',
            (tester) async {
          await pumpLogin(tester);
          await tester.tap(find.text('Sign In'));
          await tester.pumpAndSettle();
          expect(find.text('Please enter your email'), findsOneWidget);
          expect(find.text('Please enter your password'), findsOneWidget);
        });

    testWidgets('invalid email shows invalid error only for email',
            (tester) async {
          await pumpLogin(tester);
          await tester.enterText(find.byType(TextField).at(0), 'bad-email');
          await tester.enterText(find.byType(TextField).at(1), 'secret');
          await tester.tap(find.text('Sign In'));
          await tester.pumpAndSettle();
          expect(find.text('Please enter a valid email'), findsOneWidget);
          expect(find.text('Please enter your password'), findsNothing);
        });

    testWidgets('password visibility icon toggles', (tester) async {
      await pumpLogin(tester);
      expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pump();
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
      expect(find.byIcon(Icons.visibility_outlined), findsNothing);
    });

    testWidgets('remember me is ticked by default and can be unticked',
            (tester) async {
          await pumpLogin(tester);
          expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
          await tester.tap(find.byType(Checkbox));
          await tester.pump();
          expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
        });

    testWidgets('Forgot password opens ForgotPasswordScreen', (tester) async {
      await pumpLogin(tester);
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    });

    testWidgets('Sign Up link opens SignUpScreen', (tester) async {
      await pumpLogin(tester);
      await tester.tap(find.text('Sign Up'));
      await tester.pumpAndSettle();
      expect(find.byType(SignUpScreen), findsOneWidget);
    });

    testWidgets('switching to Bangla changes the title', (tester) async {
      await pumpLogin(tester);
      await tester.tap(find.text('বাং'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back!'), findsNothing);
    });
  });
}