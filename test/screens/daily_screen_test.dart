import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/daily_screen.dart';

import '../helpers/test_app.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(buildTestApp(const DailyScreen()));
    await tester.pumpAndSettle();
  }

  // The pill switches are private, so find them by type name.
  // Order on screen: 0 = pause all, 1 = breakfast, 2 = lunch, 3 = dinner.
  Finder pill(int i) => find
      .byWidgetPredicate((w) => w.runtimeType.toString() == '_PillSwitch')
      .at(i);

  Future<void> tapPill(WidgetTester tester, int i) async {
    await tester.tap(pill(i));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  /// Meal tab titles (below the plan card) come after the meal rows.
  Future<void> openTab(WidgetTester tester, String name) async {
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
  }

  group('Layout', () {
    testWidgets('shows header and plan card', (tester) async {
      await pumpScreen(tester);
      expect(find.text('DAILY'), findsOneWidget);
      expect(find.text("Today's Overview"), findsOneWidget);
      expect(find.text('DAILY CONTROLS'), findsOneWidget);
      expect(find.text("Today's Meal Plan"), findsOneWidget);
      expect(find.text('3 active'), findsOneWidget);
      expect(find.text('Pause all meals'), findsOneWidget);
      expect(find.text('Your normal meal plan is active'), findsOneWidget);
    });

    testWidgets('shows three meal rows with times and ALWAYS tags',
            (tester) async {
          await pumpScreen(tester);
          // Name appears in the row and in the menu tab.
          expect(find.text('Breakfast'), findsNWidgets(2));
          expect(find.text('Lunch'), findsNWidgets(2));
          expect(find.text('Dinner'), findsNWidgets(2));
          expect(find.text('ALWAYS'), findsNWidgets(3));
          expect(find.text('TODAY'), findsNothing);
          expect(find.text('12:30 – 2:30 PM'), findsOneWidget);
          expect(find.text('8:00 – 10:00 PM'), findsOneWidget);
        });

    testWidgets('back arrow closes the screen', (tester) async {
      tester.view.physicalSize = const Size(1080, 3600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(buildTestApp(Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const DailyScreen()),
            ),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(DailyScreen), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(DailyScreen), findsNothing);
    });
  });

  group('Meal switches', () {
    testWidgets('toggling asks for scope and changes nothing yet',
            (tester) async {
          await pumpScreen(tester);
          await tapPill(tester, 1);
          expect(find.text('Today only'), findsOneWidget);
          expect(find.text('Always'), findsOneWidget);
          expect(find.text('Off for today'), findsOneWidget);
          expect(find.text('Off until changed'), findsOneWidget);
          expect(find.text('3 active'), findsOneWidget);
        });

    testWidgets('tapping the switch again cancels the picker', (tester) async {
      await pumpScreen(tester);
      await tapPill(tester, 1);
      await tapPill(tester, 1);
      expect(find.text('Today only'), findsNothing);
      expect(find.text('3 active'), findsOneWidget);
    });

    testWidgets('Today only skips the meal for today and tags it TODAY',
            (tester) async {
          await pumpScreen(tester);
          await tapPill(tester, 1);
          await tapText(tester, 'Today only');
          expect(find.text('Today only'), findsNothing); // picker closed
          expect(find.text('TODAY'), findsOneWidget);
          expect(find.text('ALWAYS'), findsNWidgets(2));
          expect(find.text('2 active'), findsOneWidget);
          expect(find.text('Skipping'), findsOneWidget); // breakfast tab
        });

    testWidgets('Always turns the meal off permanently', (tester) async {
      await pumpScreen(tester);
      await tapPill(tester, 1);
      await tapText(tester, 'Always');
      expect(find.text('ALWAYS'), findsNWidgets(3));
      expect(find.text('TODAY'), findsNothing);
      expect(find.text('2 active'), findsOneWidget);
    });

    testWidgets('picker offers On options when the meal is currently off',
            (tester) async {
          await pumpScreen(tester);
          await tapPill(tester, 1);
          await tapText(tester, 'Always'); // breakfast off permanently
          await tapPill(tester, 1);
          expect(find.text('On for today'), findsOneWidget);
          expect(find.text('On until changed'), findsOneWidget);

          await tapText(tester, 'Today only'); // on for today only
          expect(find.text('TODAY'), findsOneWidget);
          expect(find.text('3 active'), findsOneWidget);
        });

    testWidgets('undoing a one-day override returns the tag to ALWAYS',
            (tester) async {
          await pumpScreen(tester);
          await tapPill(tester, 1);
          await tapText(tester, 'Always'); // off permanently
          await tapPill(tester, 1);
          await tapText(tester, 'Today only'); // on today -> TODAY
          await tapPill(tester, 1);
          await tapText(tester, 'Today only'); // off today == plan -> no override
          expect(find.text('TODAY'), findsNothing);
          expect(find.text('ALWAYS'), findsNWidgets(3));
          expect(find.text('2 active'), findsOneWidget);
        });
  });

  group('Pause all', () {
    testWidgets('pausing zeroes the active count and skips every meal',
            (tester) async {
          await pumpScreen(tester);
          await tapPill(tester, 0);
          expect(find.text('Meals are paused until resumed'), findsOneWidget);
          expect(find.text('0 active'), findsOneWidget);
          expect(find.text('Skipping'), findsOneWidget);
        });

    testWidgets('meal switches do nothing while paused', (tester) async {
      await pumpScreen(tester);
      await tapPill(tester, 0);
      await tapPill(tester, 1);
      expect(find.text('Today only'), findsNothing);
      expect(find.text('0 active'), findsOneWidget);
    });

    testWidgets('resuming restores the earlier meal states', (tester) async {
      await pumpScreen(tester);
      await tapPill(tester, 1);
      await tapText(tester, 'Always'); // breakfast off -> 2 active
      await tapPill(tester, 0); // pause
      expect(find.text('0 active'), findsOneWidget);
      await tapPill(tester, 0); // resume
      expect(find.text('2 active'), findsOneWidget);
      expect(find.text('Your normal meal plan is active'), findsOneWidget);
    });

    testWidgets('pausing closes an open scope picker', (tester) async {
      await pumpScreen(tester);
      await tapPill(tester, 1);
      expect(find.text('Today only'), findsOneWidget);
      await tapPill(tester, 0);
      expect(find.text('Today only'), findsNothing);
    });
  });

  group('Guest meals', () {
    testWidgets('is open by default with three zero counters', (tester) async {
      await pumpScreen(tester);
      expect(find.text('Guest meals'), findsOneWidget);
      expect(find.text('BRE'), findsOneWidget);
      expect(find.text('LUN'), findsOneWidget);
      expect(find.text('DIN'), findsOneWidget);
      expect(find.text('0'), findsNWidgets(3));
    });

    testWidgets('header toggles the section', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, 'Guest meals');
      expect(find.text('BRE'), findsNothing);
      await tapText(tester, 'Guest meals');
      expect(find.text('BRE'), findsOneWidget);
    });

    testWidgets('plus adds guests and updates the menu total',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('8'), findsOneWidget); // 8 members, no guests
          await tester.tap(find.byIcon(Icons.add).first); // breakfast
          await tester.pumpAndSettle();
          expect(find.text('+ 1 guest'), findsOneWidget);
          expect(find.text('9'), findsOneWidget);

          await tester.tap(find.byIcon(Icons.add).first);
          await tester.pumpAndSettle();
          expect(find.text('+ 2 guests'), findsOneWidget);
          expect(find.text('10'), findsOneWidget);
        });

    testWidgets('minus never goes below zero', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.byIcon(Icons.remove).first);
      await tester.pumpAndSettle();
      expect(find.text('0'), findsNWidgets(3));
      expect(find.textContaining('guest'), findsNothing);
    });

    testWidgets('minus reduces the guest count', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.byIcon(Icons.add).first);
      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.remove).first);
      await tester.pumpAndSettle();
      expect(find.text('+ 1 guest'), findsOneWidget);
    });

    testWidgets('guests are capped at 20', (tester) async {
      await pumpScreen(tester);
      for (var i = 0; i < 22; i++) {
        await tester.tap(find.byIcon(Icons.add).first);
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text('+ 20 guests'), findsOneWidget);
      expect(find.text('28'), findsOneWidget); // 8 members + 20 guests
    });

    testWidgets('guests only affect their own meal tab', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.byIcon(Icons.add).at(1)); // lunch guest
      await tester.pumpAndSettle();
      expect(find.text('8'), findsOneWidget); // breakfast tab unchanged
      expect(find.textContaining('guest'), findsNothing);

      await openTab(tester, 'Lunch');
      expect(find.text('11'), findsOneWidget); // 10 members + 1 guest
      expect(find.text('+ 1 guest'), findsOneWidget);
    });
  });

  group("Today's menu", () {
    testWidgets('starts on breakfast', (tester) async {
      await pumpScreen(tester);
      expect(find.text("TODAY'S MENU"), findsOneWidget);
      expect(find.text('8 members eating'), findsOneWidget);
      expect(find.text('7:00 – 9:00 AM'), findsNWidgets(2)); // row + menu
      expect(find.text("I'm eating"), findsOneWidget);
      expect(find.text('ITEMS TO COOK — 4'), findsOneWidget);
      for (final i in ['পরোটা', 'ডিম ভাজি', 'চা', 'আলু ভাজি']) {
        expect(find.text(i), findsOneWidget);
      }
    });

    testWidgets('Lunch tab shows lunch details', (tester) async {
      await pumpScreen(tester);
      await openTab(tester, 'Lunch');
      expect(find.text('10 members eating'), findsOneWidget);
      expect(find.text('12:30 – 2:30 PM'), findsNWidgets(2));
      expect(find.text('ITEMS TO COOK — 4'), findsOneWidget);
      expect(find.text('মুরগির ঝোল'), findsOneWidget);
      expect(find.text('পরোটা'), findsNothing);
    });

    testWidgets('Dinner tab shows dinner details', (tester) async {
      await pumpScreen(tester);
      await openTab(tester, 'Dinner');
      expect(find.text('9 members eating'), findsOneWidget);
      expect(find.text('ITEMS TO COOK — 3'), findsOneWidget);
      expect(find.text('মাছ ভাজা'), findsOneWidget);
    });

    testWidgets('status pill follows the meal switch', (tester) async {
      await pumpScreen(tester);
      await tapPill(tester, 2); // lunch off
      await tapText(tester, 'Always');
      expect(find.text("I'm eating"), findsOneWidget); // breakfast tab
      await openTab(tester, 'Lunch');
      expect(find.text('Skipping'), findsOneWidget);
      expect(find.text("I'm eating"), findsNothing);
    });
  });
}