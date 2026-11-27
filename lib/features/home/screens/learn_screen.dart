import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';
import '../../guides/widgets/guide_card.dart';

/// The homepage's featured guides, in the website's order.
const _popular = [
  'four-years-eight-months',
  'overseas-absences',
  'how-to-apply',
  'fees',
  'good-character-requirement',
  'citizenship-ceremony-dates'
];

class LearnScreen extends ConsumerWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(contentProvider).requireValue;
    final faqCount = c.faq.fold<int>(0, (n, x) => n + x.items.length);
    return Scaffold(
      body: TabPage(
        kicker: 'Guides',
        title: 'Guides',
        subtitle: 'Plain-English help for every step, with links to the official source.',
        children: [
          Reveal(
            index: 0,
            child: AppCard(
              kind: CardKind.dark,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AppBadge('Coming late 2027', tone: Tone.warning),
                    const SizedBox(height: 12),
                    Text('NZ citizenship test',
                        style: AppText.h2.copyWith(color: Colors.white)),
                    const SizedBox(height: 6),
                    Text(
                        'What is confirmed, what is still to be announced, who is exempt, and how to prepare.',
                        style: AppText.small.copyWith(
                            color: AppColors.onDarkMuted, height: 1.5)),
                    const SizedBox(height: 16),
                    AppButton(
                        label: 'Read the test guide',
                        kind: ButtonKind.light,
                        icon: Icons.verified_user_outlined,
                        onPressed: () => context.push('/test-info')),
                    const SizedBox(height: 8),
                    AppButton(
                        label:
                            'Practice test (${c.bank.questions.length} sample questions)',
                        kind: ButtonKind.soft,
                        icon: Icons.school_rounded,
                        onPressed: () => context.push('/practice')),
                  ]),
            ),
          ),
          Reveal(
            index: 1,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionHeader('Explore'),
              const SizedBox(height: 12),
              GroupedList(children: [
                GroupedRow(icon: Icons.menu_book_outlined, title: 'Guides', subtitle: '${c.guides.guides.length} guides in ${c.guides.categories.length} categories', onTap: () => context.push('/guides')),
                GroupedRow(icon: Icons.help_outline_rounded, title: 'FAQ', subtitle: '$faqCount answers to common questions', onTap: () => context.push('/faq')),
                GroupedRow(icon: Icons.newspaper_outlined, title: 'Updates', subtitle: '${c.updates.length} summaries of official announcements', onTap: () => context.push('/updates')),
                GroupedRow(icon: Icons.school_outlined, title: 'Practice test', subtitle: 'Practice mode and test mode, by topic or all topics', onTap: () => context.push('/practice')),
              ]),
            ]),
          ),
          Reveal(
            index: 2,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SectionHeader('Common questions',
                  subtitle: 'The things people get wrong most often.',
                  actionLabel: 'All guides',
                  onAction: () => context.push('/guides')),
              const SizedBox(height: 12),
              for (final s in _popular)
                if (c.guide(s) != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GuideCard(
                        guide: c.guide(s)!,
                        compact: true,
                        categories: c.guides.categories,
                        onTap: () => context.push('/guides/$s')),
                  ),
            ]),
          ),
          Reveal(
            index: 3,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionHeader('Official sources'),
              const SizedBox(height: 12),
              GroupedList(children: [
                GroupedRow(icon: Icons.link_rounded, title: 'Helpful links', subtitle: 'Government and community resources', onTap: () => context.push('/links')),
              ]),
            ]),
          ),
        ],
      ),
    );
  }
}
