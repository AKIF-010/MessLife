// File: lib/screens/dashboard_screen/my_cost_card.dart
import 'package:flutter/material.dart';

import '../../services/live_mess.dart';
import 'cells.dart';
import 'formatters.dart';
import 'rings.dart';
import 'theme.dart';

/// "MY COST — <month>" card on the dashboard (the signed-in member's own
/// deposit, balance, rent, utility and meal cost).
class MyCostCard extends StatelessWidget {
  const MyCostCard({required this.data, required this.me, super.key});

  final LiveMessState data;
  final LiveMember me;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final bal = me.balance;
    final balColor = bal < 0 ? MessLifeColors.danger : MessLifeColors.primary;
    const notAllocated = 'Seat not allocated yet';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: MessLifeColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x17073847),
            blurRadius: 30,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  color: MessLifeColors.primary,
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                ),
                child: SizedBox(width: 4, height: 16),
              ),
              const SizedBox(width: 8),
              Text(
                'MY COST — ${kMonthsFull[now.month - 1].toUpperCase()} ${now.year}',
                style: const TextStyle(
                  color: MessLifeColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FinanceCell(
                  label: 'MY DEPOSIT',
                  amount: formatTaka(me.paid),
                  caption: 'Paid this month',
                  background: MessLifeColors.alternateSurface,
                  amountColor: MessLifeColors.navy,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FinanceCell(
                  label: 'MY CURRENT BALANCE',
                  amount: formatSigned(bal),
                  caption: bal > 0
                      ? 'Credit available'
                      : bal < 0
                      ? 'Amount due'
                      : 'All settled',
                  background: bal < 0
                      ? MessLifeColors.dangerBackground
                      : MessLifeColors.mintTint,
                  amountColor: balColor,
                  borderColor: bal < 0
                      ? const Color(0xFFF3C2C4)
                      : MessLifeColors.mint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          CostLine(
            title: 'Seat Rent',
            subtitle: me.allocated
                ? (me.isPartialMonth
                ? 'prorated · ${(me.activeFraction * 100).round()}% of month'
                : 'fixed monthly rent')
                : notAllocated,
            amount: formatTaka(me.rent),
          ),
          const Divider(height: 1),
          CostLine(
            title: 'Utility',
            subtitle: me.allocated
                ? (me.isPartialMonth ? 'prorated per head share' : 'per head share')
                : notAllocated,
            amount: formatTaka(me.utility),
          ),
          const Divider(height: 1),
          CostLine(
            title: 'Meal Cost',
            subtitle:
            '${formatMeals(me.meals)} meals × ৳${data.mealRate.toStringAsFixed(2)}',
            amount: formatTaka(me.mealCost),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              gradient: MessLifeColors.headerGradient,
              borderRadius: BorderRadius.circular(15),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x38073847),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: RingsOverlay(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TOTAL COST THIS MONTH',
                            style: TextStyle(
                              color: Color(0xA6FFFFFF),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Rent + Utility + Meals',
                            style: TextStyle(
                              color: Color(0x8CFFFFFF),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatTaka(me.cost),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            height: 1,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
