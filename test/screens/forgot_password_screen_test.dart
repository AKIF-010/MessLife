import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/forgot_password_screen.dart';

import '../helpers/test_app.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester, {String email = ''}) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      buildTestApp(ForgotPasswordScreen(initialEmail: email)),
    );
    await tester.pumpAndSettle();
  }

  group('ForgotPasswordScreen', () {
    testWidgets('shows English texts and buttons', (tester) async {
      await pumpScreen(tester);
      expect(find.text('Reset Password'), findsOneWidget);
      expect(find.text('Send Reset Link'), findsOneWidget);
      expect(find.text('Back to Sign In'), findsOneWidget);
    });

    testWidgets('prefills the email from initialEmail', (tester) async {
      await pumpScreen(tester, email: 'a@b.com');
      expect(find.text('a@b.com'), findsOneWidget);
    });

    testWidgets('empty email shows required error', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Send Reset Link'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter your email'), findsOneWidget);
    });

    testWidgets('invalid email shows invalid error', (tester) async {
      await pumpScreen(tester);
      await tester.enterText(find.byType(TextField), 'not-an-email');
      await tester.tap(find.text('Send Reset Link'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter a valid email'), findsOneWidget);
    });

    testWidgets('switching to Bangla changes the texts', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('বাং'));
      await tester.pumpAndSettle();
      expect(find.text('Send Reset Link'), findsNothing);
      expect(find.text('রিসেট লিংক পাঠান'), findsOneWidget);
    });

    testWidgets('Back to Sign In closes the screen', (tester) async {
      tester.view.physicalSize = const Size(1080, 2200);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(buildTestApp(Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
            ),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);

      await tester.tap(find.text('Back to Sign In'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsNothing);
    });
  });
}