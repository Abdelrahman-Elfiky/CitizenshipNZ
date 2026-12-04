import '../../../core/models/content.dart';
import '../../../core/utils/blocks_util.dart';

/// Searches everything a guide says, entirely on the device. Each guide's text is gathered once, not on every keystroke.
class GuideSearchIndex {
  GuideSearchIndex(this.data)
      : _entries = [
          for (final g in data.guides)
            (
              guide: g,
              summary: '${g.title} ${g.heading} ${g.desc} ${_category(data, g)}'.toLowerCase(),
              body: blocksToText(g.blocks).toLowerCase(),
            )
        ];

  final GuidesData data;
  final List<({Guide guide, String summary, String body})> _entries;

  static String _category(GuidesData data, Guide g) =>
      data.categories.where((c) => c.id == g.category).firstOrNull?.title ?? '';

  /// Guides containing every word of [query] (any case, parts of words count), optionally within one category.
  /// Those matching in their title or summary come first; otherwise the original order is kept.
  List<Guide> search(String query, {String? category}) {
    final top = <Guide>[], rest = <Guide>[];
    for (final e in _entries) {
      if (category != null && e.guide.category != category) continue;
      if (query.trim().isEmpty || matchesQuery(e.summary, query)) {
        top.add(e.guide);
      } else if (matchesQuery('${e.summary} ${e.body}', query)) {
        rest.add(e.guide);
      }
    }
    return [...top, ...rest];
  }
}
