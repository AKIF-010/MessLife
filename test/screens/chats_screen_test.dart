import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/chats_screen.dart';

import '../helpers/test_app.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(buildTestApp(const ChatsScreen()));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String q) async {
    await tester.enterText(find.byType(TextField), q);
    await tester.pumpAndSettle();
  }

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send_outlined));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
  }

  group('Chat list', () {
    testWidgets('shows title, search box and the four sections',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('Chats'), findsOneWidget);
          expect(find.text('Search chats...'), findsOneWidget);
          expect(find.text('MESS GROUP'), findsOneWidget);
          expect(find.text('ADMIN & MANAGER'), findsOneWidget);
          expect(find.text('MEMBERS'), findsOneWidget);
          expect(find.text('CONTACTS · FROM FIND A MESS'), findsOneWidget);
        });

    testWidgets('lists all twelve chats', (tester) async {
      await pumpScreen(tester);
      for (final n in [
        'Mess Group',
        'Rakib Hasan',
        'Akif Hossain',
        'Solikath Islam',
        'Sourov Ahmed',
        'Saiful Alam',
        'Mushfiq Ullah',
        'Maruf Hossain',
        'Rahim Uddin',
        'Karim Sheikh',
        'Nayem Islam',
        'Farhan Ali',
      ]) {
        expect(find.text(n), findsOneWidget);
      }
    });

    testWidgets('shows last messages and times', (tester) async {
      await pumpScreen(tester);
      expect(find.text("I think it's Rakib and Sumon today."), findsOneWidget);
      expect(find.text('Hey, what time is dinner?'), findsOneWidget);
      expect(find.text('1:18 PM'), findsOneWidget);
      expect(find.text('10:05 AM'), findsOneWidget);
      expect(find.text('Yesterday'), findsNWidgets(3));
      expect(find.text('2 days ago'), findsOneWidget);
    });

    testWidgets('mess group shows member count and unread badge',
            (tester) async {
          await pumpScreen(tester);
          expect(find.text('7 members'), findsOneWidget);
          expect(find.text('2'), findsOneWidget);
        });

    testWidgets('shows role tags', (tester) async {
      await pumpScreen(tester);
      expect(find.text('Admin'), findsOneWidget);
      expect(find.text('Manager'), findsOneWidget);
      expect(find.text('Member'), findsNWidgets(5));
    });
  });

  group('Search', () {
    testWidgets('filters by name and keeps only matching sections',
            (tester) async {
          await pumpScreen(tester);
          await search(tester, 'rakib');
          // Matches Rakib Hasan by name and Mess Group by its last message.
          expect(find.text('Rakib Hasan'), findsOneWidget);
          expect(find.text('Mess Group'), findsOneWidget);
          expect(find.text('Akif Hossain'), findsNothing);
          expect(find.text('MEMBERS'), findsNothing);
          expect(find.text('CONTACTS · FROM FIND A MESS'), findsNothing);
        });

    testWidgets('is case-insensitive', (tester) async {
      await pumpScreen(tester);
      await search(tester, 'RAKIB');
      expect(find.text('Rakib Hasan'), findsOneWidget);
    });

    testWidgets('also searches the last message text', (tester) async {
      await pumpScreen(tester);
      await search(tester, 'seat');
      expect(find.text('Karim Sheikh'), findsOneWidget);
      expect(find.text('Rakib Hasan'), findsNothing);
      expect(find.text('MESS GROUP'), findsNothing);
      expect(find.text('CONTACTS · FROM FIND A MESS'), findsOneWidget);
    });

    testWidgets('shows an empty state when nothing matches', (tester) async {
      await pumpScreen(tester);
      await search(tester, 'zzzz');
      expect(find.text('No chats found'), findsOneWidget);
      expect(find.text('MESS GROUP'), findsNothing);
    });

    testWidgets('clear button resets the search', (tester) async {
      await pumpScreen(tester);
      await search(tester, 'zzzz');
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('No chats found'), findsNothing);
      expect(find.text('Mess Group'), findsOneWidget);
      expect(find.text('Farhan Ali'), findsOneWidget);
    });
  });

  group('Conversation', () {
    testWidgets('opens with name, offline status and the seeded message',
            (tester) async {
          await pumpScreen(tester);
          await tapText(tester, 'Solikath Islam');
          expect(find.text('Solikath Islam'), findsOneWidget);
          expect(find.text('Offline'), findsOneWidget);
          expect(find.text('Hey, what time is dinner?'), findsOneWidget);
          expect(find.text('8:00 PM'), findsOneWidget);
          expect(find.text('Type a message...'), findsOneWidget);
        });

    testWidgets('online contacts show Online', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, 'Rakib Hasan');
      expect(find.text('Online'), findsOneWidget);
    });

    testWidgets('group chat shows the member count', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, 'Mess Group');
      expect(find.text('7 members'), findsOneWidget);
    });

    testWidgets('opening a chat clears its unread badge', (tester) async {
      await pumpScreen(tester);
      expect(find.text('2'), findsOneWidget);
      await tapText(tester, 'Mess Group');
      await back(tester);
      expect(find.text('2'), findsNothing);
    });

    testWidgets('a contact with no history shows the empty prompt',
            (tester) async {
          await pumpScreen(tester);
          await tapText(tester, 'Nayem Islam');
          expect(find.text('No messages yet. Say hi 👋'), findsOneWidget);

          await send(tester, 'Hi Nayem');
          expect(find.text('No messages yet. Say hi 👋'), findsNothing);
          expect(find.text('Hi Nayem'), findsOneWidget);
        });

    testWidgets('sending adds a bubble and clears the input', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, 'Solikath Islam');
      await send(tester, 'Hello');
      expect(find.text('Hello'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty);
    });

    testWidgets('keyboard send action also sends', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, 'Solikath Islam');
      await tester.enterText(find.byType(TextField), 'Via keyboard');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      expect(find.text('Via keyboard'), findsOneWidget);
    });

    testWidgets('whitespace-only text cannot be sent', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, 'Solikath Islam');
      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.send_outlined));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          '   '); // nothing was sent or cleared
    });

    testWidgets('chat list shows the sent message as the last message',
            (tester) async {
          await pumpScreen(tester);
          await tapText(tester, 'Solikath Islam');
          await send(tester, 'Hello');
          await back(tester);
          expect(find.text('You: Hello'), findsOneWidget);
          expect(find.text('Hey, what time is dinner?'), findsNothing);
        });

    testWidgets('reopening keeps the earlier messages', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, 'Solikath Islam');
      await send(tester, 'Hello');
      await back(tester);

      await tapText(tester, 'You: Hello');
      expect(find.text('Hey, what time is dinner?'), findsOneWidget);
      expect(find.text('Hello'), findsOneWidget);
    });

    testWidgets('back arrow returns to the chat list', (tester) async {
      await pumpScreen(tester);
      await tapText(tester, 'Solikath Islam');
      await back(tester);
      expect(find.text('Chats'), findsOneWidget);
      expect(find.text('MESS GROUP'), findsOneWidget);
    });
  });
}