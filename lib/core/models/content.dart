/// Typed models for the bundled citizenshipnz.com content (assets/data/*.json).
library;

class Seg {
  const Seg(this.text, {this.bold = false, this.href});
  final String text;
  final bool bold;
  final String? href;
  factory Seg.fromJson(Map<String, dynamic> j) =>
      Seg(j['t'] as String, bold: j['b'] == 1, href: j['h'] as String?);
}

List<Seg> _segs(dynamic v) =>
    [for (final s in (v as List)) Seg.fromJson(s as Map<String, dynamic>)];

enum BlockType { h2, h3, p, quote, ul, ol, table, callout }

class Block {
  const Block({
    required this.type,
    this.text = '',
    this.segs = const [],
    this.items = const [],
    this.rows = const [],
    this.title = '',
    this.blocks = const [],
  });
  final BlockType type;
  final String text;
  final List<Seg> segs;
  final List<List<Seg>> items;
  final List<List<String>> rows;
  final String title;
  final List<Block> blocks;

  factory Block.fromJson(Map<String, dynamic> j) {
    switch (j['type'] as String) {
      case 'h2':
        return Block(type: BlockType.h2, text: j['text'] as String);
      case 'h3':
        return Block(type: BlockType.h3, text: j['text'] as String);
      case 'quote':
        return Block(type: BlockType.quote, segs: _segs(j['segs']));
      case 'ul':
      case 'ol':
        return Block(
          type: j['type'] == 'ol' ? BlockType.ol : BlockType.ul,
          items: [for (final i in (j['items'] as List)) _segs(i)],
        );
      case 'table':
        return Block(type: BlockType.table, rows: [
          for (final r in (j['rows'] as List))
            [for (final c in (r as List)) c as String]
        ]);
      case 'callout':
        return Block(
            type: BlockType.callout,
            title: (j['title'] as String?) ?? '',
            blocks: parseBlocks(j['blocks']));
      default:
        return Block(type: BlockType.p, segs: _segs(j['segs']));
    }
  }
}

List<Block> parseBlocks(dynamic v) =>
    [for (final b in (v as List)) Block.fromJson(b as Map<String, dynamic>)];

class GuideCategory {
  const GuideCategory(this.id, this.title);
  final String id;
  final String title;
}

class Guide {
  const Guide({
    required this.slug,
    required this.category,
    required this.title,
    required this.heading,
    required this.desc,
    required this.reviewed,
    required this.readMinutes,
    required this.blocks,
  });
  final String slug;
  final String category;
  final String title;
  final String heading;
  final String desc;
  final String? reviewed;
  final int readMinutes;
  final List<Block> blocks;
}

class GuidesData {
  const GuidesData(this.categories, this.guides);
  final List<GuideCategory> categories;
  final List<Guide> guides;
}

class UpdateSource {
  const UpdateSource(this.label, this.url);
  final String label;
  final String url;
}

class UpdateItem {
  const UpdateItem({
    required this.slug,
    required this.title,
    required this.category,
    required this.dateLabel,
    required this.summary,
    required this.source,
    required this.sources,
    required this.blocks,
  });
  final String slug;
  final String title;
  final String category;
  final String dateLabel;
  final String summary;
  final String source;
  final List<UpdateSource> sources;
  final List<Block> blocks;
}

class FaqItem {
  const FaqItem(this.question, this.blocks);
  final String question;
  final List<Block> blocks;
}

class FaqCategory {
  const FaqCategory(this.id, this.title, this.items);
  final String id;
  final String title;
  final List<FaqItem> items;
}

enum ApplyMethod { online, paper }

class ChecklistItem {
  const ChecklistItem(
      {required this.id, required this.title, this.note, this.variant});
  final String id;
  final String title;
  final String? note;
  final ApplyMethod? variant;
}

class ChecklistGroup {
  const ChecklistGroup(
      {required this.id,
      required this.title,
      required this.optional,
      this.badge,
      required this.items});
  final String id;
  final String title;
  final bool optional;
  final String? badge;
  final List<ChecklistItem> items;

  List<ChecklistItem> itemsFor(ApplyMethod m) => [
        for (final i in items)
          if (i.variant == null || i.variant == m) i
      ];
}

class LegalDoc {
  const LegalDoc(this.title, this.reviewed, this.blocks);
  final String title;
  final String reviewed;
  final List<Block> blocks;
}

class HelpfulLink {
  const HelpfulLink(this.title, this.url, this.desc);
  final String title;
  final String url;
  final String desc;
}

class HelpfulLinkGroup {
  const HelpfulLinkGroup(this.title, this.links);
  final String title;
  final List<HelpfulLink> links;
}

class QuizTopic {
  const QuizTopic(this.id, this.name);
  final String id;
  final String name;
}

class QuizSource {
  const QuizSource(this.name, this.url);
  final String name;
  final String url;
}

class QuizQuestionDef {
  const QuizQuestionDef({
    required this.id,
    required this.topic,
    required this.source,
    required this.question,
    required this.options,
    required this.explanation,
  });
  final String id;
  final String topic;
  final String source;
  final String question;

  /// The correct answer is options[0] in the stored data; shuffled when a quiz is built.
  final List<String> options;
  final String explanation;
}

class QuizBank {
  const QuizBank(this.topics, this.sources, this.questions);
  final List<QuizTopic> topics;
  final Map<String, QuizSource> sources;
  final List<QuizQuestionDef> questions;
}

class SimpleDoc {
  const SimpleDoc(this.title, this.reviewed, this.blocks);
  final String title;
  final String? reviewed;
  final List<Block> blocks;
}

/// Everything bundled in the app.
class AppContent {
  const AppContent({
    required this.guides,
    required this.test,
    required this.updates,
    required this.faq,
    required this.checklist,
    required this.privacy,
    required this.terms,
    required this.about,
    required this.links,
    required this.bank,
  });
  final GuidesData guides;
  final SimpleDoc test;
  final List<UpdateItem> updates;
  final List<FaqCategory> faq;
  final List<ChecklistGroup> checklist;
  final LegalDoc privacy;
  final LegalDoc terms;
  final SimpleDoc about;
  final List<HelpfulLinkGroup> links;
  final QuizBank bank;

  Guide? guide(String slug) {
    for (final g in guides.guides) {
      if (g.slug == slug) return g;
    }
    return null;
  }

  UpdateItem? update(String slug) {
    for (final u in updates) {
      if (u.slug == slug) return u;
    }
    return null;
  }

  int get checklistTotalOnline =>
      checklist.fold(0, (n, g) => n + g.itemsFor(ApplyMethod.online).length);
}
