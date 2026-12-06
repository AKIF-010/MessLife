import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/bazar_screen.dart';

import '../helpers/test_app.dart';

// NOTE: BazarScreen.initState calls AuthService.instance.currentUser. If your
// AuthService touches FirebaseAuth.instance, make buildTestApp (or a test
// setup) fake it, otherwise these tests fail before the first frame.
//
// Sample-data facts used below (all dates are Aug 2026):
//   7 entries, total ৳8,020; per-member last date / total:
//   Akif 06 Aug ৳1,550 · Rakib 15 Aug ৳2,340 · Solikath — · Sourov 03 Aug
//   ৳870 · Saiful 09 Aug ৳960 · Mushfiq 12 Aug ৳2,250 · Maruf 18 Aug ৳920

const _routine = <String, List<String>>{
  'Saturday': ['Rakib', 'Sourov'],
  'Sunday': ['Akif'],
  'Monday': ['Saiful', 'Mushfiq'],
  'Tuesday': ['Maruf'],
  'Wednesday': ['Solikath', 'Sourov'],
  'Thursday': ['Rakib'],
  'Friday': ['Akif'],
};
const _weekdays = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday',
  'Friday', 'Saturday', 'Sunday',
];

void main() {
  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(buildTestApp(const BazarScreen()));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text,
      {bool first = false}) async {
    final f = first ? find.text(text).first : find.text(text);
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  ElevatedButton buttonWithLabel(WidgetTester tester, String label) =>
      tester.widget(find.ancestor(
        of: find.text(label),
        matching: find.bySubtype<ElevatedButton>(),
      ));

  group('Header', () {
    testWidgets('shows title, manager badge and both tabs', (tester) async {
      await pumpScreen(tester);
      expect(find.text('AL-AMIN MESS'), findsOneWidget);
      expect(find.text('বাজার / Shopping'), findsOneWidget);
      expect(find.text('Manager'), findsOneWidget);
      expect(find.text('🛒 Bazar'), findsOneWidget);
      expect(find.text('📋 Routine'), findsOneWidget);
    });

    testWidgets('back arrow closes the screen', (tester) async {
      tester.view.physicalSize = const Size(1080, 4800);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(buildTestApp(Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const BazarScreen()),
            ),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(BazarScreen), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(BazarScreen), findsNothing);
    });
  });

  group('Shopping list', () {
    testWidgets('shows the five items with a 5 left badge', (tester) async {
      await pumpScreen(tester);
      expect(find.text("TODAY'S"), findsOneWidget);
      expect(find.text('🛒 Bazar List'), findsOneWidget);
      expect(find.text('5 left'), findsOneWidget);
      for (final n in [
        'চাল (Rice)',
        'ডাল (Lentils)',
        'সয়াবিন তেল',
        'পেঁয়াজ (Onion)',
        'মুরগি (Chicken)',
      ]) {
        expect(find.text(n), findsOneWidget);
      }
      expect(find.text('added by Rakib'), findsNWidgets(2));
      expect(find.text('added by Sumon'), findsNWidgets(2));
      expect(find.text('added by Akif'), findsOneWidget);
    });

    testWidgets("shows today's bazar duty row", (tester) async {
      await pumpScreen(tester);
      expect(find.text('Bazar duty today'), findsOneWidget);
      final today = _weekdays[DateTime.now().weekday - 1];
      for (final name in _routine[today]!) {
        expect(find.text(name), findsWidgets);
      }
    });

    testWidgets('tapping an item marks it bought and tapping again undoes it',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('BOUGHT · clears tomorrow'), findsNothing);

          await tapText(tester, 'চাল (Rice)');
          expect(find.text('4 left'), findsOneWidget);
          expect(find.text('BOUGHT · clears tomorrow'), findsOneWidget);

          await tapText(tester, 'চাল (Rice)');
          expect(find.text('5 left'), findsOneWidget);
          expect(find.text('BOUGHT · clears tomorrow'), findsNothing);
        });

    testWidgets('plus opens the add item sheet and adds a new item at the top',
            (tester) async {
          await pumpScreen(tester);
          await tester.tap(find.byIcon(Icons.add_rounded).first);
          await tester.pumpAndSettle();
          expect(find.text('তালিকায় পণ্য যোগ করো'), findsOneWidget);

          await tester.enterText(find.byType(TextField), 'Salt');
          await tapText(tester, 'যোগ করো');

          expect(find.text('তালিকায় পণ্য যোগ করো'), findsNothing);
          expect(find.text('Salt'), findsOneWidget);
          expect(find.text('6 left'), findsOneWidget);
        });

    testWidgets('submitting an empty item adds nothing', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pumpAndSettle();
      await tapText(tester, 'যোগ করো');
      expect(find.text('5 left'), findsOneWidget);
    });

    testWidgets('close button dismisses the add item sheet', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('তালিকায় পণ্য যোগ করো'), findsNothing);
      expect(find.text('5 left'), findsOneWidget);
    });
  });

  group('Member summary', () {
    testWidgets('shows table headers and every member', (tester) async {
      await pumpScreen(tester);
      expect(find.text('সদস্য বাজার সারসংক্ষেপ'), findsOneWidget);
      for (final h in ['নাম', 'শেষ বাজার', 'দিন', 'মোট টাকা']) {
        expect(find.text(h), findsOneWidget);
      }
    });

    testWidgets('shows last bazar date per member', (tester) async {
      await pumpScreen(tester);
      for (final d in [
        '06 Aug', '15 Aug', '03 Aug', '09 Aug', '12 Aug', '18 Aug',
      ]) {
        expect(find.text(d), findsOneWidget);
      }
    });

    testWidgets('shows totals for members with entries and a dash for none',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('৳2,340'), findsOneWidget); // Rakib
          expect(find.text('৳2,250'), findsOneWidget); // Mushfiq
          // Solikath has no bazar: dash for last date and for total.
          expect(find.text('—'), findsNWidgets(2));
        });

    testWidgets('footer shows entry count and month total', (tester) async {
      await pumpScreen(tester);
      expect(find.text('৳8,020'), findsNWidgets(2)); // footer + bottom card
    });

    testWidgets('month pager shows the month and its arrows do nothing',
            (tester) async {
          await pumpScreen(tester);
          final now = DateTime.now();
          final label =
          (now.year == 2026 && now.month == 8) ? 'এই মাস' : 'আগস্ট ২০২৬';
          expect(find.text(label), findsOneWidget);

          await tester.tap(find.byIcon(Icons.chevron_left_rounded));
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(Icons.chevron_right_rounded));
          await tester.pumpAndSettle();
          expect(find.text(label), findsOneWidget); // only one month of data
        });
  });

  group('Bazar log', () {
    testWidgets('shows header, count and total', (tester) async {
      await pumpScreen(tester);
      expect(find.text('BAZAR LOG — আগস্ট ২০২৬'), findsOneWidget);
      expect(find.text('৭ এন্ট্রি'), findsOneWidget);
      expect(find.text('বাজার লগ'), findsOneWidget);
      expect(find.text('মোট ৳8,020'), findsOneWidget);
    });

    testWidgets('shows item counts and entry totals', (tester) async {
      await pumpScreen(tester);
      expect(find.text('৪টি পণ্য'), findsNWidgets(3));
      expect(find.text('৫টি পণ্য'), findsNWidgets(3));
      expect(find.text('৬টি পণ্য'), findsOneWidget);
      expect(find.text('Sourov, Mushfiq'), findsOneWidget);
      expect(find.text('৳1,380'), findsOneWidget); // Mushfiq Aug 12
      expect(find.text('৳1,100'), findsOneWidget); // Rakib Aug 15
    });

    testWidgets('tapping a row expands and collapses its items',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('2 dozen'), findsNothing);

          await tapText(tester, 'Sourov, Mushfiq'); // Aug 3 entry
          expect(find.text('2 dozen'), findsOneWidget);
          expect(find.text('Potato'), findsOneWidget);
          expect(find.text('৳280'), findsOneWidget);

          await tapText(tester, 'Sourov, Mushfiq');
          expect(find.text('2 dozen'), findsNothing);
        });

    testWidgets('several rows can be open at the same time', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, 'Sourov, Mushfiq'); // Aug 3
      await tapText(tester, '৫টি পণ্য', first: true); // Aug 15
      expect(find.text('2 dozen'), findsOneWidget);
      expect(find.text('Tomato'), findsOneWidget);
    });

    testWidgets('bottom stats show day count and total cost', (tester) async {
      await pumpScreen(tester);
      expect(find.text('মোট দিন'), findsOneWidget);
      expect(find.text('মোট বাজার খরচ'), findsOneWidget);
      expect(find.text('7'), findsNWidgets(2)); // footer + stats card
    });
  });

  group('Add bazar entry sheet', () {
    Future<void> openSheet(WidgetTester tester) async {
      await tapText(tester, 'বাজার এন্ট্রি যোগ করো');
    }

    testWidgets('opens with today badge and save disabled', (tester) async {
      await pumpScreen(tester);
      await openSheet(tester);
      expect(find.text('বাজার এন্ট্রি'), findsOneWidget);
      expect(find.text('আজকের'), findsOneWidget);
      expect(find.text('সদস্য বেছে নাও...'), findsOneWidget);
      expect(buttonWithLabel(tester, 'এন্ট্রি সেভ করো').onPressed, isNull);
    });

    testWidgets('member dropdown lists all seven members', (tester) async {
      await pumpScreen(tester);
      await openSheet(tester);
      await tapText(tester, 'সদস্য বেছে নাও...');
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
    });

    testWidgets('picking several members shows their first names',
            (tester) async {
          await pumpScreen(tester);
          await openSheet(tester);
          await tapText(tester, 'সদস্য বেছে নাও...');
          await tapText(tester, 'Rakib Hasan');
          await tapText(tester, 'Akif Hossain');
          expect(find.byIcon(Icons.check_circle_rounded), findsNWidgets(2));
          // List order is fixed, so the label reads "Akif, Rakib".
          expect(find.text('Akif, Rakib'), findsOneWidget);
        });

    testWidgets('picking a member alone keeps save disabled', (tester) async {
      await pumpScreen(tester);
      await openSheet(tester);
      await tapText(tester, 'সদস্য বেছে নাও...');
      await tapText(tester, 'Rakib Hasan');
      expect(buttonWithLabel(tester, 'এন্ট্রি সেভ করো').onPressed, isNull);
    });

    testWidgets('an item alone keeps save disabled', (tester) async {
      await pumpScreen(tester);
      await openSheet(tester);
      await tester.enterText(find.byType(TextField).at(0), 'Rice');
      await tester.enterText(find.byType(TextField).at(2), '500');
      await tester.pump();
      expect(buttonWithLabel(tester, 'এন্ট্রি সেভ করো').onPressed, isNull);
    });

    testWidgets('typing prices shows the running total', (tester) async {
      await pumpScreen(tester);
      await openSheet(tester);
      await tester.enterText(find.byType(TextField).at(2), '500');
      await tester.pump();
      expect(find.text('৳500'), findsOneWidget);
    });

    testWidgets('add and remove item rows', (tester) async {
      await pumpScreen(tester);
      await openSheet(tester);
      expect(find.byType(TextField), findsNWidgets(3));

      await tapText(tester, 'আরো পণ্য যোগ করো');
      expect(find.byType(TextField), findsNWidgets(6));

      await tester.ensureVisible(find.byType(IconButton).first);
      await tester.tap(find.byType(IconButton).first);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNWidgets(3));
    });

    testWidgets('saving a valid entry closes the sheet and shows a snackbar',
            (tester) async {
          await pumpScreen(tester);
          await openSheet(tester);

          await tapText(tester, 'সদস্য বেছে নাও...');
          await tapText(tester, 'Rakib Hasan');
          await tester.tap(find.byIcon(Icons.keyboard_arrow_up_rounded)); // close
          await tester.pumpAndSettle();

          await tester.enterText(find.byType(TextField).at(0), 'Rice');
          await tester.enterText(find.byType(TextField).at(1), '5 kg');
          await tester.enterText(find.byType(TextField).at(2), '500');
          await tester.pump();
          expect(buttonWithLabel(tester, 'এন্ট্রি সেভ করো').onPressed, isNotNull);

          await tapText(tester, 'এন্ট্রি সেভ করো');
          expect(find.text('বাজার এন্ট্রি'), findsNothing); // sheet closed
          expect(find.text('বাজার এন্ট্রি সেভ হয়েছে'), findsOneWidget);
          expect(find.text('১টি পণ্য'), findsOneWidget);
        });

    testWidgets('close button dismisses the sheet without saving',
            (tester) async {
          await pumpScreen(tester);
          await openSheet(tester);
          await tester.tap(find.byIcon(Icons.close_rounded));
          await tester.pumpAndSettle();
          expect(find.text('বাজার এন্ট্রি'), findsNothing);
          expect(find.text('৭ এন্ট্রি'), findsOneWidget);
        });
  });

  group('Routine tab', () {
    testWidgets('shows the weekly routine for all seven days', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, '📋 Routine');
      expect(find.text('সাপ্তাহিক বাজার রুটিন'), findsOneWidget);
      for (final d in _routine.keys) {
        expect(find.text(d), findsOneWidget);
      }
    });

    testWidgets('shows the member chips for each day', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, '📋 Routine');
      expect(find.text('Rakib'), findsNWidgets(2)); // Sat, Thu
      expect(find.text('Sourov'), findsNWidgets(2)); // Sat, Wed
      expect(find.text('Akif'), findsNWidgets(2)); // Sun, Fri
      expect(find.text('Saiful'), findsOneWidget);
      expect(find.text('Mushfiq'), findsOneWidget);
      expect(find.text('Maruf'), findsOneWidget);
      expect(find.text('Solikath'), findsOneWidget);
    });

    testWidgets('switching back to Bazar shows the list again',
            (tester) async {
          await pumpScreen(tester);
          await tapText(tester, '📋 Routine');
          expect(find.text('🛒 Bazar List'), findsNothing);
          await tapText(tester, '🛒 Bazar');
          expect(find.text('🛒 Bazar List'), findsOneWidget);
        });
  });
}