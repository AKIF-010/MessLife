// File: lib/screens/dashboard_screen/bottom_navigation.dart
import 'package:flutter/material.dart';

import '../../services/chat_live.dart';
import '../../services/live_mess.dart';
import 'theme.dart';

class _NavItem {
  const _NavItem(this.icon, this.activeIcon, this.label, {this.badge = 0});

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badge;
}

class DashboardBottomNavigation extends StatelessWidget {
  const DashboardBottomNavigation({
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Badges are real: pending join / meal requests (admin & managers) and
  /// unread chat messages.
  static List<_NavItem> _itemsNow() {
    final pending =
        LiveMess.instance.requests.where((r) => r.status == 'pending').length;
    final unread =
    ChatLive.instance.rooms.values.fold<int>(0, (a, r) => a + r.unread);
    return [
      const _NavItem(Icons.home_outlined, Icons.home_rounded, 'Home'),
      const _NavItem(Icons.restaurant_menu, Icons.restaurant_menu, 'Daily'),
      _NavItem(Icons.inbox_outlined, Icons.inbox_rounded, 'Request',
          badge: pending),
      _NavItem(Icons.chat_bubble_outline, Icons.chat_bubble_rounded, 'Chat',
          badge: unread),
      const _NavItem(
        Icons.shopping_basket_outlined,
        Icons.shopping_basket_rounded,
        'Bazar',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([LiveMess.instance, ChatLive.instance]),
      builder: (context, _) => _bar(context),
    );
  }

  Widget _bar(BuildContext context) {
    final items = _itemsNow();
    return SafeArea(
      top: false,
      child: Container(
        height: 72,
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 5),
        decoration: const BoxDecoration(
          color: Color(0xFAFFFFFF),
          border: Border(top: BorderSide(color: MessLifeColors.border)),
          boxShadow: [
            BoxShadow(
              color: Color(0x170A2B35),
              blurRadius: 24,
              offset: Offset(0, -8),
            ),
          ],
        ),
        child: Row(
          children: List.generate(items.length, (index) {
            final active = index == selectedIndex;
            final item = items[index];
            final color = active
                ? MessLifeColors.primary
                : MessLifeColors.textSecondary;

            return Expanded(
              child: InkWell(
                onTap: () => onSelected(index),
                borderRadius: BorderRadius.circular(12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 54,
                      height: 30,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: active ? 46 : 32,
                            height: 30,
                            decoration: BoxDecoration(
                              color: active
                                  ? MessLifeColors.mintTint
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              active ? item.activeIcon : item.icon,
                              size: 21,
                              color: color,
                            ),
                          ),
                          if (item.badge > 0)
                            Positioned(
                              top: -4,
                              right: 2,
                              child: Container(
                                constraints: const BoxConstraints(
                                  minWidth: 17,
                                  minHeight: 17,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE5483B),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                                child: Text(
                                  '${item.badge}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.label,
                      style: TextStyle(
                        color: color,
                        fontSize: 10.5,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
