import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/providers.dart';
import '../../../core/utils/blocks_util.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/pages.dart';
import '../widgets/guide_card.dart';

class GuidesScreen extends ConsumerStatefulWidget {
  const GuidesScreen({super.key});

  @override
  ConsumerState<GuidesScreen> createState() => _GuidesScreenState();
}

class _GuidesScreenState extends ConsumerState<GuidesScreen> {
  String _query = '';
  String _cat = 'all';

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(contentProvider).requireValue.guides;
    final list = [
      for (final g in data.guides)
        if ((_cat == 'all' || g.category == _cat) &&
            (_query.trim().isEmpty ||
                matchesQuery('${g.title} ${g.desc} ${g.heading}', _query)))
          g,
    ];
    return StackPage(
      title: 'Guides',
      children: [
        SearchField(
            hint: 'Search guides',
            onChanged: (v) => setState(() => _query = v)),
        ChipRow(children: [
          AppChip(
              label: 'All',
              active: _cat == 'all',
              count: data.guides.length,
              onTap: () => setState(() => _cat = 'all')),
          for (final c in data.categories)
            AppChip(
                label: c.title,
                active: _cat == c.id,
                count: data.guides.where((g) => g.category == c.id).length,
                onTap: () => setState(() => _cat = c.id)),
        ]),
        AppCard(
          kind: CardKind.brand,
          onTap: () => context.push('/checklist'),
          semanticLabel: 'Open your citizenship document checklist',
          child: const Row(children: [
            Icon(Icons.checklist_rounded, size: 26, color: AppColors.brand),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your citizenship document checklist',
                        style: AppText.title),
                    Text('Tick off every document you need to apply.',
                        style: AppText.small),
                  ]),
            ),
          ]),
        ),
        if (list.isEmpty)
          EmptyState(
            icon: Icons.search_off_rounded,
            title: 'No guides found',
            message:
                'Nothing matches "$_query". Try a different word, or clear the filter.',
            actionLabel: 'Clear search',
            onAction: () => setState(() {
              _query = '';
              _cat = 'all';
            }),
          )
        else ...[
          Text('${list.length} guide${list.length == 1 ? '' : 's'}',
              style: AppText.small),
          for (final g in list)
            Padding(
                padding: const EdgeInsets.only(bottom: 0),
                child: GuideCard(
                    guide: g,
                    categories: data.categories,
                    onTap: () => context.push('/guides/${g.slug}'))),
        ],
      ],
    );
  }
}
