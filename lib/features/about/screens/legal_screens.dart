import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/models/content.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/blocks_view.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/pages.dart';
import '../../calculator/services/dates.dart';

/// Shared screen for the Privacy Policy and Terms: the website's own text, unmodified.
class _LegalPage extends StatelessWidget {
  const _LegalPage({required this.title, required this.doc, this.note});
  final String title;
  final LegalDoc doc;
  final String? note;

  @override
  Widget build(BuildContext context) => StackPage(
        title: title,
        gap: 20,
        children: [
          Semantics(header: true, child: Text(doc.title, style: AppText.h1)),
          if (doc.reviewed.isNotEmpty)
            Text('Last reviewed ${formatLong(doc.reviewed)}',
                style: AppText.small),
          if (note != null)
            Callout(
                child: Text(note!,
                    style: AppText.small
                        .copyWith(color: AppColors.body, height: 1.5))),
          BlocksView(doc.blocks),
          const Text(
              "Source: citizenshipnz.com. This is the website's text as published.",
              style: AppText.small),
        ],
      );
}

class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => _LegalPage(
        title: 'Privacy Policy',
        doc: ref.watch(contentProvider).requireValue.privacy,
        note:
            "How this app works: your profile, dates, trips and checklist progress are saved on this device. To work out your result, the app sends your resident visa date and trip dates to citizenshipnz.com, which does not store them. The policy below is the website's policy as published.",
      );
}

class TermsScreen extends ConsumerWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => _LegalPage(
      title: 'Terms and Conditions',
      doc: ref.watch(contentProvider).requireValue.terms);
}
