// File: lib/screens/dashboard_screen/member_stats.dart
import 'package:flutter/material.dart';

import 'formatters.dart';
import 'models.dart';
import 'rings.dart';
import 'theme.dart';

class MemberStatsCard extends StatelessWidget {
  const MemberStatsCard({
    required this.members,
    this.onViewReport,
    super.key,
  });

  final List<MemberStat> members;
  final VoidCallback? onViewReport;

  @override
  Widget build(BuildContext context) {
    return Container(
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
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: MessLifeColors.headerGradient,
            ),
            child: RingsOverlay(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'THIS MONTH',
                            style: TextStyle(
                              color: Color(0x8CFFFFFF),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Member Meal Stats',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _MemberCountChip(count: members.length),
                  ],
                ),
              ),
            ),
          ),
          const MemberTableHeader(),
          for (var i = 0; i < members.length; i++)
            MemberTableRow(members[i], tinted: i.isOdd),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: GestureDetector(
              onTap: onViewReport,
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: MessLifeColors.mintTint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: MessLifeColors.border),
                ),
                child: const Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MEMBER FINANCES',
                            style: TextStyle(
                              color: MessLifeColors.textSecondary,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                          SizedBox(height: 1),
                          Text(
                            'View complete monthly report',
                            style: TextStyle(
                              color: MessLifeColors.primary,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: MessLifeColors.primary,
                      child: Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: Colors.white,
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

class _MemberCountChip extends StatelessWidget {
  const _MemberCountChip({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: const Color(0x24FFFFFF)),
      ),
      child: Text(
        '$count ${count == 1 ? 'member' : 'members'}',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class TableHeading extends StatelessWidget {
  const TableHeading(this.text, {this.right = false, super.key});

  final String text;
  final bool right;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: right ? TextAlign.right : TextAlign.left,
      style: const TextStyle(
        color: MessLifeColors.textSecondary,
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
      ),
    );
  }
}

class RightCell extends StatelessWidget {
  const RightCell(
      this.text, {
        this.color,
        this.weight = FontWeight.w700,
        super.key,
      });

  final String text;
  final Color? color;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.right,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: color ?? MessLifeColors.textPrimary,
        fontSize: 12,
        fontWeight: weight,
      ),
    );
  }
}

class MemberTableHeader extends StatelessWidget {
  const MemberTableHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: MessLifeColors.paleGreen,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(flex: 2, child: TableHeading('NAME')),
            Expanded(child: TableHeading('MEALS', right: true)),
            Expanded(child: TableHeading('COST', right: true)),
            Expanded(child: TableHeading('PAID', right: true)),
            Expanded(child: TableHeading('BAL', right: true)),
          ],
        ),
      ),
    );
  }
}

class MemberTableRow extends StatelessWidget {
  const MemberTableRow(this.member, {this.tinted = false, super.key});

  final MemberStat member;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final positive = member.balance >= 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: BoxDecoration(
        color: member.isCurrentUser
            ? MessLifeColors.mintTint
            : tinted
            ? MessLifeColors.alternateSurface
            : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: MessLifeColors.border.withValues(alpha: 0.6),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: member.isCurrentUser
                        ? MessLifeColors.primary
                        : positive
                        ? MessLifeColors.mintTint
                        : MessLifeColors.dangerBackground,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    member.name.isEmpty
                        ? '?'
                        : member.name.characters.first.toUpperCase(),
                    style: TextStyle(
                      color: member.isCurrentUser
                          ? Colors.white
                          : positive
                          ? MessLifeColors.primary
                          : MessLifeColors.danger,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: member.name,
                      style: TextStyle(
                        color: MessLifeColors.textPrimary,
                        fontSize: 13,
                        fontWeight: member.isCurrentUser
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                      children: [
                        if (member.isCurrentUser)
                          const TextSpan(
                            text: ' · YOU',
                            style: TextStyle(
                              color: MessLifeColors.textSecondary,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: RightCell(member.mealsText, weight: FontWeight.w500),
          ),
          Expanded(child: RightCell(formatTaka(member.cost))),
          Expanded(
            child: RightCell(
              formatTaka(member.paid),
              color: MessLifeColors.primary,
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: positive
                      ? MessLifeColors.successBackground
                      : MessLifeColors.dangerBackground,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    member.balance == 0
                        ? formatTaka(0)
                        : '${positive ? '+' : '−'}${formatTaka(member.balance)}',
                    style: TextStyle(
                      color: positive
                          ? MessLifeColors.success
                          : MessLifeColors.danger,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
