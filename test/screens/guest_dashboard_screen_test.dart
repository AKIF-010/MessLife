import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/guest_dashboard_screen.dart';
import 'package:messlife/screens/login_screen.dart';
import 'package:messlife/screens/placeholder_screens.dart';

import '../helpers/test_app.dart';

void main() {
  Future<void> pumpDashboard(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(buildTestApp(const GuestDashboardScreen()));
    await tester.pumpAndSettle();
  }

  group('GuestDashboardScreen', () {
    testWidgets('shows headline and the three action cards', (tester) async {
      await pumpDashboard(tester);
      expect(find.text('Manage your mess, effortlessly.'), findsOneWidget);
      expect(find.text('WHAT WOULD YOU LIKE TO DO?'), findsOneWidget);
      expect(find.text('Find a Mess'), findsOneWidget);
      expect(find.text('Create Your Mess'), findsOneWidget);
      expect(find.text('Join with Code'), findsOneWidget);
    });

    testWidgets('shows the sign-in link for existing users', (tester) async {
      await pumpDashboard(tester);
      expect(find.text('Already have an account?'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
    });

    testWidgets('Find a Mess opens FindMessScreen without login',
            (tester) async {
          await pumpDashboard(tester);
          await tester.tap(find.text('Find a Mess'));
          await tester.pumpAndSettle();
          expect(find.byType(FindMessScreen), findsOneWidget);
        });

    testWidgets('Sign In opens LoginScreen', (tester) async {
      await pumpDashboard(tester);
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('switching to Bangla changes the headline', (tester) async {
      await pumpDashboard(tester);
      await tester.tap(find.text('বাং'));
      await tester.pumpAndSettle();
      expect(find.text('Manage your mess, effortlessly.'), findsNothing);
    });
  });
}