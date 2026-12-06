import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/monthly_report_screen.dart';

import '../helpers/test_app.dart';

void main() {
  // Simple data: rate 50, so cost = meals * 50.
  //  Amina : 20 meals -> cost 1000, paid 1500 -> +500
  //  Bashir: 10 meals -> cost  500, paid  200 -> -300
  //  Chitra: 10 meals -> cost  500, paid  500 ->    0
  const members = [
    ReportMember(fullName: 'Amina Khatun', meals: 20, paid: 1500, isYou: true),
    ReportMember(fullName: 'Bashir Ahmed', meals: 10, paid: 200),
    ReportMember(fullName: 'Chitra Das', meals: 10, paid: 500),
  ];

  const report = MonthReportData(
    year: 2026,
    month: 8,
    bazar: 2000,
    totalMeals: 40,
    mealRate: 50,
    isLive: true,
    members: members,
  );

  Future<void> pumpScreen(
      WidgetTester tester, {
        MonthReportData data = report,
      }) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(buildTestApp(MonthlyReportScreen(report: data)));
    await tester.pumpAndSettle();
  }

  Future<void> pumpPushed(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(buildTestApp(Builder(
      builder: (context) => Scaffold(
        body: ElevatedButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const MonthlyReportScreen(report: report),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder richText(String text) =>
      find.textContaining(text, findRichText: true);

  group('MonthReportData', () {
    test('title uses the full month name and year', () {
      expect(report.title, 'August 2026');
      const jan = MonthReportData(
        year: 2027,
        month: 1,
        bazar: 0,
        totalMeals: 0,
        mealRate: 0,
        isLive: false,
        members: [],
      );
      expect(jan.title, 'January 2027');
    });

    test('costOf rounds meals x rate', () {
      expect(report.costOf(members[0]), 1000);
      const m = ReportMember(fullName: 'X', meals: 33.5, paid: 0);
      const r = MonthReportData(
        year: 2026,
        month: 8,
        bazar: 0,
        totalMeals: 33.5,
        mealRate: 56.12,
        isLive: true,
        members: [m],
      );
      expect(r.costOf(m), (33.5 * 56.12).round());
    });

    test('balanceOf is paid minus cost', () {
      expect(report.balanceOf(members[0]), 500);
      expect(report.balanceOf(members[1]), -300);
      expect(report.balanceOf(members[2]), 0);
    });

    test('totals are computed from the members', () {
      expect(report.totalDeposit, 2200);
      expect(report.extraCredit, 500);
      expect(report.overdue, 300);
      expect(report.netBalance, 200);
    });

    test('overdue and credit member lists exclude settled members', () {
      expect(report.overdueMembers.map((m) => m.fullName), ['Bashir Ahmed']);
      expect(report.creditMembers.map((m) => m.fullName), ['Amina Khatun']);
    });

    test('shortName is the first word of the full name', () {
      expect(members[0].shortName, 'Amina');
      expect(
        const ReportMember(fullName: '  Solo  ', meals: 1, paid: 1).shortName,
        'Solo',
      );
    });

    test('isYou defaults to false', () {
      expect(members[1].isYou, isFalse);
      expect(members[0].isYou, isTrue);
    });

    test('an empty member list gives zero totals', () {
      const empty = MonthReportData(
        year: 2026,
        month: 1,
        bazar: 0,
        totalMeals: 0,
        mealRate: 0,
        isLive: true,
        members: [],
      );
      expect(empty.totalDeposit, 0);
      expect(empty.extraCredit, 0);
      expect(empty.overdue, 0);
      expect(empty.netBalance, 0);
    });
  });

  group('Sample data helpers', () {
    test('reportDetailFor finds archived months by title', () {
      expect(reportDetailFor('July 2026'), same(sampleJuly2026));
      expect(reportDetailFor('August 2026'), same(sampleAugust2026));
    });

    test('reportDetailFor returns null for unknown months', () {
      expect(reportDetailFor('March 2020'), isNull);
      expect(reportDetailFor(''), isNull);
    });

    test('July is closed and August is live', () {
      expect(sampleJuly2026.isLive, isFalse);
      expect(sampleAugust2026.isLive, isTrue);
    });

    test('November sample reuses the August figures and is live', () {
      expect(sampleNovember2026.month, 11);
      expect(sampleNovember2026.isLive, isTrue);
      expect(sampleNovember2026.bazar, sampleAugust2026.bazar);
      expect(sampleNovember2026.members, sampleAugust2026.members);
    });
  });

  group('Header', () {
    testWidgets('shows title, month and Live status', (tester) async {
      await pumpScreen(tester);
      expect(find.text('MONTHLY REPORT'), findsOneWidget);
      expect(find.text('August 2026'), findsOneWidget);
      expect(find.text('Live'), findsOneWidget);
      expect(find.byIcon(Icons.trending_up_rounded), findsWidgets);
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    });

    testWidgets('closed report shows Closed status with a lock',
            (tester) async {
          await pumpScreen(tester, data: sampleJuly2026);
          expect(find.text('July 2026'), findsOneWidget);
          expect(find.text('Closed'), findsOneWidget);
          expect(find.text('Live'), findsNothing);
          expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
        });

    testWidgets('back arrow closes the screen', (tester) async {
      await pumpPushed(tester);
      expect(find.byType(MonthlyReportScreen), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(MonthlyReportScreen), findsNothing);
    });
  });

  group('Overview card', () {
    testWidgets('shows the snapshot header', (tester) async {
      await pumpScreen(tester);
      expect(find.text('REPORT OVERVIEW'), findsOneWidget);
      expect(find.text('Monthly snapshot'), findsOneWidget);
      expect(find.byIcon(Icons.calendar_today_outlined), findsOneWidget);
    });

    testWidgets('shows bazar, meals and meal rate', (tester) async {
      await pumpScreen(tester);
      expect(find.text('BAZAR'), findsOneWidget);
      expect(find.text('MEALS'), findsWidgets); // overview + table heading
      expect(find.text('MEAL RATE'), findsOneWidget);
      expect(find.text('৳2,000'), findsOneWidget);
      expect(find.text('40'), findsOneWidget);
      expect(find.text('৳50.00'), findsOneWidget);
    });

    testWidgets('shows total deposit and positive net balance',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('TOTAL DEPOSIT'), findsOneWidget);
          expect(find.text('NET BALANCE'), findsOneWidget);
          expect(find.text('৳2,200'), findsOneWidget);
          expect(find.text('+৳200'), findsOneWidget);
        });

    testWidgets('negative net balance is shown with a minus sign',
            (tester) async {
          const negative = MonthReportData(
            year: 2026,
            month: 9,
            bazar: 1000,
            totalMeals: 20,
            mealRate: 50,
            isLive: true,
            members: [
              ReportMember(fullName: 'Only One', meals: 20, paid: 0),
            ],
          );
          await pumpScreen(tester, data: negative);
          expect(find.text('-৳1,000'), findsWidgets); // net balance + overdue list
          expect(find.text('+৳1,000'), findsNothing);
        });

    testWidgets('fractional meals show one decimal', (tester) async {
      await pumpScreen(tester, data: sampleAugust2026);
      expect(find.text('191.5'), findsOneWidget);
      expect(find.text('৳56.12'), findsOneWidget);
    });
  });

  group('Credit and overdue tiles', () {
    testWidgets('show amounts and member counts', (tester) async {
      await pumpScreen(tester);
      expect(find.text('EXTRA CREDIT'), findsWidgets); // tile + list
      expect(find.text('OVERDUE'), findsOneWidget);
      expect(find.text('+৳500'), findsWidgets);
      expect(find.text('৳300'), findsWidgets);
      expect(find.text('1 members'), findsNWidgets(2));
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    });

    testWidgets('show zero when nobody has a credit or a due',
            (tester) async {
          const settled = MonthReportData(
            year: 2026,
            month: 9,
            bazar: 1000,
            totalMeals: 20,
            mealRate: 50,
            isLive: true,
            members: [
              ReportMember(fullName: 'Even Steven', meals: 20, paid: 1000),
            ],
          );
          await pumpScreen(tester, data: settled);
          expect(find.text('+৳0'), findsOneWidget);
          expect(find.text('৳0'), findsOneWidget);
          expect(find.text('0 members'), findsNWidgets(2));
        });
  });

  group('Member stats table', () {
    testWidgets('shows header, count and column titles', (tester) async {
      await pumpScreen(tester);
      expect(find.text('AUGUST 2026'), findsOneWidget);
      expect(find.text('Member Meal Stats'), findsOneWidget);
      expect(find.text('3 members'), findsOneWidget);
      for (final h in ['NAME', 'COST', 'PAID', 'BAL']) {
        expect(find.text(h), findsOneWidget);
      }
    });

    testWidgets('shows first names and avatar initials', (tester) async {
      await pumpScreen(tester);
      expect(richText('Amina'), findsOneWidget);
      expect(richText('Bashir'), findsOneWidget);
      expect(richText('Chitra'), findsOneWidget);
      expect(find.text('A'), findsOneWidget);
      expect(find.text('B'), findsOneWidget);
      expect(find.text('C'), findsOneWidget);
    });

    testWidgets('marks only the current user with YOU', (tester) async {
      await pumpScreen(tester);
      expect(richText('YOU'), findsOneWidget);
    });

    testWidgets('shows meals, cost and paid per member', (tester) async {
      await pumpScreen(tester);
      expect(find.text('20'), findsOneWidget);
      expect(find.text('10'), findsNWidgets(2));
      expect(find.text('৳1000'), findsOneWidget); // plain, no commas
      expect(find.text('৳500'), findsNWidgets(2)); // Bashir + Chitra cost
      expect(find.text('৳1500'), findsOneWidget);
      expect(find.text('৳200'), findsOneWidget);
    });

    testWidgets('balance pills show sign for credit, due and settled',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('+৳500'), findsWidgets);
          expect(find.text('-৳300'), findsWidgets);
          expect(find.text('+৳0'), findsOneWidget); // settled member
        });

    testWidgets('empty first name shows a question mark', (tester) async {
      const odd = MonthReportData(
        year: 2026,
        month: 9,
        bazar: 0,
        totalMeals: 0,
        mealRate: 0,
        isLive: true,
        members: [ReportMember(fullName: '', meals: 0, paid: 0)],
      );
      await pumpScreen(tester, data: odd);
      expect(find.text('?'), findsOneWidget);
    });
  });

  group('Overdue and credit lists', () {
    testWidgets('overdue list shows full names with plain amounts',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('AMOUNT OVERDUE'), findsOneWidget);
          expect(find.text('Bashir Ahmed'), findsOneWidget);
          expect(find.text('৳300'), findsWidgets);
        });

    testWidgets('credit list shows full names with signed amounts',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('Amina Khatun'), findsOneWidget);
          expect(find.text('+৳500'), findsWidgets);
        });

    testWidgets('settled members are in neither list', (tester) async {
      await pumpScreen(tester);
      expect(find.text('Chitra Das'), findsNothing);
    });

    testWidgets('lists are hidden when nobody qualifies', (tester) async {
      const settled = MonthReportData(
        year: 2026,
        month: 9,
        bazar: 1000,
        totalMeals: 20,
        mealRate: 50,
        isLive: true,
        members: [
          ReportMember(fullName: 'Even Steven', meals: 20, paid: 1000),
        ],
      );
      await pumpScreen(tester, data: settled);
      expect(find.text('AMOUNT OVERDUE'), findsNothing);
      expect(find.text('Even Steven'), findsNothing);
    });

    testWidgets('overdue-only report hides the credit list', (tester) async {
      const dueOnly = MonthReportData(
        year: 2026,
        month: 9,
        bazar: 1000,
        totalMeals: 20,
        mealRate: 50,
        isLive: true,
        members: [ReportMember(fullName: 'Late Payer', meals: 20, paid: 0)],
      );
      await pumpScreen(tester, data: dueOnly);
      expect(find.text('AMOUNT OVERDUE'), findsOneWidget);
      expect(find.text('Late Payer'), findsOneWidget);
      expect(find.text('EXTRA CREDIT'), findsOneWidget); // tile only
    });
  });

  group('Action buttons', () {
    testWidgets('shows Share and Download buttons', (tester) async {
      await pumpScreen(tester);
      expect(find.text('Share report'), findsOneWidget);
      expect(find.text('Download'), findsOneWidget);
      expect(find.byIcon(Icons.share_outlined), findsOneWidget);
      expect(find.byIcon(Icons.download_outlined), findsOneWidget);
    });

    testWidgets('Share copies a summary to the clipboard', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
            (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));

      await pumpScreen(tester);
      await tester.tap(find.text('Share report'));
      await tester.pumpAndSettle();

      expect(find.text('Report copied to clipboard'), findsOneWidget);
      expect(copied, isNotNull);
      expect(copied, contains('MessLife BD - August 2026'));
      expect(copied, contains('Bazar: ৳2,000'));
      expect(copied, contains('Meals: 40'));
      expect(copied, contains('Rate: ৳50.00'));
      expect(copied, contains('Deposit: ৳2,200'));
      expect(copied, contains('Net: +৳200'));
      expect(copied, contains('Amina: 20 meals, cost ৳1000, paid ৳1500'));
      expect(copied, contains('bal +৳500'));
      expect(copied, contains('Bashir: 10 meals, cost ৳500, paid ৳200'));
      expect(copied, contains('bal -৳300'));
    });

    testWidgets('Download shows the coming soon message', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Download'));
      await tester.pumpAndSettle();
      expect(find.text('Download coming soon'), findsOneWidget);
    });
  });

  group('Bottom navigation', () {
    testWidgets('shows all five tabs', (tester) async {
      await pumpScreen(tester);
      for (final label in ['Home', 'Daily', 'Request', 'Chat', 'Bazar']) {
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('Home returns to the root screen', (tester) async {
      await pumpPushed(tester);
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.byType(MonthlyReportScreen), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('other tabs do nothing', (tester) async {
      await pumpPushed(tester);
      await tester.tap(find.text('Daily'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chat'));
      await tester.pumpAndSettle();
      expect(find.byType(MonthlyReportScreen), findsOneWidget);
    });
  });
}