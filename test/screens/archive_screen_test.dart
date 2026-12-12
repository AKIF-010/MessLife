// File: test/screens/archive_screen_test.dart
//
// Black-box tests for ArchiveScreen. The screen now reads live Firestore data,
// so these tests only cover what a user sees when NO closed months are
// available (no mess loaded / no locked months). Tests that tap a month and
// check the loaded report need a Firestore fake (e.g. fake_cloud_firestore)
// and a fake LiveMess; see the notes at the bottom.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/archive_screen.dart';

import '../helpers/test_app.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(buildTestApp(const ArchiveScreen()));
    await tester.pumpAndSettle();
  }

  group('ArchiveScreen (no closed months)', () {
    testWidgets('shows header with title', (tester) async {
      await pumpScreen(tester);
      expect(find.text('ARCHIVE'), findsOneWidget);
      expect(find.text('Past Reports'), findsOneWidget);
    });

    testWidgets('shows zero months and no report cards', (tester) async {
      await pumpScreen(tester);
      expect(find.text('0 months'), findsOneWidget);
      expect(find.byType(MonthlyReportCard), findsNothing);
      expect(find.text('Closed'), findsNothing);
    });

    testWidgets('shows the Bengali section title', (tester) async {
      await pumpScreen(tester);
      expect(find.text('মাসওয়ারি রিপোর্ট'), findsOneWidget);
    });

    testWidgets('shows the empty state', (tester) async {
      await pumpScreen(tester);
      expect(find.text('No past reports yet'), findsOneWidget);
    });

    testWidgets('shows the bottom navigation', (tester) async {
      await pumpScreen(tester);
      for (final label in ['Home', 'Daily', 'Request', 'Chat', 'Bazar']) {
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('back arrow closes the screen', (tester) async {
      tester.view.physicalSize = const Size(1080, 2800);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(buildTestApp(Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ArchiveScreen()),
            ),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(ArchiveScreen), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(ArchiveScreen), findsNothing);
    });

    testWidgets('Home tab closes the screen', (tester) async {
      tester.view.physicalSize = const Size(1080, 2800);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(buildTestApp(Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ArchiveScreen()),
            ),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.byType(ArchiveScreen), findsNothing);
    });
  });

  // With a Firestore fake seeded with locked months you can add, e.g.:
  //  - header shows "N months" (singular "1 month" for one)
  //  - one MonthlyReportCard per locked month, newest first
  //  - each card shows meal rate, meals, bazar, deposit, due, credit/overdue
  //  - the current month is not listed as a past report
  //  - tapping a card opens MonthlyReportScreen with that month's members
  //  - a read failure shows "Couldn't load <month>" and stays on the archive
}