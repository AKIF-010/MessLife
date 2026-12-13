// File: test/screens/requests_screen_test.dart
// Black-box widget tests for lib/screens/requests_screen.dart
// Run: flutter test test/screens/requests_screen_test.dart
//
// NOTE: RequestsScreen reads the LiveMess.instance singleton, so the 3 hooks
// below (marked TODO) must be wired to your live_mess.dart. Everything else
// is ready as-is.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/requests_screen.dart';
import 'package:messlife/services/live_mess.dart';

// ───────────── TODO hooks (adapt to your LiveMess) ─────────────

/// Build a LiveRequest with these field values.
LiveRequest makeReq({
  required String id,
  required bool isJoin,
  required String name,
  String detail = '',
  String phone = '',
  bool mealOn = false,
  DateTime? when,
  String status = 'pending',
}) {
  // TODO: return LiveRequest(...) using your real constructor.
  throw UnimplementedError('makeReq');
}

/// Put the singleton into a known state (requests + manager flag + mess name).
void seedLive({
  required List<LiveRequest> requests,
  bool iAmManager = true,
  String messName = 'Green Mess',
}) {
  // TODO: inject requests/state into LiveMess.instance (test hook / fake).
  throw UnimplementedError('seedLive');
}

/// Decisions recorded by the faked LiveMess.instance.decideRequest.
/// TODO: have your fake append to this list: (requestId, approve).
final List<(String, bool)> decisions = [];

// ───────────── helpers ─────────────

Future<void> pumpScreen(WidgetTester tester) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const MaterialApp(home: RequestsScreen()));
  await tester.pump();
}

LiveRequest joinReq({
  String id = 'j1',
  String name = 'Rahim Uddin',
  String detail = 'Student',
  String phone = '01799-112233',
  DateTime? when,
  String status = 'pending',
}) =>
    makeReq(
      id: id,
      isJoin: true,
      name: name,
      detail: detail,
      phone: phone,
      when: when ?? DateTime.now(),
      status: status,
    );

LiveRequest mealReq({
  String id = 'm1',
  String name = 'Karim',
  String detail = 'Lunch & Dinner · Aug 8–10',
  bool mealOn = true,
  DateTime? when,
  String status = 'pending',
}) =>
    makeReq(
      id: id,
      isJoin: false,
      name: name,
      detail: detail,
      mealOn: mealOn,
      when: when ?? DateTime.now(),
      status: status,
    );

void main() {
  setUp(decisions.clear);

  group('access control', () {
    testWidgets('non-manager sees admin-only message and no requests',
            (tester) async {
          seedLive(requests: [joinReq()], iAmManager: false);
          await pumpScreen(tester);

          expect(find.text('Join and meal requests are handled by the mess admin.'),
              findsOneWidget);
          expect(find.text('Rahim Uddin'), findsNothing);
          expect(find.text('Approve'), findsNothing);
        });

    testWidgets('manager does not see the admin-only message', (tester) async {
      seedLive(requests: [joinReq()]);
      await pumpScreen(tester);

      expect(find.text('Join and meal requests are handled by the mess admin.'),
          findsNothing);
    });
  });

  group('header', () {
    testWidgets('shows title and ADMIN label', (tester) async {
      seedLive(requests: []);
      await pumpScreen(tester);

      expect(find.text('Requests'), findsOneWidget);
      expect(find.text('ADMIN'), findsOneWidget);
    });

    testWidgets('shows pending badge and tab count when pending exist',
            (tester) async {
          seedLive(requests: [joinReq(id: 'a'), mealReq(id: 'b')]);
          await pumpScreen(tester);

          expect(find.text('2 pending'), findsOneWidget);
          expect(find.text('Pending (2)'), findsOneWidget);
          expect(find.text('History'), findsOneWidget);
        });

    testWidgets('hides badge and count when nothing is pending',
            (tester) async {
          seedLive(requests: []);
          await pumpScreen(tester);

          expect(find.textContaining('pending'), findsNothing);
          expect(find.text('Pending'), findsOneWidget);
        });

    testWidgets('only pending requests are counted', (tester) async {
      seedLive(requests: [
        joinReq(id: 'a'),
        joinReq(id: 'b', status: 'approved'),
        mealReq(id: 'c', status: 'rejected'),
      ]);
      await pumpScreen(tester);

      expect(find.text('1 pending'), findsOneWidget);
    });
  });

  group('pending tab', () {
    testWidgets('empty state shows "All caught up!"', (tester) async {
      seedLive(requests: []);
      await pumpScreen(tester);

      expect(find.text('All caught up!'), findsOneWidget);
      expect(find.text('No pending requests right now'), findsOneWidget);
    });

    testWidgets('empty state shown when only decided requests exist',
            (tester) async {
          seedLive(requests: [joinReq(status: 'approved')]);
          await pumpScreen(tester);

          expect(find.text('All caught up!'), findsOneWidget);
        });

    testWidgets('join request card content', (tester) async {
      seedLive(requests: [joinReq()], messName: 'Green Mess');
      await pumpScreen(tester);

      expect(find.text('JOIN REQUESTS'), findsOneWidget);
      expect(find.text('Rahim Uddin'), findsOneWidget);
      expect(find.text('Student · 01799-112233'), findsOneWidget);
      expect(find.text('Requesting to join Green Mess'), findsOneWidget);
      expect(find.text('Approve'), findsOneWidget);
      expect(find.text('Reject'), findsOneWidget);
    });

    testWidgets('meal ON request card content', (tester) async {
      seedLive(requests: [mealReq(mealOn: true)]);
      await pumpScreen(tester);

      expect(find.text('MEAL ON/OFF REQUESTS'), findsOneWidget);
      expect(find.text('Karim'), findsOneWidget);
      expect(find.text('Meal ON'), findsOneWidget);
      expect(find.text('Lunch & Dinner · Aug 8–10'), findsOneWidget);
    });

    testWidgets('meal OFF request shows Meal OFF pill', (tester) async {
      seedLive(requests: [mealReq(mealOn: false)]);
      await pumpScreen(tester);

      expect(find.text('Meal OFF'), findsOneWidget);
      expect(find.text('Meal ON'), findsNothing);
    });

    testWidgets('both sections appear with their counts', (tester) async {
      seedLive(requests: [
        joinReq(id: 'j1', name: 'A One'),
        joinReq(id: 'j2', name: 'B Two'),
        mealReq(id: 'm1', name: 'C Three'),
      ]);
      await pumpScreen(tester);

      expect(find.text('JOIN REQUESTS'), findsOneWidget);
      expect(find.text('MEAL ON/OFF REQUESTS'), findsOneWidget);
      expect(find.text('2'), findsOneWidget); // join count bubble
      expect(find.text('1'), findsOneWidget); // meal count bubble
      expect(find.text('Approve'), findsNWidgets(3));
      expect(find.text('Reject'), findsNWidgets(3));
    });

    testWidgets('section without items is not rendered', (tester) async {
      seedLive(requests: [joinReq()]);
      await pumpScreen(tester);

      expect(find.text('MEAL ON/OFF REQUESTS'), findsNothing);
    });

    testWidgets('join requests are listed before meal requests',
            (tester) async {
          seedLive(requests: [
            mealReq(id: 'm1', name: 'Meal Person'),
            joinReq(id: 'j1', name: 'Join Person'),
          ]);
          await pumpScreen(tester);

          final joinY = tester.getTopLeft(find.text('Join Person')).dy;
          final mealY = tester.getTopLeft(find.text('Meal Person')).dy;
          expect(joinY, lessThan(mealY));
        });
  });

  group('relative time ("ago")', () {
    testWidgets('under a minute => Just now', (tester) async {
      seedLive(requests: [joinReq(when: DateTime.now())]);
      await pumpScreen(tester);
      expect(find.text('Just now'), findsOneWidget);
    });

    testWidgets('minutes', (tester) async {
      seedLive(requests: [
        joinReq(when: DateTime.now().subtract(const Duration(minutes: 5)))
      ]);
      await pumpScreen(tester);
      expect(find.text('5 min ago'), findsOneWidget);
    });

    testWidgets('1 hour is singular', (tester) async {
      seedLive(requests: [
        joinReq(when: DateTime.now().subtract(const Duration(hours: 1)))
      ]);
      await pumpScreen(tester);
      expect(find.text('1 hour ago'), findsOneWidget);
    });

    testWidgets('multiple hours are plural', (tester) async {
      seedLive(requests: [
        joinReq(when: DateTime.now().subtract(const Duration(hours: 3)))
      ]);
      await pumpScreen(tester);
      expect(find.text('3 hours ago'), findsOneWidget);
    });

    testWidgets('1 day is singular', (tester) async {
      seedLive(requests: [
        joinReq(when: DateTime.now().subtract(const Duration(days: 1, hours: 1)))
      ]);
      await pumpScreen(tester);
      expect(find.text('1 day ago'), findsOneWidget);
    });

    testWidgets('multiple days are plural', (tester) async {
      seedLive(requests: [
        joinReq(when: DateTime.now().subtract(const Duration(days: 4)))
      ]);
      await pumpScreen(tester);
      expect(find.text('4 days ago'), findsOneWidget);
    });
  });

  group('approve / reject', () {
    testWidgets('approve calls decideRequest(approve: true) and shows snackbar',
            (tester) async {
          seedLive(requests: [joinReq(id: 'j1', name: 'Rahim Uddin')]);
          await pumpScreen(tester);

          await tester.tap(find.text('Approve'));
          await tester.pump();
          await tester.pump();

          expect(decisions, [('j1', true)]);
          expect(find.text('Rahim Uddin: request approved'), findsOneWidget);
        });

    testWidgets('reject calls decideRequest(approve: false) and shows snackbar',
            (tester) async {
          seedLive(requests: [mealReq(id: 'm1', name: 'Karim')]);
          await pumpScreen(tester);

          await tester.tap(find.text('Reject'));
          await tester.pump();
          await tester.pump();

          expect(decisions, [('m1', false)]);
          expect(find.text('Karim: request rejected'), findsOneWidget);
        });

    testWidgets('acts only on the tapped card', (tester) async {
      seedLive(requests: [
        joinReq(id: 'j1', name: 'First'),
        joinReq(id: 'j2', name: 'Second'),
      ]);
      await pumpScreen(tester);

      await tester.tap(find.text('Approve').last);
      await tester.pump();
      await tester.pump();

      expect(decisions.length, 1);
      expect(decisions.first, ('j2', true));
    });
  });

  group('history tab', () {
    testWidgets('switching tabs shows history and hides pending',
            (tester) async {
          seedLive(requests: [
            joinReq(id: 'p', name: 'Pending Guy'),
            joinReq(id: 'h', name: 'Old Guy', status: 'approved'),
          ]);
          await pumpScreen(tester);

          expect(find.text('Pending Guy'), findsOneWidget);
          expect(find.text('Old Guy'), findsNothing);

          await tester.tap(find.text('History'));
          await tester.pump(const Duration(milliseconds: 300));

          expect(find.text('Old Guy'), findsOneWidget);
          expect(find.text('Pending Guy'), findsNothing);
        });

    testWidgets('empty history shows "No history yet"', (tester) async {
      seedLive(requests: [joinReq()]);
      await pumpScreen(tester);

      await tester.tap(find.text('History'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('No history yet'), findsOneWidget);
    });

    testWidgets('approved and rejected pills', (tester) async {
      seedLive(requests: [
        joinReq(id: 'a', name: 'Aye', status: 'approved'),
        joinReq(id: 'b', name: 'Bee', status: 'rejected'),
      ]);
      await pumpScreen(tester);

      await tester.tap(find.text('History'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('✓ Approved'), findsOneWidget);
      expect(find.text('✕ Rejected'), findsOneWidget);
    });

    testWidgets('history lines for join and meal', (tester) async {
      seedLive(requests: [
        joinReq(id: 'a', name: 'Aye', detail: 'Student', status: 'approved'),
        mealReq(
            id: 'b',
            name: 'Bee',
            detail: 'Dinner · Aug 8',
            mealOn: false,
            status: 'approved'),
        mealReq(
            id: 'c',
            name: 'Cee',
            detail: 'Lunch · Aug 9',
            mealOn: true,
            status: 'rejected'),
      ]);
      await pumpScreen(tester);

      await tester.tap(find.text('History'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Join · Student'), findsOneWidget);
      expect(find.text('Meal OFF · Dinner · Aug 8'), findsOneWidget);
      expect(find.text('Meal ON · Lunch · Aug 9'), findsOneWidget);
    });

    testWidgets('history section titles', (tester) async {
      seedLive(requests: [
        joinReq(id: 'a', status: 'approved'),
        mealReq(id: 'b', status: 'approved'),
      ]);
      await pumpScreen(tester);

      await tester.tap(find.text('History'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('JOIN REQUESTS'), findsOneWidget);
      expect(find.text('MEAL REQUESTS'), findsOneWidget);
    });

    testWidgets('same-day decision shows "Today"', (tester) async {
      seedLive(requests: [
        joinReq(when: DateTime.now(), status: 'approved'),
      ]);
      await pumpScreen(tester);

      await tester.tap(find.text('History'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Today'), findsOneWidget);
    });

    testWidgets('older decision shows "Mon D" date', (tester) async {
      seedLive(requests: [
        joinReq(when: DateTime(2026, 7, 21, 10), status: 'approved'),
      ]);
      await pumpScreen(tester);

      await tester.tap(find.text('History'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Jul 21'), findsOneWidget);
    });

    testWidgets('can switch back to Pending', (tester) async {
      seedLive(requests: [
        joinReq(id: 'p', name: 'Pending Guy'),
        joinReq(id: 'h', name: 'Old Guy', status: 'approved'),
      ]);
      await pumpScreen(tester);

      await tester.tap(find.text('History'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.textContaining('Pending'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Pending Guy'), findsOneWidget);
      expect(find.text('Old Guy'), findsNothing);
    });
  });

  group('avatar', () {
    testWidgets('shows uppercase first letter', (tester) async {
      seedLive(requests: [joinReq(name: 'rahim')]);
      await pumpScreen(tester);

      expect(find.text('R'), findsOneWidget);
    });

    testWidgets('empty name shows "?"', (tester) async {
      seedLive(requests: [joinReq(name: '   ')]);
      await pumpScreen(tester);

      expect(find.text('?'), findsOneWidget);
    });
  });

  group('navigation', () {
    testWidgets('header back button pops the route', (tester) async {
      seedLive(requests: []);
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(ctx).push(
                  MaterialPageRoute(builder: (_) => const RequestsScreen()),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Requests'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Requests'), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  });
}