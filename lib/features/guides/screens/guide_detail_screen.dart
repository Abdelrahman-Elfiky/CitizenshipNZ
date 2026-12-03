import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/providers.dart';
import '../../../core/utils/blocks_util.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/blocks_view.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/pages.dart';
import '../../calculator/services/dates.dart';
import '../widgets/guide_card.dart';
import '../widgets/guide_intro.dart';
import '../../../core/models/content.dart';

/// The single reusable guide template: every article is structured data rendered by [BlocksView].
class GuideDetailScreen extends ConsumerWidget {
  const GuideDetailScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(contentProvider).requireValue;
    final guide = c.guide(slug);
    if (guide == null) {
      return StackPage(title: 'Guide not found', children: [
        EmptyState(
            icon: Icons.help_outline_rounded,
            title: 'Guide not found',
            message: 'This guide is not available in the app.',
            actionLabel: 'Browse guides',
            onAction: () => context.go('/learn')),
      ]);
    }
    final cat =
        c.guides.categories.where((x) => x.id == guide.category).firstOrNull;
    final same = c.guides.guides
        .where((g) => g.slug != guide.slug && g.category == guide.category);
    final others = c.guides.guides
        .where((g) => g.slug != guide.slug && g.category != guide.category);
    final related = [...same, ...others].take(3).toList();
    final sources = externalLinks(guide.blocks).take(8).toList();

    final opening = guide.blocks.isNotEmpty && guide.blocks.first.type == BlockType.p ? guide.blocks.first : null;

    return StackPage(
      title: cat?.title ?? 'Guide',
      gap: 20,
      children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (cat != null) AppBadge(cat.title),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.schedule_rounded,
                      size: 14, color: AppColors.muted),
                  const SizedBox(width: 4),
                  Text('${guide.readMinutes} min read', style: AppText.small),
                ]),
              ]),
          const SizedBox(height: 12),
          GuideIntro(key: ValueKey(guide.slug), id: guide.slug, heading: guide.heading, opening: opening),
          if (guide.reviewed != null)
            Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Last reviewed ${formatLong(guide.reviewed!)}',
                    style: AppText.small)),
        ]),
        BlocksView(opening == null ? guide.blocks : guide.blocks.sublist(1)),
        if (sources.isNotEmpty)
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionHeader('Official and external links'),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final s in sources)
                      AppButton(
                        label: s.label.length > 70
                            ? '${s.label.substring(0, 68)}...'
                            : s.label,
                        kind: ButtonKind.ghost,
                        compact: true,
                        icon: Icons.open_in_new_rounded,
                        onPressed: () => openExternal(s.url),
                      ),
                  ]),
            ),
          ]),
        AppCard(
          kind: CardKind.brand,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Check your own date', style: AppText.title),
            const SizedBox(height: 4),
            Text(
                'None of this replaces your own numbers. Your dashboard works out your earliest date from your own residency date and trips.',
                style: AppText.small.copyWith(color: AppColors.body)),
            const SizedBox(height: 12),
            AppButton(
                label: 'See my dashboard',
                onPressed: () => context.go('/dashboard')),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionHeader('Related guides'),
          const SizedBox(height: 12),
          for (final g in related)
            Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GuideCard(
                    guide: g,
                    compact: true,
                    categories: c.guides.categories,
                    onTap: () => context.push('/guides/${g.slug}'))),
        ]),
        const IndependenceNotice(compact: true),
      ],
    );
  }
}
