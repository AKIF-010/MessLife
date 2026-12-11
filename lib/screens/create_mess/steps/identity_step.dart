// File: lib/screens/create_mess/steps/identity_step.dart
import 'package:flutter/material.dart';

import '../../../core/messlife_colors.dart';

import '../create_mess_form.dart';
import '../widgets/choice_controls.dart';
import '../widgets/form_parts.dart';
import '../widgets/summary_line.dart';

/// Step 1: mess name and type. Area / address are filled on the map step.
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
                padding: EdgeInsets.zero,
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
      ],
    );
  }
}