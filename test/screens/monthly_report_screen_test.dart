// File: test/screens/monthly_report_screen_test.dart
//
// Black-box tests: inputs go in through the public constructors, and only
// the outputs (computed totals and what the user sees on screen) are checked.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/monthly_report_screen.dart';

import '../helpers/test_app.dart';

void main() {
  //  Amina : 20 meals, cost 1000, paid 1500 -> +500 (current user)
  //  Bashir: 10 meals, cost  500, paid  200 -> -300
  //  Chitra: 10 meals, cost  500, paid  500 ->    0
  const members = [
    ReportMember(
      fullName: 'Amina Khatun',
      meals: 20,
      paid: 1500,
      cost: 1000,
      balance: 500,
      isYou: true,
    ),
    ReportMember(
      fullName: 'Bashir Ahmed',
      meals: 10,
      paid: 200,
      cost: 500,
      balance: -300,
    ),
    ReportMember(
      fullName: 'Chitra Das',
      meals: 10,
      paid: 500,
      cost: 500,
      balance: 0,
    ),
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

  const closedReport = MonthReportData(
    year: 2026,
    month: 7,
    bazar: 2000,
    totalMeals: 40,
    mealRate: 50,
    isLive: false,
    members: members,
  );

  const emptyReport = MonthReportData(
    year: 2026,
    month: 1,
    bazar: 0,
    totalMeals: 0,
    mealRate: 0,
    isLive: false,
    members: [],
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

  group('MonthReportData outputs', () {
    test('title is full month name and year', () {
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

    test('costOf and balanceOf return the stored member values', () {
      expect(report.costOf(members[0]), 1000);
      expect(report.balanceOf(members[0]), 500);
      expect(report.balanceOf(members[1]), -300);
      expect(report.balanceOf(members[2]), 0);
    });

    test('cost is NOT derived from meals x rate (rent/utility included)', () {
      const m = ReportMember(
        fullName: 'Rent Payer',
        meals: 10,
        paid: 2000,
        cost: 1800, // 10 meals x 50 = 500, plus rent and utility
        balance: 200,
      );
      const r = MonthReportData(
        year: 2026,
        month: 8,
        bazar: 500,
        totalMeals: 10,
        mealRate: 50,
        isLive: false,
        members: [m],
      );
      expect(r.costOf(m), 1800);
    });

    test('totals are computed from the members', () {
      expect(report.totalDeposit, 2200);
      expect(report.extraCredit, 500);
      expect(report.overdue, 300);
      expect(report.netBalance, 200);
    });

    test('overdue and credit lists exclude settled members', () {
      expect(report.overdueMembers.map((m) => m.fullName), ['Bashir Ahmed']);
      expect(report.creditMembers.map((m) => m.fullName), ['Amina Khatun']);
    });

    test('shortName is the first word of the full name', () {
      expect(members[0].shortName, 'Amina');
      expect(
        const ReportMember(
          fullName: '  Solo  ',
          meals: 1,
          paid: 1,
          cost: 1,
          balance: 0,
        ).shortName,
        'Solo',
      );
      expect(
        const ReportMember(
          fullName: '',
          meals: 0,
          paid: 0,
          cost: 0,
          balance: 0,
        ).shortName,
        '',
      );
    });

    test('isYou defaults to false', () {
      expect(members[1].isYou, isFalse);
      expect(members[0].isYou, isTrue);
    });

    test('an empty member list gives zero totals', () {
      expect(emptyReport.totalDeposit, 0);
      expect(emptyReport.extraCredit, 0);
      expect(emptyReport.overdue, 0);
      expect(emptyReport.netBalance, 0);
      expect(emptyReport.overdueMembers, isEmpty);
      expect(emptyReport.creditMembers, isEmpty);
    });
  });

  group('Header', () {
    testWidgets('live report shows title, month and Live status',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('MONTHLY REPORT'), findsOneWidget);
          expect(find.text('August 2026'), findsOneWidget);
          expect(find.text('Live'), findsOneWidget);
          expect(find.text('Closed'), findsNothing);
          expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
        });

    testWidgets('closed report shows Closed status with a lock',
            (tester) async {
          await pumpScreen(tester, data: closedReport);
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
    });

    testWidgets('shows bazar, meals and meal rate', (tester) async {
      await pumpScreen(tester);
      expect(find.text('BAZAR'), findsOneWidget);
      expect(find.text('MEALS'), findsWidgets);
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
              ReportMember(
                fullName: 'Only One',
                meals: 20,
                paid: 0,
                cost: 1000,
                balance: -1000,
              ),
            ],
          );
          await pumpScreen(tester, data: negative);
          expect(find.text('-৳1,000'), findsWidgets);
          expect(find.text('+৳1,000'), findsNothing);
        });

    testWidgets('fractional meals and rate are shown', (tester) async {
      const frac = MonthReportData(
        year: 2026,
        month: 8,
        bazar: 10740,
        totalMeals: 191.5,
        mealRate: 56.12,
        isLive: true,
        members: [],
      );
      await pumpScreen(tester, data: frac);
      expect(find.text('191.5'), findsOneWidget);
      expect(find.text('৳56.12'), findsOneWidget);
      expect(find.text('৳10,740'), findsOneWidget);
    });
  });

  group('Credit and overdue tiles', () {
    testWidgets('show amounts and singular member counts', (tester) async {
      await pumpScreen(tester);
      expect(find.text('OVERDUE'), findsOneWidget);
      expect(find.text('EXTRA CREDIT'), findsWidgets);
      expect(find.text('+৳500'), findsWidgets);
      expect(find.text('৳300'), findsWidgets);
      expect(find.text('1 member'), findsNWidgets(2));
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
              ReportMember(
                fullName: 'Even Steven',
                meals: 20,
                paid: 1000,
                cost: 1000,
                balance: 0,
              ),
            ],
          );
          await pumpScreen(tester, data: settled);
          expect(find.text('+৳0'), findsOneWidget);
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
      expect(find.text('৳1000'), findsOneWidget); // Amina cost
      expect(find.text('৳1500'), findsOneWidget); // Amina paid
      expect(find.text('৳200'), findsOneWidget); // Bashir paid
      // Bashir cost + Chitra cost + Chitra paid
      expect(find.text('৳500'), findsNWidgets(3));
    });

    testWidgets('balance pills show sign for credit, due and settled',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('+৳500'), findsWidgets);
          expect(find.text('-৳300'), findsOneWidget);
          expect(find.text('৳0'), findsOneWidget); // Chitra is settled
        });

    testWidgets('empty name shows a question mark', (tester) async {
      const odd = MonthReportData(
        year: 2026,
        month: 9,
        bazar: 0,
        totalMeals: 0,
        mealRate: 0,
        isLive: true,
        members: [
          ReportMember(
            fullName: '',
            meals: 0,
            paid: 0,
            cost: 0,
            balance: 0,
          ),
        ],
      );
      await pumpScreen(tester, data: odd);
      expect(find.text('?'), findsOneWidget);
    });

    testWidgets('one member uses the singular label', (tester) async {
      const one = MonthReportData(
        year: 2026,
        month: 9,
        bazar: 0,
        totalMeals: 0,
        mealRate: 0,
        isLive: true,
        members: [
          ReportMember(
            fullName: 'Solo Member',
            meals: 0,
            paid: 0,
            cost: 0,
            balance: 0,
          ),
        ],
      );
      await pumpScreen(tester, data: one);
      expect(find.text('1 member'), findsWidgets);
      expect(find.text('1 members'), findsNothing);
    });

    testWidgets('no members shows an empty message', (tester) async {
      await pumpScreen(tester, data: emptyReport);
      expect(find.text('No member data was recorded for this month.'),
          findsOneWidget);
      expect(find.text('0 members'), findsWidgets);
    });
  });

  group('Overdue and credit lists', () {
    testWidgets('overdue list shows full names with amounts',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('AMOUNT OVERDUE'), findsOneWidget);
          expect(find.text('Bashir Ahmed'), findsOneWidget);
          expect(find.text('৳300'), findsNWidgets(2)); // tile + list
        });

    testWidgets('credit list shows full names with signed amounts',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('Amina Khatun'), findsOneWidget);
          expect(find.text('EXTRA CREDIT'), findsNWidgets(2)); // tile + list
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
          ReportMember(
            fullName: 'Even Steven',
            meals: 20,
            paid: 1000,
            cost: 1000,
            balance: 0,
          ),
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
        members: [
          ReportMember(
            fullName: 'Late Payer',
            meals: 20,
            paid: 0,
            cost: 1000,
            balance: -1000,
          ),
        ],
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
  });
}