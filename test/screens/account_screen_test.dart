import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/account_screen.dart';

import '../helpers/test_app.dart';

// The screen uses hard-coded sample data, so the numbers below are computed
// from it: 7 members, utility 2730 -> 390/head, deposits 11,100, rent 18,400.
const _minus = '\u2212';

void main() {
  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(buildTestApp(const AccountScreen()));
    await tester.pumpAndSettle();
  }

  Future<void> openTab(WidgetTester tester, String tab) async {
    await tester.tap(find.text(tab));
    await tester.pumpAndSettle();
  }

  group('AccountScreen header', () {
    testWidgets('shows title, month and the four tabs', (tester) async {
      await pumpScreen(tester);
      expect(find.text('Account'), findsOneWidget);
      expect(find.text('Aug 2026'), findsOneWidget);
      for (final t in ['Statement', 'Deposits', 'Rent', 'Utility']) {
        expect(find.text(t), findsOneWidget);
      }
    });

    testWidgets('previous arrow goes back a month and updates the overview',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('August 2026'), findsOneWidget);
          await tester.tap(find.byIcon(Icons.chevron_left_rounded));
          await tester.pumpAndSettle();
          expect(find.text('Jul 2026'), findsOneWidget);
          expect(find.text('July 2026'), findsOneWidget);
        });

    testWidgets('next arrow does nothing on the latest month', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.byIcon(Icons.chevron_right_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Aug 2026'), findsOneWidget);
    });

    testWidgets('previous arrow stops at January 2026', (tester) async {
      await pumpScreen(tester);
      for (var i = 0; i < 10; i++) {
        await tester.tap(find.byIcon(Icons.chevron_left_rounded));
        await tester.pumpAndSettle();
      }
      expect(find.text('Jan 2026'), findsOneWidget);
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
              MaterialPageRoute(builder: (_) => const AccountScreen()),
            ),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(AccountScreen), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(AccountScreen), findsNothing);
    });
  });

  group('Statement tab', () {
    testWidgets('shows overview numbers', (tester) async {
      await pumpScreen(tester);
      expect(find.text('MESS OVERVIEW'), findsOneWidget);
      expect(find.text('171.5'), findsOneWidget); // total meals
      expect(find.text('৳53.47'), findsOneWidget); // meal rate
      expect(find.text('৳10,740'), findsOneWidget); // bazar
      expect(find.text('৳11,100'), findsOneWidget); // total deposited
      expect(find.text('+৳1,930'), findsOneWidget); // meal fund balance
    });

    testWidgets('shows settled / credit / overdue tags', (tester) async {
      await pumpScreen(tester);
      expect(find.text('0 Settled'), findsOneWidget);
      expect(find.text('0 In Credit'), findsOneWidget);
      expect(find.text('7 Overdue'), findsOneWidget);
    });

    testWidgets('member ledger lists all members with the admin badge',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('7 members'), findsOneWidget);
          expect(find.text('Akif'), findsOneWidget);
          expect(find.text('Maruf'), findsOneWidget);
          expect(find.text('ADMIN'), findsOneWidget);
          expect(find.text('৳5,181 due · ৳2,000 paid'), findsOneWidget);
          expect(find.text('$_minus৳3,181'), findsOneWidget);
        });

    testWidgets('tapping a row opens details and tapping again closes them',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('Total due'), findsNothing);
          await tester.tap(find.text('Akif'));
          await tester.pumpAndSettle();
          expect(find.text('Total due'), findsOneWidget);
          expect(find.text('Seat rent (paid)'), findsOneWidget);
          expect(find.text('Meal cost · 33.5 meals'), findsOneWidget);

          await tester.tap(find.text('Akif'));
          await tester.pumpAndSettle();
          expect(find.text('Total due'), findsNothing);
        });

    testWidgets('opening another row closes the first one', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Akif'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Solikath'));
      await tester.pumpAndSettle();
      expect(find.text('Total due'), findsOneWidget);
      expect(find.text('Seat rent (unpaid)'), findsOneWidget);
    });
  });

  group('Deposits tab', () {
    testWidgets('shows add button, history and meal balances', (tester) async {
      await pumpScreen(tester);
      await openTab(tester, 'Deposits');
      expect(find.text('Add Meal Deposit'), findsOneWidget);
      expect(find.text('DEPOSIT HISTORY — AUGUST 2026'), findsOneWidget);
      expect(find.text('MEAL BALANCES'), findsOneWidget);
      expect(find.text('Partial'), findsOneWidget);
      expect(find.text('Monthly'), findsOneWidget);
      expect(find.text('+৳2,000'), findsOneWidget);
    });

    testWidgets('saving an empty sheet shows both errors', (tester) async {
      await pumpScreen(tester);
      await openTab(tester, 'Deposits');
      await tester.tap(find.text('Add Meal Deposit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Deposit'));
      await tester.pumpAndSettle();
      expect(find.text('Select a member'), findsOneWidget);
      expect(find.text('Enter an amount'), findsOneWidget);
    });

    testWidgets('adding a deposit updates history and the member balance',
            (tester) async {
          await pumpScreen(tester);
          await openTab(tester, 'Deposits');
          await tester.tap(find.text('Add Meal Deposit'));
          await tester.pumpAndSettle();

          await tester.tap(find.text('Select member...'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Rakib Hasan').last);
          await tester.pumpAndSettle();

          await tester.enterText(find.byType(TextField).at(0), '500');
          await tester.enterText(find.byType(TextField).at(1), 'Extra');
          await tester.tap(find.text('Save Deposit'));
          await tester.pumpAndSettle();

          expect(find.text('Save Deposit'), findsNothing); // sheet closed
          expect(find.text('+৳500'), findsOneWidget);
          expect(find.text('Extra'), findsOneWidget);
          // Rakib paid 1,500 + 500 = 2,000, so two members now show "Paid ৳2,000".
          expect(find.text('Paid ৳2,000'), findsNWidgets(2));
        });
  });

  group('Rent tab', () {
    testWidgets('shows totals and progress text', (tester) async {
      await pumpScreen(tester);
      await openTab(tester, 'Rent');
      expect(find.text('TOTAL RENT'), findsOneWidget);
      expect(find.text('৳18,400'), findsOneWidget);
      expect(find.text('৳5,500'), findsOneWidget); // collected
      expect(find.text('2/7 members paid · ৳12,900 pending'), findsOneWidget);
      expect(find.text('Paid'), findsNWidgets(2));
      expect(find.text('Unpaid'), findsNWidgets(5));
    });

    testWidgets('tapping Unpaid marks the member paid', (tester) async {
      await pumpScreen(tester);
      await openTab(tester, 'Rent');
      await tester.tap(find.text('Unpaid').first);
      await tester.pumpAndSettle();
      expect(find.text('3/7 members paid · ৳10,400 pending'), findsOneWidget);
    });

    testWidgets('tapping Paid marks the member unpaid', (tester) async {
      await pumpScreen(tester);
      await openTab(tester, 'Rent');
      await tester.tap(find.text('Paid').first); // Akif
      await tester.pumpAndSettle();
      expect(find.text('1/7 members paid · ৳15,900 pending'), findsOneWidget);
    });

    testWidgets('editing a rent updates the amount and the total',
            (tester) async {
          await pumpScreen(tester);
          await openTab(tester, 'Rent');
          await tester.tap(find.byIcon(Icons.edit_outlined).first);
          await tester.pumpAndSettle();
          expect(find.text('Rent — Akif'), findsOneWidget);

          await tester.enterText(find.byType(TextField), '3500');
          await tester.tap(find.text('Save'));
          await tester.pumpAndSettle();

          expect(find.text('৳3,500'), findsOneWidget);
          expect(find.text('৳18,900'), findsOneWidget);
        });

    testWidgets('edit dialog rejects a zero amount', (tester) async {
      await pumpScreen(tester);
      await openTab(tester, 'Rent');
      await tester.tap(find.byIcon(Icons.edit_outlined).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '0');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter an amount'), findsOneWidget);
      expect(find.text('Rent — Akif'), findsOneWidget); // still open
    });

    testWidgets('cancel closes the edit dialog without changes',
            (tester) async {
          await pumpScreen(tester);
          await openTab(tester, 'Rent');
          await tester.tap(find.byIcon(Icons.edit_outlined).first);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();
          expect(find.text('Rent — Akif'), findsNothing);
          expect(find.text('৳18,400'), findsOneWidget);
        });
  });

  group('Utility tab', () {
    testWidgets('shows published banner, categories and totals',
            (tester) async {
          await pumpScreen(tester);
          await openTab(tester, 'Utility');
          expect(find.text('✓ Published to members'), findsOneWidget);
          expect(find.text('৳390/head · 4 categories'), findsOneWidget);
          for (final c in ['Current Bill', 'WiFi Bill', 'Cleaner', 'Gas Bill']) {
            expect(find.text(c), findsOneWidget);
          }
          expect(find.text('৳2,730'), findsOneWidget);
          expect(find.text('÷ 7 members'), findsOneWidget);
          expect(find.text('1/7 paid · ৳390 collected'), findsOneWidget);
        });

    testWidgets('unpublish and publish toggle the banner', (tester) async {
      await pumpScreen(tester);
      await openTab(tester, 'Utility');
      await tester.tap(find.text('Unpublish'));
      await tester.pumpAndSettle();
      expect(find.text('Not published'), findsOneWidget);
      expect(find.text('Publish'), findsOneWidget);

      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();
      expect(find.text('✓ Published to members'), findsOneWidget);
    });

    testWidgets('adding a category recalculates the per-head share',
            (tester) async {
          await pumpScreen(tester);
          await openTab(tester, 'Utility');
          await tester.tap(find.text('Add Category'));
          await tester.pumpAndSettle();

          await tester.enterText(find.byType(TextField).at(0), 'Water');
          await tester.enterText(find.byType(TextField).at(1), '350');
          await tester.tap(find.text('Add'));
          await tester.pumpAndSettle();

          expect(find.text('Water'), findsOneWidget);
          expect(find.text('৳3,080'), findsOneWidget);
          expect(find.text('৳440/head · 5 categories'), findsOneWidget);
        });

    testWidgets('add dialog validates name then amount', (tester) async {
      await pumpScreen(tester);
      await openTab(tester, 'Utility');
      await tester.tap(find.text('Add Category'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a name'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), 'Water');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Enter an amount'), findsOneWidget);
    });

    testWidgets('editing a category renames it', (tester) async {
      await pumpScreen(tester);
      await openTab(tester, 'Utility');
      await tester.tap(find.byIcon(Icons.edit_outlined).first);
      await tester.pumpAndSettle();
      expect(find.text('Edit Category'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), 'Electricity');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Electricity'), findsOneWidget);
      expect(find.text('Current Bill'), findsNothing);
    });

    testWidgets('removing a category recalculates the per-head share',
            (tester) async {
          await pumpScreen(tester);
          await openTab(tester, 'Utility');
          await tester.tap(find.byIcon(Icons.close_rounded).first);
          await tester.pumpAndSettle();
          expect(find.text('Remove Current Bill?'), findsOneWidget);

          await tester.tap(find.text('Remove'));
          await tester.pumpAndSettle();

          expect(find.text('Current Bill'), findsNothing);
          expect(find.text('৳1,530'), findsOneWidget);
          expect(find.text('৳219/head · 3 categories'), findsOneWidget);
        });

    testWidgets('cancelling removal keeps the category', (tester) async {
      await pumpScreen(tester);
      await openTab(tester, 'Utility');
      await tester.tap(find.byIcon(Icons.close_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Current Bill'), findsOneWidget);
    });

    testWidgets('member utility status can be toggled', (tester) async {
      await pumpScreen(tester);
      await openTab(tester, 'Utility');
      await tester.tap(find.text('Unpaid').first);
      await tester.pumpAndSettle();
      expect(find.text('2/7 paid · ৳780 collected'), findsOneWidget);
    });
  });
}