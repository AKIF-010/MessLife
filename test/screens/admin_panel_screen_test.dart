import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/admin_panel_screen.dart';
import 'package:messlife/screens/monthly_report_screen.dart';

import '../helpers/test_app.dart';

// Expected numbers come from the hard-coded sample data (meal rate 56.12):
//   balances: Akif -270, Rakib +539, Solikath -4,958, Sourov -293,
//             Saiful +626, Mushfiq -1,405, Maruf +884  -> 4 overdue, 3 credit
//   rent paid 5/7 (৳13,100 of ৳18,400), utility paid 5/7, deposits ৳27,000
//   dues: 2,500 + 714 + 5,000 = ৳8,214

void main() {
  Future<void> pumpScreen(WidgetTester tester) async {
    // Tall view so the lazy ListView builds every member card.
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(buildTestApp(const AdminPanelScreen()));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text,
      {bool first = false}) async {
    final f = first ? find.text(text).first : find.text(text);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> openDues(WidgetTester tester) => tapText(tester, 'Dues');
  Future<void> openMonthEnd(WidgetTester tester) =>
      tapText(tester, 'Month End');

  group('Header', () {
    testWidgets('shows title, admin badge and three tabs', (tester) async {
      await pumpScreen(tester);
      expect(find.text('Admin Panel'), findsOneWidget);
      expect(find.text('ADMIN ONLY'), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);
      expect(find.text('Balance'), findsOneWidget);
      expect(find.text('Dues'), findsOneWidget);
      expect(find.text('Month End'), findsOneWidget);
    });

    testWidgets('Dues tab shows the active dues count badge', (tester) async {
      await pumpScreen(tester);
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('back arrow closes the screen', (tester) async {
      tester.view.physicalSize = const Size(1080, 6000);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(buildTestApp(Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminPanelScreen()),
            ),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(AdminPanelScreen), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(AdminPanelScreen), findsNothing);
    });
  });

  group('Balance tab', () {
    testWidgets('shows the three stat cards', (tester) async {
      await pumpScreen(tester);
      expect(find.text('RENT'), findsOneWidget);
      expect(find.text('UTILITY'), findsOneWidget);
      expect(find.text('DEPOSITS'), findsOneWidget);
      expect(find.text('৳13.1k'), findsOneWidget);
      expect(find.text('5/7 paid'), findsOneWidget);
      expect(find.text('5/7'), findsOneWidget);
      expect(find.text('৳27.0k'), findsOneWidget);
    });

    testWidgets('utility card shows the default calculation', (tester) async {
      await pumpScreen(tester);
      expect(find.text('Set Utility for All Members'), findsOneWidget);
      expect(find.text('৳390 × 7 members'), findsOneWidget);
      expect(find.text('Total ৳2,730'), findsOneWidget);
    });

    testWidgets('changing the amount updates the total live', (tester) async {
      await pumpScreen(tester);
      await tester.enterText(find.byType(TextField), '400');
      await tester.pump();
      expect(find.text('৳400 × 7 members'), findsOneWidget);
      expect(find.text('Total ৳2,800'), findsOneWidget);
    });

    testWidgets('lists every member with the right balance', (tester) async {
      await pumpScreen(tester);
      for (final n in [
        'Akif Hossain',
        'Rakib Hasan',
        'Solikath Islam',
        'Sourov Ahmed',
        'Saiful Alam',
        'Mushfiq Ullah',
        'Maruf Hossain',
      ]) {
        expect(find.text(n), findsOneWidget);
      }
      expect(find.text('-270৳'), findsOneWidget);
      expect(find.text('+539৳'), findsOneWidget);
      expect(find.text('-4,958৳'), findsOneWidget);
      expect(find.text('-293৳'), findsOneWidget);
      expect(find.text('+626৳'), findsOneWidget);
      expect(find.text('-1,405৳'), findsOneWidget);
      expect(find.text('+884৳'), findsOneWidget);
      expect(find.text('Overdue'), findsNWidgets(4));
      expect(find.text('Credit'), findsNWidgets(3));
    });

    testWidgets('member card shows meal, rent, util and paid chips',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('Meals: ৳1,880'), findsOneWidget); // Akif
          expect(find.text('Paid: ৳4,500'), findsOneWidget);
          expect(find.text('Paid: ৳0'), findsOneWidget); // Solikath
        });

    testWidgets('shows action cells for rent, utility and deposit',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('Rent Paid'), findsNWidgets(5));
          expect(find.text('Rent Unpaid'), findsNWidgets(2));
          expect(find.text('Util Paid'), findsNWidgets(5));
          expect(find.text('Util Unpaid'), findsNWidgets(2));
          expect(find.text('Deposit'), findsNWidgets(7));
        });

    testWidgets('latest deposits list shows all six rows', (tester) async {
      await pumpScreen(tester);
      expect(find.text('সর্বশেষ জমা'), findsOneWidget);
      expect(find.text('মাসিক জমা · Aug 1'), findsOneWidget);
      expect(find.text('Partial · Aug 5'), findsOneWidget);
      expect(find.text('+৳4,500'), findsOneWidget);
      expect(find.text('+৳5,500'), findsOneWidget);
    });

    testWidgets('tapping Rent Unpaid marks the member paid', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, 'Rent Unpaid', first: true); // Solikath
      expect(find.text('Rent Unpaid'), findsOneWidget);
      expect(find.text('Rent Paid'), findsNWidgets(6));
      expect(find.text('6/7 paid'), findsOneWidget);
      expect(find.text('৳15.9k'), findsOneWidget);
    });

    testWidgets('tapping Util Paid marks the member unpaid', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, 'Util Paid', first: true); // Akif
      expect(find.text('Util Unpaid'), findsNWidgets(3));
      expect(find.text('4/7'), findsOneWidget);
    });

    testWidgets('Apply to All asks for confirmation and updates everyone',
            (tester) async {
          await pumpScreen(tester);
          await tester.enterText(find.byType(TextField), '400');
          await tapText(tester, 'Apply to All');
          expect(find.text('Apply to all members?'), findsOneWidget);
          expect(find.textContaining('৳400 × 7 members = ৳2,800'), findsOneWidget);

          await tapText(tester, 'Apply');
          expect(find.text('Util Unpaid'), findsNWidgets(7));
          expect(find.text('0/7'), findsOneWidget);
          expect(find.text('Util: ৳400'), findsNWidgets(7));
          expect(find.text('Utility ৳400 সবার জন্য প্রয়োগ হয়েছে'),
              findsOneWidget);
        });

    testWidgets('cancelling Apply to All changes nothing', (tester) async {
      await pumpScreen(tester);
      await tester.enterText(find.byType(TextField), '400');
      await tapText(tester, 'Apply to All');
      await tapText(tester, 'Cancel');
      expect(find.text('Apply to all members?'), findsNothing);
      expect(find.text('5/7'), findsOneWidget);
      expect(find.text('Util: ৳390'), findsNWidgets(7));
    });

    testWidgets('empty utility amount shows an error snackbar', (tester) async {
      await pumpScreen(tester);
      await tester.enterText(find.byType(TextField), '');
      await tapText(tester, 'Apply to All');
      expect(find.text('সঠিক Utility amount দাও'), findsOneWidget);
      expect(find.text('Apply to all members?'), findsNothing);
    });

    testWidgets('dues alert opens the Dues tab', (tester) async {
      await pumpScreen(tester);
      expect(find.text('৩টি বকেয়া রয়েছে'), findsOneWidget);
      expect(find.text('মোট ৳8,214 — Dues ট্যাবে দেখো'), findsOneWidget);
      await tapText(tester, '৩টি বকেয়া রয়েছে');
      expect(find.text('মোট বকেয়া'), findsOneWidget);
    });
  });

  group('Add deposit sheet', () {
    ElevatedButton saveButton(WidgetTester tester) => tester.widget(
      find.ancestor(
        of: find.text('জমা করো'),
        matching: find.bySubtype<ElevatedButton>(),
      ),
    );

    testWidgets('opens for the chosen member with save disabled',
            (tester) async {
          await pumpScreen(tester);
          await tapText(tester, 'Deposit', first: true);
          expect(find.text('Deposit — Akif'), findsOneWidget);
          expect(saveButton(tester).onPressed, isNull);
        });

    testWidgets('close button dismisses the sheet', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, 'Deposit', first: true);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Deposit — Akif'), findsNothing);
    });

    testWidgets('save becomes enabled once an amount is typed',
            (tester) async {
          await pumpScreen(tester);
          await tapText(tester, 'Deposit', first: true);
          await tester.enterText(find.byType(TextField).last, '1000');
          await tester.pump();
          expect(saveButton(tester).onPressed, isNotNull);
        });

    testWidgets('saving adds the money, a history row and a snackbar',
            (tester) async {
          await pumpScreen(tester);
          await tapText(tester, 'Deposit', first: true); // Akif
          await tester.enterText(find.byType(TextField).last, '1000');
          await tapText(tester, 'bKash');
          await tapText(tester, 'জমা করো');

          expect(find.text('Deposit — Akif'), findsNothing);
          // Akif: paid 5,500 - total 4,770 = +730, so he is now in credit.
          expect(find.text('+730৳'), findsOneWidget);
          expect(find.text('Credit'), findsNWidgets(4));
          expect(find.text('Overdue'), findsNWidgets(3));
          expect(find.text('৳28.0k'), findsOneWidget);
          expect(find.text('+৳1,000'), findsOneWidget);
          expect(find.textContaining('bKash · '), findsNWidgets(2));
          expect(find.text('Akif: ৳1,000 জমা হয়েছে'), findsOneWidget);
        });
  });

  group('Dues tab', () {
    testWidgets('shows summary and the three active dues', (tester) async {
      await pumpScreen(tester);
      await openDues(tester);
      expect(find.text('মোট বকেয়া'), findsOneWidget);
      expect(find.text('৳8,214'), findsOneWidget);
      expect(find.text('৩টি active — ০টি resolved'), findsOneWidget);
      expect(find.text('Active Dues (3)'), findsOneWidget);
      expect(find.text('July seat rent বকেয়া'), findsOneWidget);
      expect(find.text('July utility বকেয়া'), findsOneWidget);
      expect(find.text('August deposit দেননি'), findsOneWidget);
      expect(find.text('Resolve ✓'), findsNWidgets(3));
    });

    testWidgets('resolving a due moves it to Resolved and lowers the total',
            (tester) async {
          await pumpScreen(tester);
          await openDues(tester);
          await tapText(tester, 'Resolve ✓', first: true); // Solikath 2,500
          expect(find.text('Active Dues (2)'), findsOneWidget);
          expect(find.text('Resolved (1)'), findsOneWidget);
          expect(find.text('Resolved ✓'), findsOneWidget);
          expect(find.text('৳5,714'), findsOneWidget);
          expect(find.text('২টি active — ১টি resolved'), findsOneWidget);
        });

    testWidgets('resolving everything shows the empty state', (tester) async {
      await pumpScreen(tester);
      await openDues(tester);
      for (var i = 0; i < 3; i++) {
        await tapText(tester, 'Resolve ✓', first: true);
      }
      expect(find.text('Active Dues (0)'), findsOneWidget);
      expect(find.text('Resolved (3)'), findsOneWidget);
      expect(find.text('কোনো active বকেয়া নেই 🎉'), findsOneWidget);
      expect(find.text('৳0'), findsOneWidget);
    });

    testWidgets('delete asks first and removes the due', (tester) async {
      await pumpScreen(tester);
      await openDues(tester);
      await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('বকেয়া মুছবে?'), findsOneWidget);
      expect(find.text('Solikath — July seat rent বকেয়া (৳2,500)'),
          findsOneWidget);

      await tapText(tester, 'Delete');
      expect(find.text('Active Dues (2)'), findsOneWidget);
      expect(find.text('July seat rent বকেয়া'), findsNothing);
    });

    testWidgets('cancelling delete keeps the due', (tester) async {
      await pumpScreen(tester);
      await openDues(tester);
      await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
      await tester.pumpAndSettle();
      await tapText(tester, 'Cancel');
      expect(find.text('Active Dues (3)'), findsOneWidget);
    });

    testWidgets('add due sheet needs every field before saving',
            (tester) async {
          await pumpScreen(tester);
          await openDues(tester);
          await tapText(tester, 'নতুন বকেয়া যোগ করো');
          expect(find.text('নতুন বকেয়া'), findsOneWidget);

          ElevatedButton button() => tester.widget(
            find.ancestor(
              of: find.text('বকেয়া যোগ করো'),
              matching: find.bySubtype<ElevatedButton>(),
            ),
          );
          expect(button().onPressed, isNull);

          await tester.enterText(find.byType(TextField).at(0), 'Test due');
          await tester.enterText(find.byType(TextField).at(1), '1500');
          await tester.pump();
          expect(button().onPressed, isNull); // still no member
        });

    testWidgets('adding a due puts it at the top and updates the total',
            (tester) async {
          await pumpScreen(tester);
          await openDues(tester);
          await tapText(tester, 'নতুন বকেয়া যোগ করো');

          await tester.tap(find.byType(DropdownButtonFormField<String>));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Rakib Hasan').last);
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField).at(0), 'Test due');
          await tester.enterText(find.byType(TextField).at(1), '1500');
          await tester.pump();
          await tapText(tester, 'বকেয়া যোগ করো');

          expect(find.text('Active Dues (4)'), findsOneWidget);
          expect(find.text('Test due'), findsOneWidget);
          expect(find.text('Rakib'), findsOneWidget);
          expect(find.text('৳1,500'), findsOneWidget);
          expect(find.text('৳9,714'), findsOneWidget);
        });
  });

  group('Month End tab', () {
    testWidgets('shows the warning, checklist and summary', (tester) async {
      await pumpScreen(tester);
      await openMonthEnd(tester);
      expect(find.text('মাস বন্ধ করার আগে নিশ্চিত করো'), findsOneWidget);
      expect(find.text('Bazar entries complete'), findsOneWidget);
      expect(find.text('Utility published'), findsOneWidget);
      expect(find.text('Rent collected (5/7)'), findsOneWidget);
      expect(find.text('Utility paid (5/7)'), findsOneWidget);
      expect(find.text('No pending deposits'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline_rounded), findsNWidgets(2));
      expect(find.byIcon(Icons.cancel_outlined), findsNWidgets(3));
    });

    testWidgets('summary numbers match the sample data', (tester) async {
      await pumpScreen(tester);
      await openMonthEnd(tester);
      expect(find.text('আগস্ট ২০২৬ — সারসংক্ষেপ'), findsOneWidget);
      expect(find.text('৳10,740'), findsOneWidget); // bazar
      expect(find.text('৳56.12'), findsOneWidget); // meal rate
      expect(find.text('৳18,400'), findsOneWidget); // rent total
      expect(find.text('৳2,730'), findsOneWidget); // utility
      expect(find.text('৳27,000'), findsOneWidget); // deposits
      expect(find.text('৳8,214'), findsOneWidget); // dues
    });

    testWidgets('shows pending state and the close button', (tester) async {
      await pumpScreen(tester);
      await openMonthEnd(tester);
      expect(find.text('মাস বন্ধ করো ও Report তৈরি করো'), findsOneWidget);
      expect(find.text('⚠ কিছু check পেন্ডিং আছে — তবুও বন্ধ করা যাবে'),
          findsOneWidget);
    });

    testWidgets('close dialog lists pending checks and can be cancelled',
            (tester) async {
          await pumpScreen(tester);
          await openMonthEnd(tester);
          await tapText(tester, 'মাস বন্ধ করো ও Report তৈরি করো');
          expect(find.text('মাস বন্ধ করবে?'), findsOneWidget);
          expect(find.textContaining('Rent collected (5/7)'), findsNWidgets(2));
          expect(find.textContaining('Pending deposits (4)'), findsOneWidget);

          await tapText(tester, 'Cancel');
          expect(find.text('মাস বন্ধ করবে?'), findsNothing);
          expect(find.text('মাস বন্ধ করো ও Report তৈরি করো'), findsOneWidget);
        });

    testWidgets('closing the month opens the report and locks the data',
            (tester) async {
          await pumpScreen(tester);
          await openMonthEnd(tester);
          await tapText(tester, 'মাস বন্ধ করো ও Report তৈরি করো');
          await tapText(tester, 'মাস বন্ধ করো'); // dialog confirm button
          expect(find.byType(MonthlyReportScreen), findsOneWidget);

          // Back on the admin panel the month is locked.
          tester.state<NavigatorState>(find.byType(Navigator).first).pop();
          await tester.pumpAndSettle();
          expect(find.text('🔒 এই মাস বন্ধ — data locked'), findsOneWidget);
          expect(find.text('Report দেখো'), findsOneWidget);

          // Edits are refused on the Balance tab.
          await tapText(tester, 'Balance');
          await tapText(tester, 'Rent Unpaid', first: true);
          expect(find.text('এই মাস বন্ধ — data locked'), findsOneWidget);
          expect(find.text('Rent Unpaid'), findsNWidgets(2)); // unchanged
        });
  });
}