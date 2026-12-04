import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/models/content.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';
import '../services/guide_search.dart';
import '../widgets/guide_card.dart';
import '../widgets/guide_search_field.dart';

class GuidesScreen extends ConsumerStatefulWidget {
  const GuidesScreen({super.key});

  @override
  ConsumerState<GuidesScreen> createState() => _GuidesScreenState();
}

class _GuidesScreenState extends ConsumerState<GuidesScreen> {
  String _query = '';
  String _cat = 'all';
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  GuideSearchIndex? _index;

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _setQuery(String v) => setState(() => _query = v);

  void _open(Guide g) {
    _searchFocus.unfocus(); // so the keyboard does not reappear on the way back
    context.push('/guides/${g.slug}');
  }

  /// Selects a category and brings its chip to the middle of the row, so the selection is always in view.
  void _select(String id, BuildContext chip) {
    setState(() => _cat = id);
    final box = chip.findRenderObject();
    if (box == null) return;
    // only the chip row scrolls; the page stays where it is
    Scrollable.of(chip).position.ensureVisible(box,
        alignment: 0.5,
        duration: reduceMotion(context) ? Duration.zero : AppMotion.base,
        curve: AppMotion.emphasized);
  }

  /// The matching guides (or the empty state), cross-fading when the set of matches changes.
  Widget _results(GuidesData data, List<Guide> list) {
    final Widget child = list.isEmpty
        ? EmptyState(
            key: const ValueKey('none'),
            icon: Icons.search_off_rounded,
            title: 'No guides found',
            message: 'Nothing matches "${_query.trim()}"${_cat == 'all' ? '' : ' in this category'}. '
                'Try a different word, or clear the filter.',
            actionLabel: 'Clear search',
            onAction: () {
              _search.clear();
              setState(() {
                _query = '';
                _cat = 'all';
              });
            },
          )
        : Column(
            key: ValueKey(list.map((g) => g.slug).join(',')),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                  liveRegion: true,
                  child: Text('${list.length} guide${list.length == 1 ? '' : 's'}', style: AppText.small)),
              for (final g in list)
                Padding(
                    padding: const EdgeInsets.only(top: AppSpace.lg),
                    child: GuideCard(guide: g, categories: data.categories, onTap: () => _open(g))),
            ],
          );
    return AnimatedSwitcher(
      duration: reduceMotion(context) ? Duration.zero : AppMotion.base,
      switchInCurve: AppMotion.enter,
      // the outgoing list is removed at once, so old and new cards never overlap or take taps
      layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(contentProvider).requireValue.guides;
    if (!identical(_index?.data, data)) _index = GuideSearchIndex(data);
    final list = _index!.search(_query, category: _cat == 'all' ? null : _cat);
    final selected = data.categories.where((c) => c.id == _cat).firstOrNull;
    final checklist = AppCard(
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
        );
    // When browsing one category or searching, the results come first; the checklist card follows them.
    final focused = selected != null || _query.trim().isNotEmpty;
    return StackPage(
      title: 'Guides',
      children: [
        GuideSearchField(controller: _search, focusNode: _searchFocus, onChanged: _setQuery),
        ChipRow(children: [
          Builder(
              builder: (chip) => AppChip(
                  label: 'All',
                  active: _cat == 'all',
                  count: data.guides.length,
                  onTap: () => _select('all', chip))),
          for (final c in data.categories)
            Builder(
                builder: (chip) => AppChip(
                    label: c.title,
                    active: _cat == c.id,
                    count: data.guides.where((g) => g.category == c.id).length,
                    onTap: () => _select(c.id, chip))),
        ]),
        if (!focused) checklist,
        if (selected != null) SectionHeader(selected.title),
        _results(data, list),
        if (focused) checklist,
      ],
    );
  }
}
