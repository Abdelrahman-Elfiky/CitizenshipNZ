import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: TabPage(
          kicker: 'More',
          title: 'About CitizenshipNZ',
          subtitle: 'Who we are, how to reach us, and the fine print.',
          children: [
            Reveal(
              child: Column(children: [
                ListRow(
                    icon: Icons.info_outline_rounded,
                    title: 'About',
                    subtitle: 'Why this calculator was built',
                    onTap: () => context.push('/about')),
                const SizedBox(height: 12),
                ListRow(
                    icon: Icons.mail_outline_rounded,
                    title: 'Contact',
                    subtitle: 'Feedback, questions and partnerships',
                    tone: Tone.success,
                    onTap: () => context.push('/contact')),
                const SizedBox(height: 12),
                ListRow(
                    icon: Icons.link_rounded,
                    title: 'Helpful links',
                    subtitle: 'Official government and community resources',
                    tone: Tone.warning,
                    onTap: () => context.push('/links')),
                const SizedBox(height: 12),
                ListRow(
                    icon: Icons.settings_outlined,
                    title: 'Settings',
                    subtitle: 'Saved data and app information',
                    tone: Tone.neutral,
                    onTap: () => context.push('/settings')),
              ]),
            ),
            Reveal(
              index: 1,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader('Legal'),
                    const SizedBox(height: 12),
                    ListRow(
                        icon: Icons.shield_outlined,
                        title: 'Privacy Policy',
                        onTap: () => context.push('/privacy')),
                    const SizedBox(height: 12),
                    ListRow(
                        icon: Icons.description_outlined,
                        title: 'Terms and Conditions',
                        onTap: () => context.push('/terms')),
                  ]),
            ),
            const Reveal(index: 2, child: IndependenceNotice()),
            Text('CitizenshipNZ mobile · v1.0.0',
                textAlign: TextAlign.center,
                style: AppText.small.copyWith(color: AppColors.muted)),
          ],
        ),
      );
}
