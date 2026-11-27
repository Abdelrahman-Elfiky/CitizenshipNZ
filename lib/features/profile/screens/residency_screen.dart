import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/immersive_date_stage.dart';
import '../../calculator/services/calculator_state.dart';

/// Edit the residency start date without repeating onboarding. Same full-screen wheel experience as onboarding.
class ResidencyScreen extends ConsumerStatefulWidget {
  const ResidencyScreen({super.key});

  @override
  ConsumerState<ResidencyScreen> createState() => _ResidencyScreenState();
}

class _ResidencyScreenState extends ConsumerState<ResidencyScreen> {
  late String _visa = ref.read(calculatorProvider).visaIso;
  bool _submitted = false;

  @override
  Widget build(BuildContext context) {
    final err = (_submitted || _visa.isNotEmpty) ? validateVisaDate(_visa) : null;
    final now = DateTime.now();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.nav,
        body: SafeArea(
          bottom: false,
          child: ImmersiveDateStage(
            leading: Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  tooltip: 'Back',
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  onPressed: () => context.pop(),
                ),
              ),
            ),
            title: 'Residency date',
            description: 'The date your resident visa was granted. Changing it recalculates your eligibility straight away.',
            value: _visa,
            initial: DateTime(now.year - 4),
            min: DateTime(minVisaYear),
            max: now,
            error: err,
            hint: 'Have a Permanent Resident Visa? Use the earlier Resident Visa date.',
            onChanged: (v) => setState(() => _visa = v),
            actions: [
              AppButton(
                label: 'Save',
                onPressed: () {
                  setState(() => _submitted = true);
                  if (validateVisaDate(_visa) != null) return;
                  ref.read(calculatorProvider.notifier).setVisa(_visa);
                  showToast(context, 'Residency date saved. Your eligibility has been recalculated.');
                  context.pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
