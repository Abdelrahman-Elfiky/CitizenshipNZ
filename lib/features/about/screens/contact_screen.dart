import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/site.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/pages.dart';
import '../../newsletter/widgets/newsletter_sheet.dart';

/// Only contact details published on citizenshipnz.com are shown.
class ContactScreen extends ConsumerWidget {
  const ContactScreen({super.key});

  Future<void> _open(BuildContext context, String url, String failMsg) async {
    final ok = await openExternal(url);
    if (!ok && context.mounted) showToast(context, failMsg);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => StackPage(
        title: 'Contact',
        children: [
          Semantics(
              header: true,
              child: const Text('Get in touch', style: AppText.h1)),
          const Text(
              "Feedback, questions and suggestions are welcome. We can't give individual legal advice, but we're always glad to hear how the site could be better.",
              style: AppText.body),
          ListRow(
              icon: Icons.mail_outline_rounded,
              title: 'Email us',
              subtitle: Site.email,
              onTap: () => _open(context, 'mailto:${Site.email}',
                  'No email app is set up. You can write to ${Site.email}.')),
          ListRow(
              icon: Icons.public_rounded,
              title: 'Visit the website',
              subtitle: 'citizenshipnz.com',
              tone: Tone.success,
              onTap: () =>
                  _open(context, Site.baseUrl, 'Could not open the browser.')),
          ListRow(
              icon: Icons.notifications_none_rounded,
              title: 'Get email updates',
              subtitle: 'Citizenship updates, checklist and newsletter',
              onTap: () => openNewsletterSheet(context, ref)),
          ListRow(
              icon: Icons.newspaper_rounded,
              title: 'Across The Ditch newsletter',
              subtitle: 'acrosstheditchnews.com',
              tone: Tone.warning,
              onTap: () => _open(
                  context, Site.newsletterUrl, 'Could not open the browser.')),
          Callout(
            title: 'Partner with us',
            child: Text(
              'If your organisation helps people become New Zealanders (licensed advisers, banks, insurers, relocation services, employers, education providers), email ${Site.email} about partnering.',
              style: AppText.small.copyWith(color: AppColors.body, height: 1.5),
            ),
          ),
          const Text(
              'CitizenshipNZ is operated by ${Site.operator}, a company registered in New Zealand.',
              style: AppText.small),
          const IndependenceNotice(),
        ],
      );
}
