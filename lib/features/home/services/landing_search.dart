import '../../../core/models/content.dart';
import '../../../core/utils/blocks_util.dart';
import '../../guides/services/guide_search.dart';

typedef FaqMatch = ({FaqCategory category, FaqItem item});

/// One search over everything the Guides tab leads to: all guides and all FAQ questions with their answers.
class LandingSearchIndex {
  LandingSearchIndex(this.content)
      : _guides = GuideSearchIndex(content.guides),
        _faq = [
          for (final c in content.faq)
            for (final i in c.items)
              (
                match: (category: c, item: i),
                question: i.question.toLowerCase(),
                all: '${i.question} ${c.title} ${blocksToText(i.blocks)}'.toLowerCase(),
              )
        ];

  final AppContent content;
  final GuideSearchIndex _guides;
  final List<({FaqMatch match, String question, String all})> _faq;

  List<Guide> guides(String query) => _guides.search(query);

  /// Matches in the question itself come before matches found only in an answer.
  List<FaqMatch> questions(String query) => [
        for (final e in _faq)
          if (matchesQuery(e.question, query)) e.match,
        for (final e in _faq)
          if (!matchesQuery(e.question, query) && matchesQuery(e.all, query)) e.match,
      ];
}
