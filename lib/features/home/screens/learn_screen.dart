import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/models/content.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/accordion.dart';
import '../../../core/widgets/blocks_view.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';
import '../../guides/widgets/guide_card.dart';
import '../../guides/widgets/guide_search_field.dart';
import '../services/landing_search.dart';

/// The homepage's featured guides, in the website's order.
const _popular = [
  'four-years-eight-months',
  'overseas-absences',
  'how-to-apply',
  'fees',
  'good-character-requirement',
  'citizenship-ceremony-dates'
];

const landingSearchHint = 'Search guides and questions';

class LearnScreen extends ConsumerStatefulWidget {
  const LearnScreen({super.key});

  @override
  ConsumerState<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends ConsumerState<LearnScreen> {
  final _search = TextEditingController();
  final _focus = FocusNode();
  LandingSearchIndex? _index;
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _setQuery(String v) => setState(() => _query = v);

  void _reset() {
    _search.clear();
    _focus.unfocus();
    _setQuery('');
  }

  /// Matching guides and questions, or the empty state. Questions open in place, as they do on the FAQ screen.
  Widget _results(AppContent c) {
    if (!identical(_index?.content, c)) _index = LandingSearchIndex(c);
    final guides = _index!.guides(_query);
    final questions = _index!.questions(_query);
    final Widget child = guides.isEmpty && questions.isEmpty
        ? EmptyState(
            key: const ValueKey('none'),
            icon: Icons.search_off_rounded,
            title: 'No results found',
            message: 'Nothing matches "${_query.trim()}". Try fewer letters or a different word.',
            actionLabel: 'Clear search',
            onAction: _reset,
          )
        : Column(
            key: ValueKey([for (final g in guides) g.slug, for (final q in questions) q.item.question].join('|')),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (guides.isNotEmpty) ...[
                SectionHeader('Guides', subtitle: '${guides.length} result${guides.length == 1 ? '' : 's'}'),
                for (final g in guides)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: GuideCard(
                        guide: g,
                        compact: true,
                        categories: c.guides.categories,
                        onTap: () {
                          _focus.unfocus();
                          context.push('/guides/${g.slug}');
                        }),
                  ),
              ],
              if (questions.isNotEmpty) ...[
                if (guides.isNotEmpty) const SizedBox(height: AppSpace.xl),
                SectionHeader('Common questions',
                    subtitle: '${questions.length} result${questions.length == 1 ? '' : 's'}'),
                for (final q in questions)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Accordion(
                      key: ValueKey('${q.category.id}-${q.item.question}'),
                      title: q.item.question,
                      child: BlocksView(q.item.blocks),
                    ),
                  ),
              ],
            ],
          );
    return AnimatedSwitcher(
      duration: reduceMotion(context) ? Duration.zero : AppMotion.base,
      switchInCurve: AppMotion.enter,
      layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(contentProvider).requireValue;
    final faqCount = c.faq.fold<int>(0, (n, x) => n + x.items.length);
    return Scaffold(
      body: TabPage(
        kicker: 'Guides',
        title: 'Guides',
        subtitle: 'Plain-English help for every step, with links to the official source.',
        children: [
          GuideSearchField(
              controller: _search,
              focusNode: _focus,
              onChanged: _setQuery,
              typewriter: true,
              label: landingSearchHint),
          if (_query.trim().isNotEmpty)
            _results(c)
          else ...[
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
        ],
      ),
    );
  }
}
