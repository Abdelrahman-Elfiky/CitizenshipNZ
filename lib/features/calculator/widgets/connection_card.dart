import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../dashboard/services/eligibility.dart';
import '../services/dates.dart';

/// Shown in place of a result when the website calculator is needed and cannot be reached (nothing saved), or while the
/// first answer is on its way. Never shows a figure.
class ConnectionRequiredCard extends ConsumerWidget {
  const ConnectionRequiredCard({super.key, this.checking = false, this.message});
  final bool checking;
  final String? message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (checking) {
      return const AppCard(
        child: Row(children: [
          SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
          SizedBox(width: 14),
          Expanded(child: Text('Checking your date with the CitizenshipNZ calculator…', style: AppText.body)),
        ]),
      );
    }
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.wifi_off_rounded, size: 28, color: AppColors.brand),
        const SizedBox(height: 10),
        const Text('Internet connection required', style: AppText.h3),
        const SizedBox(height: 6),
        Text(
            message ??
                'A new eligibility calculation needs an internet connection. Your dates are saved on this phone. Connect and try again.',
            style: AppText.small.copyWith(height: 1.5)),
        const SizedBox(height: 14),
        AppButton(label: 'Try again', icon: Icons.refresh_rounded, onPressed: () => retryCalculation(ref)),
      ]),
    );
  }
}

/// Shown above a saved result when it comes from this phone rather than a fresh calculation.
class SavedResultBanner extends ConsumerWidget {
  const SavedResultBanner({super.key, required this.savedAtIso, required this.stale});
  final String? savedAtIso;
  final bool stale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final when = savedAtIso != null && isValidIsoDate(savedAtIso!) ? formatLong(savedAtIso!) : 'earlier';
    return Callout(
      kind: CalloutKind.cream,
      title: "You're offline",
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            stale
                ? 'Showing your last saved result, calculated on $when. You have changed your dates since, so a new calculation needs an internet connection.'
                : 'Showing your last saved result, calculated on $when. Connect to the internet for a new calculation.',
            style: AppText.small.copyWith(color: AppColors.body, height: 1.5)),
        const SizedBox(height: 8),
        AppButton(label: 'Try again', kind: ButtonKind.ghost, compact: true, fullWidth: false, icon: Icons.refresh_rounded, onPressed: () => retryCalculation(ref)),
      ]),
    );
  }
}
