// File: lib/screens/create_mess/steps/capacity_step.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/messlife_colors.dart';

import '../create_mess_form.dart';
import '../widgets/choice_controls.dart';
import '../widgets/form_parts.dart';
import '../widgets/summary_line.dart';

/// Step 2: rooms, seats, monthly costs and meal service.
class CapacityStep extends StatelessWidget {
  const CapacityStep({super.key, required this.form, required this.showErrors});

  final CreateMessForm form;
  final bool showErrors;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        MessFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MessCardTitle(icon: Icons.meeting_room_outlined, text: 'Capacity'),
              const SizedBox(height: 10),
              StepperRow(
                title: 'Rooms',
                subtitle: 'You can name them later',
                value: form.rooms,
                onMinus: form.rooms > 1 ? form.removeRoom : null,
                onPlus: form.rooms < 50 ? form.addRoom : null,
              ),
              const Divider(height: 22, color: MessLifeColors.paleGreen),
              StepperRow(
                title: 'Total seats',
                subtitle: 'Occupied and vacant combined',
                value: form.seats,
                onMinus: form.seats > form.rooms ? form.removeSeat : null,
                onPlus: form.seats < 200 ? form.addSeat : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        MessFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MessCardTitle(
                icon: Icons.account_balance_wallet_outlined,
                text: 'Monthly costs',
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const MessFieldLabel('SEAT RENT'),
                        TextField(
                          controller: form.rentCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          onChanged: (_) => form.touch(),
                          decoration: messFieldDecoration(
                            '0',
                            prefix: '৳  ',
                            error: showErrors ? form.rentError : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const MessFieldLabel('UTILITY / HEAD'),
                        TextField(
                          controller: form.utilCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          onChanged: (_) => form.touch(),
                          decoration: messFieldDecoration(
                            '0',
                            prefix: '৳  ',
                            error: showErrors ? form.utilError : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        MessFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MessCardTitle(icon: Icons.restaurant_menu, text: 'Meal service'),
              const SizedBox(height: 4),
              const Text(
                'Choose the meals your mess normally serves.',
                style: TextStyle(
                  fontSize: 12,
                  color: MessLifeColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              for (final m in const [
                ('breakfast', 'Breakfast'),
                ('lunch', 'Lunch'),
                ('dinner', 'Dinner'),
              ]) ...[
                const Divider(height: 1, color: MessLifeColors.paleGreen),
                MealSwitch(
                  label: m.$2,
                  value: form.meals[m.$1]!,
                  onChanged: (v) => form.setMeal(m.$1, v),
                ),
              ],
              if (showErrors && form.mealError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    form.mealError!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: MessLifeColors.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}