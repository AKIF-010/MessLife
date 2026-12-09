// File: lib/screens/create_mess/steps/routine_step.dart
import 'package:flutter/material.dart';

import '../../../core/messlife_colors.dart';
import '../../../core/formatters.dart';
import '../../../widgets/rings_overlay.dart';

import '../create_mess_form.dart';
import '../widgets/choice_controls.dart';
import '../widgets/form_parts.dart';
import '../widgets/summary_line.dart';

/// Step 3: rent due day, meal cutoff, house rules and the summary.
class RoutineStep extends StatelessWidget {
  const RoutineStep({super.key, required this.form, required this.showErrors});

  final CreateMessForm form;
  final bool showErrors;

  void _addRule(BuildContext context) {
    final error = form.addRule();
    if (error != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final area = form.areaCtrl.text.trim();
    return Column(
      children: [
        MessFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MessCardTitle(icon: Icons.schedule_rounded, text: 'Monthly routine'),
              const SizedBox(height: 14),
              const MessFieldLabel('RENT DUE DAY'),
              DropdownButtonFormField<int>(
                initialValue: form.rentDay,
                isExpanded: true,
                decoration: messFieldDecoration(''),
                items: [
                  for (var d = 1; d <= 28; d++)
                    DropdownMenuItem(
                      value: d,
                      child: Text('${ordinal(d)} of every month'),
                    ),
                ],
                onChanged: (v) => form.setRentDay(v ?? 5),
              ),
              const SizedBox(height: 14),
              const MessFieldLabel('DAILY MEAL CHANGE CUTOFF'),
              DropdownButtonFormField<String>(
                initialValue: form.cutoff,
                isExpanded: true,
                decoration: messFieldDecoration(''),
                items: [
                  for (final c in kMealCutoffs)
                    DropdownMenuItem(value: c.$2, child: Text(c.$1)),
                ],
                onChanged: (v) => form.setCutoff(v ?? '22:00'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        MessFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'House rules',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                'Set clear expectations before members join.',
                style: TextStyle(
                  fontSize: 12,
                  color: MessLifeColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: form.ruleCtrl,
                      maxLength: 80,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addRule(context),
                      decoration: messFieldDecoration('Add a rule'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Material(
                    color: MessLifeColors.primary,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _addRule(context),
                      child: const SizedBox(
                        width: 52,
                        height: 52,
                        child: Icon(Icons.add_rounded,
                            color: Colors.white, size: 24),
                      ),
                    ),
                  ),
                ],
              ),
              for (var i = 0; i < form.rules.length; i++) ...[
                const Divider(height: 1, color: MessLifeColors.paleGreen),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.check_rounded,
                          size: 18, color: MessLifeColors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          form.rules[i],
                          style: const TextStyle(
                            fontSize: 14,
                            color: MessLifeColors.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.delete_outline_rounded,
                            size: 20, color: MessLifeColors.danger),
                        onPressed: () => form.removeRule(i),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: MessLifeColors.headerGradient,
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: RingsOverlay(
            alignment: const Alignment(0.95, 0.9),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
              child: Column(
                children: [
                  const Row(
                    children: [
                      Icon(Icons.auto_awesome_outlined,
                          color: MessLifeColors.mint, size: 22),
                      SizedBox(width: 10),
                      Text(
                        'Ready to create',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SummaryLine(
                    'Mess',
                    form.nameCtrl.text.trim().isEmpty
                        ? 'Not set'
                        : form.nameCtrl.text.trim(),
                  ),
                  SummaryLine('Location', area.isEmpty ? 'Not set' : area),
                  SummaryLine(
                    'Capacity',
                    '${form.rooms} ${form.rooms == 1 ? 'room' : 'rooms'} · '
                        '${form.seats} seats',
                  ),
                  SummaryLine('Rent', '৳${commas(form.rent)} / seat'),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}