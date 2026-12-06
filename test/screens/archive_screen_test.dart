import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/archive_screen.dart';
import 'package:messlife/screens/monthly_report_screen.dart';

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

  group('ArchiveScreen', () {
    testWidgets('shows header with title and month count', (tester) async {
      await pumpScreen(tester);
      expect(find.text('ARCHIVE'), findsOneWidget);
      expect(find.text('Past Reports'), findsOneWidget);
      expect(find.text('3 months'), findsOneWidget);
    });

    testWidgets('shows the live report card for the current month',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('November 2026'), findsOneWidget);
          expect(find.text('Current month · still open'), findsOneWidget);
          expect(find.text('Open live report ›'), findsOneWidget);
          expect(find.text('মাসওয়ারি রিপোর্ট'), findsOneWidget);
        });

    testWidgets('lists the three past months as closed reports',
            (tester) async {
          await pumpScreen(tester);
          expect(find.byType(MonthlyReportCard), findsNWidgets(3));
          for (final m in ['July 2026', 'June 2026', 'May 2026']) {
            expect(find.text(m), findsOneWidget);
          }
          expect(find.text('Closed'), findsNWidgets(3));
        });

    testWidgets('each card shows meal rate and meals', (tester) async {
      await pumpScreen(tester);
      expect(find.text('Meal rate ৳52.47 · 187.5 meals'), findsOneWidget);
      expect(find.text('Meal rate ৳49.34 · 181 meals'), findsOneWidget);
      expect(find.text('Meal rate ৳47.95 · 171 meals'), findsOneWidget);
    });

    testWidgets('each card shows bazar, deposit and due metrics',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('Bazar'), findsNWidgets(3));
          expect(find.text('Deposit'), findsNWidgets(3));
          expect(find.text('বকেয়া'), findsNWidgets(3));
          for (final v in [
            '৳9.8k', '৳26.3k', '৳6,089', // July
            '৳8.9k', '৳32.4k', '৳56', // June
            '৳8.2k', '৳30.5k', '৳384', // May
          ]) {
            expect(find.text(v), findsOneWidget);
          }
        });

    testWidgets('each card shows credit and overdue counts', (tester) async {
      await pumpScreen(tester);
      expect(find.text('4 credit · 3 overdue'), findsOneWidget);
      expect(find.text('6 credit · 1 overdue'), findsNWidgets(2));
    });

    testWidgets('each card shows the member initial chips', (tester) async {
      await pumpScreen(tester);
      expect(find.text('A'), findsNWidgets(3));
      expect(find.text('R'), findsNWidgets(3));
      expect(find.text('S'), findsNWidgets(9));
    });

    testWidgets('Open live report opens the monthly report screen',
            (tester) async {
          await pumpScreen(tester);
          await tester.tap(find.text('Open live report ›'));
          await tester.pumpAndSettle();
          expect(find.byType(MonthlyReportScreen), findsOneWidget);
        });

    for (final month in ['July 2026', 'June 2026', 'May 2026']) {
      testWidgets('tapping $month opens its report or shows a fallback',
              (tester) async {
            await pumpScreen(tester);
            await tester.tap(find.text(month));
            await tester.pumpAndSettle();

            if (reportDetailFor(month) != null) {
              expect(find.byType(MonthlyReportScreen), findsOneWidget);
            } else {
              expect(find.byType(MonthlyReportScreen), findsNothing);
              expect(find.text('$month: report data not available yet'),
                  findsOneWidget);
            }
          });
    }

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
  });
}