// File: lib/screens/create_mess/steps/identity_step.dart
import 'package:flutter/material.dart';

import '../../../core/messlife_colors.dart';

import '../create_mess_form.dart';
import '../widgets/choice_controls.dart';
import '../widgets/form_parts.dart';
import '../widgets/summary_line.dart';

/// Step 1: mess name, type, area and address.
class IdentityStep extends StatelessWidget {
  const IdentityStep({super.key, required this.form, required this.showErrors});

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
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: MessLifeColors.mintTint,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(Icons.apartment_rounded,
                        color: MessLifeColors.primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mess identity',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: MessLifeColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Members will see these details.',
                          style: TextStyle(
                            fontSize: 12,
                            color: MessLifeColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const MessFieldLabel('MESS NAME'),
              TextField(
                controller: form.nameCtrl,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 40,
                onChanged: (_) => form.touch(),
                decoration: messFieldDecoration(
                  'e.g. Shapla Bachelor Mess',
                  error: showErrors ? form.nameError : null,
                ),
              ),
              const SizedBox(height: 12),
              const MessFieldLabel('MESS TYPE'),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 3.2,
                children: [
                  for (final t in kMessTypes)
                    MessTypeTile(
                      emoji: t.$2,
                      label: t.$3,
                      selected: form.type == t.$1,
                      onTap: () => form.setType(t.$1),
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
              const Row(
                children: [
                  Icon(Icons.location_on_outlined,
                      color: MessLifeColors.primary, size: 22),
                  SizedBox(width: 8),
                  Text(
                    'Location',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: MessLifeColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const MessFieldLabel('AREA'),
              TextField(
                controller: form.areaCtrl,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 60,
                decoration: messFieldDecoration('e.g. Mirpur-10, Dhaka'),
              ),
              const SizedBox(height: 12),
              const MessFieldLabel('FULL ADDRESS'),
              TextField(
                controller: form.addressCtrl,
                minLines: 3,
                maxLines: 4,
                maxLength: 160,
                textCapitalization: TextCapitalization.sentences,
                decoration: messFieldDecoration(
                  'House, road, floor and a nearby landmark',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}