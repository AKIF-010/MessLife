
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cells.dart';
import 'formatters.dart';
import 'rings.dart';
import 'theme.dart';

class HeaderIcon extends StatelessWidget {
  const HeaderIcon({
    required this.icon,
    this.showNotification = false,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final bool showNotification;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: const Color(0x1FFFFFFF),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: const Color(0x24FFFFFF)),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(icon, size: 22, color: Colors.white),
            if (showNotification)
              Positioned(
                top: 9,
                right: 10,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B6B),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: MessLifeColors.navySecondary,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class HeaderPill extends StatelessWidget {
  const HeaderPill({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: const Color(0x24FFFFFF)),
      ),
      child: child,
    );
  }
}

class StatusDot extends StatelessWidget {
  const StatusDot({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: 7,
      decoration: const BoxDecoration(
        color: MessLifeColors.brandGreen,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x6611CE7E),
            blurRadius: 6,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}

/// Gradient header. When [costCard] is given it floats over the bottom edge
/// of the gradient (the card is part of the layout, so its height never has
/// to be guessed: the gradient stops [_overlap] pixels above the card's
/// bottom). Without a card the gradient simply wraps the pills.
class DashboardHeader extends StatelessWidget {
  const DashboardHeader({
    required this.firstName,
    required this.dateText,
    required this.messName,
    this.memberCount,
    this.costCard,
    this.messCode,
    this.onMenu,
    this.onNotifications,
    this.notificationDot = true,
    super.key,
  });

  final String firstName;
  final String dateText;
  final String messName;

  /// Null while loading: the members pill is hidden.
  final int? memberCount;
  final Widget? costCard;
  final String? messCode;

  /// Called when the menu button is tapped.
  final VoidCallback? onMenu;

  /// Called when the notification button is tapped.
  final VoidCallback? onNotifications;

  /// The small red dot on the bell.
  final bool notificationDot;

  static const double _overlap = 46;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;

    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          bottom: costCard == null ? 0 : _overlap,
          child: Container(
            decoration: const BoxDecoration(
              gradient: MessLifeColors.headerGradient,
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(26),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: const RingsOverlay(
              alignment: Alignment(0.95, 0.1),
              child: SizedBox.expand(),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, top + 16, 16, 0),
          child: Column(
            children: [
              Row(
                children: [
                  HeaderIcon(
                    icon: Icons.menu_rounded,
                    onTap: onMenu,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'MESSLIFE BD',
                          style: TextStyle(
                            color: Color(0x8CFFFFFF),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          firstName.isEmpty
                              ? 'Welcome!'
                              : 'Welcome, $firstName!',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          dateText,
                          style: const TextStyle(
                            color: Color(0x8CFFFFFF),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  HeaderIcon(
                    icon: Icons.notifications_none_rounded,
                    showNotification: notificationDot,
                    onTap: onNotifications,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Mess name, member count and mess code in one row.
              Row(
                children: [
                  Flexible(
                    child: HeaderPill(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const StatusDot(),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              messName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'Active',
                            style: TextStyle(
                              color: MessLifeColors.mint,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (memberCount != null) ...[
                    const SizedBox(width: 8),
                    HeaderPill(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.people_outline,
                            size: 14,
                            color: Color(0xB3FFFFFF),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '$memberCount ${memberCount == 1 ? 'Member' : 'Members'}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (messCode != null && messCode!.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        Clipboard.setData(
                          ClipboardData(text: messCode!),
                        );

                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            const SnackBar(
                              content: Text('Mess code copied'),
                            ),
                          );
                      },
                      child: HeaderPill(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              messCode!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.copy_rounded,
                              size: 14,
                              color: MessLifeColors.mint,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 16),
              if (costCard != null) costCard!,
              if (costCard == null) const SizedBox(height: 4),
            ],
          ),
        ),
      ],
    );
  }
}

class MessCostCard extends StatelessWidget {
  const MessCostCard({
    required this.bazar,
    required this.meals,
    required this.mealRate,
    required this.deposit,
    required this.net,
    super.key,
  });

  final double bazar;
  final double meals;
  final double mealRate;
  final int deposit;
  final int net;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: MessLifeColors.metricsGradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x24FFFFFF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x57051928),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: RingsOverlay(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                children: [
                  Text(
                    'MESS COST',
                    style: TextStyle(
                      color: MessLifeColors.mint,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                  Spacer(),
                  Text(
                    'THIS MONTH',
                    style: TextStyle(
                      color: Color(0x6BFFFFFF),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0x1AFFFFFF)),
            Row(
              children: [
                MetricCell(
                  label: 'BAZAR',
                  value: formatTaka(bazar.round()),
                  valueColor: const Color(0xFFFF6B6B),
                ),
                const VerticalDividerCell(),
                MetricCell(
                  label: 'MEALS',
                  value: formatMeals(meals),
                ),
                const VerticalDividerCell(),
                MetricCell(
                  label: 'MEAL RATE',
                  value: '৳${mealRate.toStringAsFixed(2)}',
                ),
              ],
            ),
            const Divider(height: 1, color: Color(0x1AFFFFFF)),
            Row(
              children: [
                MetricCell(
                  label: 'TOTAL DEPOSIT',
                  value: formatTaka(deposit),
                ),
                const VerticalDividerCell(),
                MetricCell(
                  label: 'NET BALANCE',
                  value: formatSigned(net),
                  valueColor: net >= 0
                      ? MessLifeColors.mint
                      : const Color(0xFFFF6B6B),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
