import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/bazar_screen.dart';
import 'package:messlife/screens/chats_screen.dart';
import 'package:messlife/screens/daily_screen.dart';
import 'package:messlife/screens/members_screen.dart';
import 'package:messlife/screens/requests_screen.dart';

import '../helpers/test_app.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(buildTestApp(const MembersScreen()));
    await tester.pumpAndSettle();
  }

  /// Opens MembersScreen on top of a root page, so back / nav can be tested.
  Future<void> pumpPushed(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(buildTestApp(Builder(
      builder: (context) => Scaffold(
        body: ElevatedButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const MembersScreen()),
          ),
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
  }

  Finder richText(String text) =>
      find.textContaining(text, findRichText: true);

  group('Layout', () {
    testWidgets('shows header, count and search field', (tester) async {
      await pumpScreen(tester);
      expect(find.text('AL-AMIN MESS'), findsOneWidget);
      expect(find.text('Members'), findsOneWidget);
      expect(find.text('7 members'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Search by name or role...'), findsOneWidget);
      expect(find.byIcon(Icons.search_rounded), findsOneWidget);
    });

    testWidgets('lists all seven sample members', (tester) async {
      await pumpScreen(tester);
      for (final name in [
        'Akif Hossain',
        'Rakib Hasan',
        'Solikath Islam',
        'Sourov Ahmed',
        'Saiful Alam',
        'Mushfiq Ullah',
        'Maruf Hossain',
      ]) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.byIcon(Icons.chevron_right_rounded), findsNWidgets(7));
    });

    testWidgets('shows avatar initials', (tester) async {
      await pumpScreen(tester);
      expect(find.text('A'), findsOneWidget);
      expect(find.text('R'), findsOneWidget);
      expect(find.text('M'), findsNWidgets(2)); // Mushfiq, Maruf
      expect(find.text('S'), findsNWidgets(3)); // Solikath, Sourov, Saiful
    });

    testWidgets('shows role tags and since dates', (tester) async {
      await pumpScreen(tester);
      expect(find.text('Student'), findsNWidgets(3));
      expect(find.text('Software Eng.'), findsOneWidget);
      expect(find.text('Freelancer'), findsOneWidget);
      expect(find.text('Job Holder'), findsNWidgets(2));
      expect(find.text('Since Jan 12'), findsNWidgets(2));
      expect(find.text('Since Feb 3'), findsNWidgets(2));
      expect(find.text('Since Mar 20'), findsNWidgets(2));
      expect(find.text('Since Apr 1'), findsOneWidget);
    });

    testWidgets('only the admin has the ADMIN badge', (tester) async {
      await pumpScreen(tester);
      expect(find.text('ADMIN'), findsOneWidget);
    });

    testWidgets('shows the bottom navigation', (tester) async {
      await pumpScreen(tester);
      for (final label in ['Home', 'Daily', 'Request', 'Chat', 'Bazar']) {
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('back arrow closes the screen', (tester) async {
      await pumpPushed(tester);
      expect(find.byType(MembersScreen), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(MembersScreen), findsNothing);
    });
  });

  group('Search', () {
    testWidgets('filters by name', (tester) async {
      await pumpScreen(tester);
      await search(tester, 'rakib');
      expect(find.text('Rakib Hasan'), findsOneWidget);
      expect(find.text('Akif Hossain'), findsNothing);
      expect(find.text('Saiful Alam'), findsNothing);
    });

    testWidgets('filters by role', (tester) async {
      await pumpScreen(tester);
      await search(tester, 'job holder');
      expect(find.text('Saiful Alam'), findsOneWidget);
      expect(find.text('Maruf Hossain'), findsOneWidget);
      expect(find.text('Akif Hossain'), findsNothing);
    });

    testWidgets('is case-insensitive and trims spaces', (tester) async {
      await pumpScreen(tester);
      await search(tester, '  FREELANCER  ');
      expect(find.text('Sourov Ahmed'), findsOneWidget);
      expect(find.text('Rakib Hasan'), findsNothing);
    });

    testWidgets('matching "admin" finds the admin member', (tester) async {
      await pumpScreen(tester);
      await search(tester, 'admin');
      expect(find.text('Akif Hossain'), findsOneWidget);
      expect(find.text('Rakib Hasan'), findsNothing);
    });

    testWidgets('does not change the header member count', (tester) async {
      await pumpScreen(tester);
      await search(tester, 'rakib');
      expect(find.text('7 members'), findsOneWidget);
    });

    testWidgets('shows the empty state when nothing matches', (tester) async {
      await pumpScreen(tester);
      await search(tester, 'zzzz');
      expect(find.text('No members found'), findsOneWidget);
      expect(find.text('Try a different name or role'), findsOneWidget);
      expect(find.text('🔍'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
    });

    testWidgets('clear button appears only with text', (tester) async {
      await pumpScreen(tester);
      expect(find.byIcon(Icons.close_rounded), findsNothing);
      await search(tester, 'abc');
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    });

    testWidgets('clear button resets the search and the list', (tester) async {
      await pumpScreen(tester);
      await search(tester, 'zzzz');
      expect(find.text('No members found'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('No members found'), findsNothing);
      expect(find.text('Akif Hossain'), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsNothing);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller?.text, '');
    });
  });

  group('Member detail sheet', () {
    testWidgets('tapping a member opens the sheet', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Rakib Hasan'));
      await tester.pumpAndSettle();
      expect(find.text('Member since'), findsOneWidget);
      expect(find.text('12 January 2026'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
      expect(find.byIcon(Icons.calendar_today_outlined), findsOneWidget);
      // Name and role now appear in the list and in the sheet.
      expect(find.text('Rakib Hasan'), findsNWidgets(2));
      expect(find.text('Software Eng.'), findsNWidgets(2));
    });

    testWidgets('sheet shows the admin badge for the admin', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Akif Hossain'));
      await tester.pumpAndSettle();
      expect(find.text('ADMIN'), findsNWidgets(2)); // card + sheet
      expect(find.text('Member since'), findsOneWidget);
    });

    testWidgets('sheet has no admin badge for a regular member',
            (tester) async {
          await pumpScreen(tester);
          await tester.tap(find.text('Maruf Hossain'));
          await tester.pumpAndSettle();
          expect(find.text('ADMIN'), findsOneWidget); // only Akif's card
          expect(find.text('1 April 2026'), findsOneWidget);
        });

    testWidgets('Close dismisses the sheet', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Saiful Alam'));
      await tester.pumpAndSettle();
      expect(find.text('Member since'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Member since'), findsNothing);
      expect(find.text('Close'), findsNothing);
    });

    testWidgets('can open a filtered member', (tester) async {
      await pumpScreen(tester);
      await search(tester, 'sourov');
      await tester.tap(find.text('Sourov Ahmed'));
      await tester.pumpAndSettle();
      expect(find.text('3 February 2026'), findsOneWidget);
    });
  });

  group('Bottom navigation', () {
    testWidgets('hides the bottom bar while the keyboard is open',
            (tester) async {
          tester.view.physicalSize = const Size(1080, 3600);
          tester.view.devicePixelRatio = 2.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          tester.view.viewInsets = const FakeViewPadding(bottom: 600);
          addTearDown(tester.view.resetViewInsets);
          await tester.pumpWidget(buildTestApp(const MembersScreen()));
          await tester.pumpAndSettle();
          expect(find.text('Daily'), findsNothing);
          expect(find.text('Bazar'), findsNothing);
        });

    testWidgets('Home returns to the root screen', (tester) async {
      await pumpPushed(tester);
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.byType(MembersScreen), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('Daily opens the daily screen', (tester) async {
      await pumpPushed(tester);
      await tester.tap(find.text('Daily'));
      await tester.pumpAndSettle();
      expect(find.byType(DailyScreen), findsOneWidget);
      expect(find.byType(MembersScreen), findsNothing);
    });

    testWidgets('Request opens the requests screen', (tester) async {
      await pumpPushed(tester);
      await tester.tap(find.text('Request'));
      await tester.pumpAndSettle();
      expect(find.byType(RequestsScreen), findsOneWidget);
      expect(find.byType(MembersScreen), findsNothing);
    });

    testWidgets('Chat opens the chats screen', (tester) async {
      await pumpPushed(tester);
      await tester.tap(find.text('Chat'));
      await tester.pumpAndSettle();
      expect(find.byType(ChatsScreen), findsOneWidget);
      expect(find.byType(MembersScreen), findsNothing);
    });

    testWidgets('Bazar opens the bazar screen', (tester) async {
      await pumpPushed(tester);
      await tester.tap(find.text('Bazar'));
      await tester.pumpAndSettle();
      expect(find.byType(BazarScreen), findsOneWidget);
      expect(find.byType(MembersScreen), findsNothing);
    });
  });
}