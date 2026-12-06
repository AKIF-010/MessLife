import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/create_mess_screen.dart';

import '../helpers/test_app.dart';

// Covers the three form steps. Tapping "Create mess" on the last step calls
// AuthService + MessService (Firebase), so that part and the success screen
// need fakes and are not tested here.

void main() {
  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(buildTestApp(const CreateMessScreen()));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> tapIcon(WidgetTester tester, IconData icon,
      {bool last = false}) async {
    final f = last ? find.byIcon(icon).last : find.byIcon(icon).first;
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, int index, String text) async {
    await tester.enterText(find.byType(TextField).at(index), text);
    await tester.pumpAndSettle();
  }

  Future<void> toStep2(WidgetTester tester) async {
    await enter(tester, 0, 'Shapla Mess');
    await tapText(tester, 'Continue');
  }

  Future<void> toStep3(WidgetTester tester) async {
    await toStep2(tester);
    await tapText(tester, 'Continue');
  }

  group('Step 1 — identity', () {
    testWidgets('shows header, fields and mess types', (tester) async {
      await pumpScreen(tester);
      expect(find.text('CREATE A MESS'), findsOneWidget);
      expect(find.text('Tell us about the place'), findsOneWidget);
      expect(find.text('1/3'), findsOneWidget);
      expect(find.text('Mess identity'), findsOneWidget);
      expect(find.text('MESS NAME'), findsOneWidget);
      expect(find.text('AREA'), findsOneWidget);
      expect(find.text('FULL ADDRESS'), findsOneWidget);
      for (final t in ['Boys', 'Girls', 'Family', 'Co-living']) {
        expect(find.text(t), findsOneWidget);
      }
      expect(find.text('Continue'), findsOneWidget);
    });

    testWidgets('empty name shows an error and stays on step 1',
            (tester) async {
          await pumpScreen(tester);
          await tapText(tester, 'Continue');
          expect(find.text('Enter your mess name'), findsOneWidget);
          expect(find.text('1/3'), findsOneWidget);
        });

    testWidgets('name shorter than 3 characters is rejected', (tester) async {
      await pumpScreen(tester);
      await enter(tester, 0, 'ab');
      await tapText(tester, 'Continue');
      expect(find.text('Use at least 3 characters'), findsOneWidget);
    });

    testWidgets('error disappears once the name becomes valid',
            (tester) async {
          await pumpScreen(tester);
          await tapText(tester, 'Continue');
          expect(find.text('Enter your mess name'), findsOneWidget);
          await enter(tester, 0, 'Shapla');
          expect(find.text('Enter your mess name'), findsNothing);
        });

    testWidgets('a valid name moves to step 2', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, 'Girls');
      await toStep2(tester);
      expect(find.text('Set up rooms and costs'), findsOneWidget);
      expect(find.text('2/3'), findsOneWidget);
    });

    testWidgets('header back arrow closes the screen on step 1',
            (tester) async {
          tester.view.physicalSize = const Size(1080, 4000);
          tester.view.devicePixelRatio = 2.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(buildTestApp(Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CreateMessScreen()),
                ),
                child: const Text('open'),
              ),
            ),
          )));
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          expect(find.byType(CreateMessScreen), findsOneWidget);

          await tester.tap(find.byIcon(Icons.arrow_back_rounded));
          await tester.pumpAndSettle();
          expect(find.byType(CreateMessScreen), findsNothing);
        });
  });

  group('Step 2 — rooms and costs', () {
    testWidgets('shows defaults', (tester) async {
      await pumpScreen(tester);
      await toStep2(tester);
      expect(find.text('Capacity'), findsOneWidget);
      expect(find.text('Rooms'), findsOneWidget);
      expect(find.text('Total seats'), findsOneWidget);
      expect(find.text('Monthly costs'), findsOneWidget);
      expect(find.text('SEAT RENT'), findsOneWidget);
      expect(find.text('UTILITY / HEAD'), findsOneWidget);
      expect(find.text('Meal service'), findsOneWidget);
      expect(find.text('3'), findsOneWidget); // rooms
      expect(find.text('8'), findsOneWidget); // seats
      expect(find.text('3000'), findsOneWidget);
      expect(find.text('500'), findsOneWidget);
      expect(tester.widgetList<Switch>(find.byType(Switch)).every((s) => s.value),
          isTrue);
    });

    testWidgets('room plus and minus change the count', (tester) async {
      await pumpScreen(tester);
      await toStep2(tester);
      await tapIcon(tester, Icons.add_rounded); // rooms +
      expect(find.text('4'), findsOneWidget);
      await tapIcon(tester, Icons.remove_rounded); // rooms -
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('rooms cannot go below 1', (tester) async {
      await pumpScreen(tester);
      await toStep2(tester);
      for (var i = 0; i < 4; i++) {
        await tapIcon(tester, Icons.remove_rounded);
      }
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('adding rooms pushes seats up so seats >= rooms',
            (tester) async {
          await pumpScreen(tester);
          await toStep2(tester);
          for (var i = 0; i < 6; i++) {
            await tapIcon(tester, Icons.add_rounded); // rooms 3 -> 9
          }
          expect(find.text('9'), findsNWidgets(2)); // rooms and seats
        });

    testWidgets('seats plus and minus change the count', (tester) async {
      await pumpScreen(tester);
      await toStep2(tester);
      await tapIcon(tester, Icons.remove_rounded, last: true); // seats -
      expect(find.text('7'), findsOneWidget);
      await tapIcon(tester, Icons.add_rounded, last: true); // seats +
      expect(find.text('8'), findsOneWidget);
    });

    testWidgets('seats cannot drop below the number of rooms', (tester) async {
      await pumpScreen(tester);
      await toStep2(tester);
      for (var i = 0; i < 4; i++) {
        await tapIcon(tester, Icons.remove_rounded, last: true);
      }
      // 8 -> 3 and then it stops (rooms = 3).
      expect(find.text('3'), findsNWidgets(2));
    });

    testWidgets('empty or zero rent shows an error', (tester) async {
      await pumpScreen(tester);
      await toStep2(tester);
      await enter(tester, 0, '');
      await tapText(tester, 'Continue');
      expect(find.text('Enter the seat rent'), findsOneWidget);

      await enter(tester, 0, '0');
      expect(find.text('Enter the seat rent'), findsOneWidget);
      expect(find.text('2/3'), findsOneWidget);
    });

    testWidgets('empty utility shows an error but 0 is allowed',
            (tester) async {
          await pumpScreen(tester);
          await toStep2(tester);
          await enter(tester, 1, '');
          await tapText(tester, 'Continue');
          expect(find.text('Enter 0 if none'), findsOneWidget);

          await enter(tester, 1, '0');
          await tapText(tester, 'Continue');
          expect(find.text('3/3'), findsOneWidget);
        });

    testWidgets('turning every meal off shows an error', (tester) async {
      await pumpScreen(tester);
      await toStep2(tester);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byType(Switch).at(i));
        await tester.pumpAndSettle();
      }
      await tapText(tester, 'Continue');
      expect(find.text('Choose at least one meal'), findsOneWidget);
      expect(find.text('2/3'), findsOneWidget);
    });

    testWidgets('one meal is enough to continue', (tester) async {
      await pumpScreen(tester);
      await toStep2(tester);
      await tester.tap(find.byType(Switch).at(0));
      await tester.tap(find.byType(Switch).at(1));
      await tester.pumpAndSettle();
      await tapText(tester, 'Continue');
      expect(find.text('Finish the house rules'), findsOneWidget);
    });

    testWidgets('bottom back button returns to step 1 and keeps the name',
            (tester) async {
          await pumpScreen(tester);
          await toStep2(tester);
          await tapIcon(tester, Icons.arrow_back_rounded, last: true);
          expect(find.text('Tell us about the place'), findsOneWidget);
          expect(find.text('Shapla Mess'), findsOneWidget);
        });

    testWidgets('header back arrow also returns to the previous step',
            (tester) async {
          await pumpScreen(tester);
          await toStep2(tester);
          await tapIcon(tester, Icons.arrow_back_rounded); // header one
          expect(find.text('1/3'), findsOneWidget);
        });

    testWidgets('system back goes to the previous step', (tester) async {
      await pumpScreen(tester);
      await toStep2(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('1/3'), findsOneWidget);
    });
  });

  group('Step 3 — routine, rules and summary', () {
    testWidgets('shows routine defaults and the final button', (tester) async {
      await pumpScreen(tester);
      await toStep3(tester);
      expect(find.text('Finish the house rules'), findsOneWidget);
      expect(find.text('3/3'), findsOneWidget);
      expect(find.text('Monthly routine'), findsOneWidget);
      expect(find.text('RENT DUE DAY'), findsOneWidget);
      expect(find.text('DAILY MEAL CHANGE CUTOFF'), findsOneWidget);
      expect(find.text('5th of every month'), findsOneWidget);
      expect(find.text('10:00 PM'), findsOneWidget);
      expect(find.text('Create mess'), findsOneWidget);
      expect(find.text('Continue'), findsNothing);
    });

    testWidgets('rent due day dropdown lists correct ordinals',
            (tester) async {
          await pumpScreen(tester);
          await toStep3(tester);
          await tester.tap(find.byType(DropdownButtonFormField<int>));
          await tester.pumpAndSettle();
          for (final o in ['1st', '2nd', '3rd', '11th', '12th', '13th', '21st']) {
            expect(find.text('$o of every month'), findsWidgets);
          }
        });

    testWidgets('can pick another rent due day', (tester) async {
      await pumpScreen(tester);
      await toStep3(tester);
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('10th of every month').last);
      await tester.pumpAndSettle();
      expect(find.text('10th of every month'), findsOneWidget);
      expect(find.text('5th of every month'), findsNothing);
    });

    testWidgets('can pick another meal cutoff', (tester) async {
      await pumpScreen(tester);
      await toStep3(tester);
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('11:59 PM').last);
      await tester.pumpAndSettle();
      expect(find.text('11:59 PM'), findsOneWidget);
      expect(find.text('10:00 PM'), findsNothing);
    });

    testWidgets('starts with two default house rules', (tester) async {
      await pumpScreen(tester);
      await toStep3(tester);
      expect(find.text('House rules'), findsOneWidget);
      expect(find.text('Keep common areas clean'), findsOneWidget);
      expect(find.text('Pay rent within the due date'), findsOneWidget);
    });

    testWidgets('adding a rule shows it and clears the field', (tester) async {
      await pumpScreen(tester);
      await toStep3(tester);
      await enter(tester, 0, 'No smoking');
      await tapIcon(tester, Icons.add_rounded);
      expect(find.text('No smoking'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty);
    });

    testWidgets('keyboard done action also adds a rule', (tester) async {
      await pumpScreen(tester);
      await toStep3(tester);
      await tester.enterText(find.byType(TextField), 'Quiet after 11');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Quiet after 11'), findsOneWidget);
    });

    testWidgets('empty rule is ignored', (tester) async {
      await pumpScreen(tester);
      await toStep3(tester);
      await tapIcon(tester, Icons.add_rounded);
      expect(find.byIcon(Icons.delete_outline_rounded), findsNWidgets(2));
    });

    testWidgets('duplicate rule (any case) is refused with a snackbar',
            (tester) async {
          await pumpScreen(tester);
          await toStep3(tester);
          await enter(tester, 0, 'KEEP COMMON AREAS CLEAN');
          await tapIcon(tester, Icons.add_rounded);
          expect(find.text('That rule is already added'), findsOneWidget);
          expect(find.byIcon(Icons.delete_outline_rounded), findsNWidgets(2));
        });

    testWidgets('rules are capped at 15', (tester) async {
      await pumpScreen(tester);
      await toStep3(tester);
      for (var i = 0; i < 13; i++) {
        await enter(tester, 0, 'Rule number $i');
        await tapIcon(tester, Icons.add_rounded);
      }
      expect(find.byIcon(Icons.delete_outline_rounded), findsNWidgets(15));

      await enter(tester, 0, 'One too many');
      await tapIcon(tester, Icons.add_rounded);
      expect(find.text('You can add up to 15 rules'), findsOneWidget);
      expect(find.text('One too many'), findsNothing);
    });

    testWidgets('delete removes a rule', (tester) async {
      await pumpScreen(tester);
      await toStep3(tester);
      await tapIcon(tester, Icons.delete_outline_rounded);
      expect(find.text('Keep common areas clean'), findsNothing);
      expect(find.text('Pay rent within the due date'), findsOneWidget);
    });

    testWidgets('summary reflects the entered details', (tester) async {
      await pumpScreen(tester);
      await enter(tester, 0, 'Shapla Mess');
      await enter(tester, 1, 'Mirpur-10');
      await tapText(tester, 'Continue');
      await tapText(tester, 'Continue');
      expect(find.text('Ready to create'), findsOneWidget);
      expect(find.text('Shapla Mess'), findsOneWidget);
      expect(find.text('Mirpur-10'), findsOneWidget);
      expect(find.text('3 rooms · 8 seats'), findsOneWidget);
      expect(find.text('৳3,000 / seat'), findsOneWidget);
    });

    testWidgets('summary shows Not set for a missing area and uses singular room',
            (tester) async {
          await pumpScreen(tester);
          await enter(tester, 0, 'Shapla Mess');
          await tapText(tester, 'Continue');
          for (var i = 0; i < 2; i++) {
            await tapIcon(tester, Icons.remove_rounded); // rooms 3 -> 1
          }
          await enter(tester, 0, '4500');
          await tapText(tester, 'Continue');
          expect(find.text('Not set'), findsOneWidget);
          expect(find.text('1 room · 8 seats'), findsOneWidget);
          expect(find.text('৳4,500 / seat'), findsOneWidget);
        });
  });
}