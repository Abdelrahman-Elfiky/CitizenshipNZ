import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_typography.dart';
import '../../../core/models/content.dart';
import '../../../core/providers.dart';
import '../../../core/utils/blocks_util.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/accordion.dart';
import '../../../core/widgets/blocks_view.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/pages.dart';

class FaqScreen extends ConsumerStatefulWidget {
  const FaqScreen({super.key});

  @override
  ConsumerState<FaqScreen> createState() => _FaqScreenState();
}

class _FaqScreenState extends ConsumerState<FaqScreen> {
  String _query = '';
  String _cat = 'all';

  List<String> _guideRoutes(AppContent c, List<Block> blocks) {
    final out = <String>[];
    void add(List<Seg> segs) {
      for (final s in segs) {
        if (s.href == null) continue;
        final t = resolveLink(s.href!, c);
        if (t is RouteTarget &&
            t.path.startsWith('/guides/') &&
            !out.contains(t.path)) out.add(t.path);
      }
    }

    for (final b in blocks) {
      if (b.type == BlockType.p) add(b.segs);
      if (b.type == BlockType.ul || b.type == BlockType.ol) {
        b.items.forEach(add);
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(contentProvider).requireValue;
    final sections = [
      for (final cat in c.faq)
        if (_cat == 'all' || cat.id == _cat)
          (
            cat: cat,
            items: [
              for (final i in cat.items)
                if (_query.trim().isEmpty ||
                    matchesQuery(
                        '${i.question} ${blocksToText(i.blocks)}', _query))
                  i
            ]
          ),
    ].where((s) => s.items.isNotEmpty).toList();
    final total = sections.fold<int>(0, (n, s) => n + s.items.length);

    return StackPage(
      title: 'FAQ',
      children: [
        const Text(
            'The questions we hear most often, grouped by topic. Still stuck? Check the calculator or browse our guides.',
            style: AppText.body),
        SearchField(
            hint: 'Search the FAQ',
            onChanged: (v) => setState(() => _query = v)),
        ChipRow(children: [
          AppChip(
              label: 'All',
              active: _cat == 'all',
              onTap: () => setState(() => _cat = 'all')),
          for (final cat in c.faq)
            AppChip(
                label: cat.title,
                active: _cat == cat.id,
                onTap: () => setState(() => _cat = cat.id)),
        ]),
        if (total == 0)
          EmptyState(
              icon: Icons.search_off_rounded,
              title: 'No answers found',
              message:
                  'Nothing matches "$_query". Try fewer words, or browse the guides.',
              actionLabel: 'Browse guides',
              onAction: () => context.push('/guides'))
        else
          for (final s in sections)
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                  header: true, child: Text(s.cat.title, style: AppText.h2)),
              const SizedBox(height: 12),
              for (final item in s.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Accordion(
                    key: ValueKey(
                        '${s.cat.id}-${item.question}-${_query.isNotEmpty}'),
                    title: item.question,
                    initiallyOpen: _query.trim().isNotEmpty && total <= 3,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          BlocksView(item.blocks),
                          ..._related(context, c, item),
                        ]),
                  ),
                ),
            ]),
        const Text('Answers are general guidance, not legal advice.',
            style: AppText.small),
        const IndependenceNotice(compact: true),
      ],
    );
  }

  List<Widget> _related(BuildContext context, AppContent c, FaqItem item) {
    final routes = _guideRoutes(c, item.blocks).take(3).toList();
    if (routes.isEmpty) return const [];
    return [
      const SizedBox(height: 14),
      const Text('RELATED GUIDES', style: AppText.label),
      const SizedBox(height: 8),
      for (final r in routes)
        if (c.guide(r.substring('/guides/'.length)) != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppButton(
                label: c.guide(r.substring('/guides/'.length))!.title,
                kind: ButtonKind.soft,
                compact: true,
                onPressed: () => context.push(r)),
          ),
    ];
  }
}
