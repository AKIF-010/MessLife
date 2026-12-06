import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/screens/dashboard_screen.dart';

import '../helpers/test_app.dart';

void main() {
  Future<void> pumpWidgetInApp(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      buildTestApp(Scaffold(body: SingleChildScrollView(child: child))),
    );
    await tester.pumpAndSettle();
  }

  // Member names are rendered with Text.rich, so search rich text too.
  Finder richText(String text) =>
      find.textContaining(text, findRichText: true);

  group('Theme', () {
    testWidgets('uses Material 3 and the brand palette', (tester) async {
      final theme = buildMessLifeTheme();
      expect(theme.useMaterial3, isTrue);
      expect(theme.scaffoldBackgroundColor, MessLifeColors.background);
      expect(theme.colorScheme.primary, MessLifeColors.primary);
      expect(theme.colorScheme.secondary, MessLifeColors.accent);
      expect(theme.dividerColor, MessLifeColors.border);
    });
  });

  group('MemberStat', () {
    test('formats whole meals without decimals', () {
      expect(const MemberStat('A', 42, 0, 0, 0).mealsText, '42');
    });

    test('keeps up to two decimals for fractional meals', () {
      expect(const MemberStat('A', 42.5, 0, 0, 0).mealsText, '42.5');
      expect(const MemberStat('A', 10.256, 0, 0, 0).mealsText, '10.26');
    });

    test('isCurrentUser defaults to false', () {
      expect(const MemberStat('A', 1, 1, 1, 1).isCurrentUser, isFalse);
      expect(
        const MemberStat('A', 1, 1, 1, 1, isCurrentUser: true).isCurrentUser,
        isTrue,
      );
    });
  });

  group('MessCostCard', () {
    testWidgets('shows all five metrics formatted', (tester) async {
      await pumpWidgetInApp(
        tester,
        const MessCostCard(
          bazar: 12345,
          meals: 100,
          mealRate: 61.7,
          deposit: 15000,
          net: 1930,
        ),
      );
      expect(find.text('MESS COST'), findsOneWidget);
      expect(find.text('THIS MONTH'), findsOneWidget);
      expect(find.text('BAZAR'), findsOneWidget);
      expect(find.text('MEALS'), findsOneWidget);
      expect(find.text('MEAL RATE'), findsOneWidget);
      expect(find.text('TOTAL DEPOSIT'), findsOneWidget);
      expect(find.text('NET BALANCE'), findsOneWidget);
      expect(find.text('৳12,345'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      expect(find.text('৳61.70'), findsOneWidget);
      expect(find.text('৳15,000'), findsOneWidget);
      expect(find.text('+৳1,930'), findsOneWidget);
    });

    testWidgets('shows a minus sign for a negative net balance',
            (tester) async {
          await pumpWidgetInApp(
            tester,
            const MessCostCard(
              bazar: 500,
              meals: 10,
              mealRate: 50,
              deposit: 0,
              net: -1271,
            ),
          );
          expect(find.text('−৳1,271'), findsOneWidget);
        });

    testWidgets('shows plain ৳0 when net is zero', (tester) async {
      await pumpWidgetInApp(
        tester,
        const MessCostCard(
          bazar: 500,
          meals: 10,
          mealRate: 50,
          deposit: 7,
          net: 0,
        ),
      );
      expect(find.text('৳0'), findsOneWidget);
    });

    testWidgets('net balance is mint when positive, red when negative',
            (tester) async {
          await pumpWidgetInApp(
            tester,
            const MessCostCard(
              bazar: 1,
              meals: 1,
              mealRate: 1,
              deposit: 1,
              net: 250,
            ),
          );
          var text = tester.widget<Text>(find.text('+৳250'));
          expect(text.style?.color, MessLifeColors.mint);

          await pumpWidgetInApp(
            tester,
            const MessCostCard(
              bazar: 1,
              meals: 1,
              mealRate: 1,
              deposit: 1,
              net: -250,
            ),
          );
          text = tester.widget<Text>(find.text('−৳250'));
          expect(text.style?.color, const Color(0xFFFF6B6B));
        });
  });

  group('DashboardHeader', () {
    testWidgets('shows greeting, date and mess name', (tester) async {
      await pumpWidgetInApp(
        tester,
        const DashboardHeader(
          firstName: 'Rahim',
          dateText: 'Sun, 6 December 2026',
          messName: 'Green House',
          memberCount: 8,
        ),
      );
      expect(find.text('MESSLIFE BD'), findsOneWidget);
      expect(find.text('Welcome, Rahim!'), findsOneWidget);
      expect(find.text('Sun, 6 December 2026'), findsOneWidget);
      expect(find.text('Green House'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('8 Members'), findsOneWidget);
    });

    testWidgets('falls back to a generic welcome without a name',
            (tester) async {
          await pumpWidgetInApp(
            tester,
            const DashboardHeader(
              firstName: '',
              dateText: 'today',
              messName: 'Mess',
            ),
          );
          expect(find.text('Welcome!'), findsOneWidget);
        });

    testWidgets('hides the members pill while the count is unknown',
            (tester) async {
          await pumpWidgetInApp(
            tester,
            const DashboardHeader(
              firstName: 'A',
              dateText: 'today',
              messName: 'Mess',
            ),
          );
          expect(find.textContaining('Member'), findsNothing);
          expect(find.byIcon(Icons.people_outline), findsNothing);
        });

    testWidgets('uses singular for one member', (tester) async {
      await pumpWidgetInApp(
        tester,
        const DashboardHeader(
          firstName: 'A',
          dateText: 'today',
          messName: 'Mess',
          memberCount: 1,
        ),
      );
      expect(find.text('1 Member'), findsOneWidget);
    });

    testWidgets('menu button calls onMenu', (tester) async {
      var taps = 0;
      await pumpWidgetInApp(
        tester,
        DashboardHeader(
          firstName: 'A',
          dateText: 'today',
          messName: 'Mess',
          onMenu: () => taps++,
        ),
      );
      await tester.tap(find.byIcon(Icons.menu_rounded));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('renders the floating cost card when given', (tester) async {
      await pumpWidgetInApp(
        tester,
        const DashboardHeader(
          firstName: 'A',
          dateText: 'today',
          messName: 'Mess',
          costCard: MessCostCard(
            bazar: 1000,
            meals: 20,
            mealRate: 50,
            deposit: 2000,
            net: 1000,
          ),
        ),
      );
      expect(find.text('MESS COST'), findsOneWidget);
      expect(find.text('৳1,000'), findsOneWidget);
    });

    testWidgets('shows the notification dot only when requested',
            (tester) async {
          await pumpWidgetInApp(
            tester,
            const DashboardHeader(
              firstName: 'A',
              dateText: 'today',
              messName: 'Mess',
            ),
          );
          expect(find.byIcon(Icons.notifications_none_rounded), findsOneWidget);
        });
  });

  group('QuickActionCell', () {
    testWidgets('shows title and subtitle and handles taps', (tester) async {
      var taps = 0;
      await pumpWidgetInApp(
        tester,
        QuickActionCell(
          icon: Icons.shopping_basket_outlined,
          title: 'Bazar',
          subtitle: 'Add expense',
          iconColor: MessLifeColors.warning,
          iconBackground: MessLifeColors.warningBackground,
          onTap: () => taps++,
        ),
      );
      expect(find.text('Bazar'), findsOneWidget);
      expect(find.text('Add expense'), findsOneWidget);
      expect(find.byIcon(Icons.shopping_basket_outlined), findsOneWidget);
      await tester.tap(find.text('Bazar'));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('does not crash when onTap is null', (tester) async {
      await pumpWidgetInApp(
        tester,
        const QuickActionCell(
          icon: Icons.account_balance_wallet_outlined,
          title: 'Payment',
          subtitle: 'Record money',
          iconColor: MessLifeColors.information,
          iconBackground: MessLifeColors.informationBackground,
        ),
      );
      await tester.tap(find.text('Payment'));
      await tester.pumpAndSettle();
      expect(find.text('Payment'), findsOneWidget);
    });
  });

  group('BalanceSummaryCell', () {
    testWidgets('shows label, amount and member text', (tester) async {
      await pumpWidgetInApp(
        tester,
        const BalanceSummaryCell(
          label: 'EXTRA CREDIT',
          amount: '+৳1,930',
          memberText: '3 members',
          icon: Icons.trending_up_rounded,
          foreground: MessLifeColors.success,
          background: MessLifeColors.successBackground,
        ),
      );
      expect(find.text('EXTRA CREDIT'), findsOneWidget);
      expect(find.text('+৳1,930'), findsOneWidget);
      expect(find.text('3 members'), findsOneWidget);
      expect(find.byIcon(Icons.trending_up_rounded), findsOneWidget);
    });
  });

  group('FinanceCell', () {
    testWidgets('shows label, amount and caption', (tester) async {
      await pumpWidgetInApp(
        tester,
        const FinanceCell(
          label: 'MY DEPOSIT',
          amount: '৳3,000',
          caption: 'Paid this month',
          background: MessLifeColors.alternateSurface,
          amountColor: MessLifeColors.navy,
        ),
      );
      expect(find.text('MY DEPOSIT'), findsOneWidget);
      expect(find.text('৳3,000'), findsOneWidget);
      expect(find.text('Paid this month'), findsOneWidget);
    });
  });

  group('CostLine', () {
    testWidgets('shows title, subtitle and amount', (tester) async {
      await pumpWidgetInApp(
        tester,
        const CostLine(
          title: 'Seat Rent',
          subtitle: 'fixed monthly rent',
          amount: '৳2,500',
        ),
      );
      expect(find.text('Seat Rent'), findsOneWidget);
      expect(find.text('fixed monthly rent'), findsOneWidget);
      expect(find.text('৳2,500'), findsOneWidget);
      expect(find.byType(Icon), findsNothing);
    });

    testWidgets('shows the trailing icon when given', (tester) async {
      await pumpWidgetInApp(
        tester,
        const CostLine(
          title: 'Utility',
          subtitle: 'per head share',
          amount: '৳480',
          trailingIcon: Icons.keyboard_arrow_down_rounded,
        ),
      );
      expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
    });
  });

  group('UtilityBreakdown', () {
    testWidgets('lists the sample utilities', (tester) async {
      await pumpWidgetInApp(tester, const UtilityBreakdown());
      for (final label in ['Electricity', 'Wi-Fi', 'Gas', 'Cleaning']) {
        expect(find.text(label), findsOneWidget);
      }
      for (final amount in ['৳180', '৳120', '৳100', '৳80']) {
        expect(find.text(amount), findsOneWidget);
      }
    });
  });

  group('MemberStatsCard', () {
    const members = [
      MemberStat('Rahim', 30, 2500, 3000, 500, isCurrentUser: true),
      MemberStat('Karim', 25.5, 2200, 1900, -300),
      MemberStat('Salam', 20, 1800, 1800, 0),
    ];

    testWidgets('shows header, table headings and member count',
            (tester) async {
          await pumpWidgetInApp(tester, const MemberStatsCard(members: members));
          expect(find.text('THIS MONTH'), findsOneWidget);
          expect(find.text('Member Meal Stats'), findsOneWidget);
          expect(find.text('3 members'), findsOneWidget);
          for (final h in ['NAME', 'MEALS', 'COST', 'PAID', 'BAL']) {
            expect(find.text(h), findsOneWidget);
          }
        });

    testWidgets('shows one row per member', (tester) async {
      await pumpWidgetInApp(tester, const MemberStatsCard(members: members));
      expect(find.byType(MemberTableRow), findsNWidgets(3));
      expect(richText('Rahim'), findsOneWidget);
      expect(richText('Karim'), findsOneWidget);
      expect(richText('Salam'), findsOneWidget);
    });

    testWidgets('marks only the current user with YOU', (tester) async {
      await pumpWidgetInApp(tester, const MemberStatsCard(members: members));
      expect(richText('YOU'), findsOneWidget);
    });

    testWidgets('formats meals, cost and paid amounts', (tester) async {
      await pumpWidgetInApp(tester, const MemberStatsCard(members: members));
      expect(find.text('30'), findsOneWidget);
      expect(find.text('25.5'), findsOneWidget);
      expect(find.text('৳2,500'), findsOneWidget);
      expect(find.text('৳3,000'), findsOneWidget);
      expect(find.text('৳2,200'), findsOneWidget);
      expect(find.text('৳1,900'), findsOneWidget);
    });

    testWidgets('balance pills show sign for credit, due and settled',
            (tester) async {
          await pumpWidgetInApp(tester, const MemberStatsCard(members: members));
          expect(find.text('+৳500'), findsOneWidget);
          expect(find.text('−৳300'), findsOneWidget);
          expect(find.text('৳0'), findsOneWidget);
        });

    testWidgets('uses the first letter of the name as avatar',
            (tester) async {
          await pumpWidgetInApp(tester, const MemberStatsCard(members: members));
          expect(find.text('R'), findsOneWidget);
          expect(find.text('K'), findsOneWidget);
          expect(find.text('S'), findsOneWidget);
        });

    testWidgets('shows a question mark avatar for an empty name',
            (tester) async {
          await pumpWidgetInApp(
            tester,
            const MemberStatsCard(members: [MemberStat('', 1, 1, 1, 1)]),
          );
          expect(find.text('?'), findsOneWidget);
        });

    testWidgets('uses singular for a single member', (tester) async {
      await pumpWidgetInApp(
        tester,
        const MemberStatsCard(members: [MemberStat('Solo', 1, 1, 1, 1)]),
      );
      expect(find.text('1 member'), findsOneWidget);
    });

    testWidgets('report button calls onViewReport', (tester) async {
      var taps = 0;
      await pumpWidgetInApp(
        tester,
        MemberStatsCard(members: members, onViewReport: () => taps++),
      );
      expect(find.text('MEMBER FINANCES'), findsOneWidget);
      await tester.tap(find.text('View complete monthly report'));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });
  });

  group('DashboardBottomNavigation', () {
    testWidgets('shows all five tabs', (tester) async {
      await pumpWidgetInApp(
        tester,
        DashboardBottomNavigation(selectedIndex: 0, onSelected: (_) {}),
      );
      for (final label in ['Home', 'Daily', 'Request', 'Chat', 'Bazar']) {
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('shows placeholder badges on Daily and Request',
            (tester) async {
          await pumpWidgetInApp(
            tester,
            DashboardBottomNavigation(selectedIndex: 0, onSelected: (_) {}),
          );
          expect(find.text('5'), findsOneWidget);
          expect(find.text('4'), findsOneWidget);
        });

    testWidgets('selected tab uses the filled icon', (tester) async {
      await pumpWidgetInApp(
        tester,
        DashboardBottomNavigation(selectedIndex: 0, onSelected: (_) {}),
      );
      expect(find.byIcon(Icons.home_rounded), findsOneWidget);
      expect(find.byIcon(Icons.home_outlined), findsNothing);
      expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);
    });

    testWidgets('tapping a tab reports its index', (tester) async {
      final tapped = <int>[];
      await pumpWidgetInApp(
        tester,
        DashboardBottomNavigation(selectedIndex: 0, onSelected: tapped.add),
      );
      await tester.tap(find.text('Daily'));
      await tester.tap(find.text('Request'));
      await tester.tap(find.text('Chat'));
      await tester.tap(find.text('Bazar'));
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(tapped, [1, 2, 3, 4, 0]);
    });

    testWidgets('changing selectedIndex moves the active icon',
            (tester) async {
          await pumpWidgetInApp(
            tester,
            DashboardBottomNavigation(selectedIndex: 3, onSelected: (_) {}),
          );
          expect(find.byIcon(Icons.chat_bubble_rounded), findsOneWidget);
          expect(find.byIcon(Icons.home_outlined), findsOneWidget);
        });
  });

  group('RingsOverlay', () {
    testWidgets('renders its child above the painted rings', (tester) async {
      await pumpWidgetInApp(
        tester,
        const SizedBox(
          height: 100,
          child: RingsOverlay(child: Text('inside')),
        ),
      );
      expect(find.text('inside'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RingsOverlay),
          matching: find.byType(CustomPaint),
        ),
        findsWidgets,
      );
    });
  });
}