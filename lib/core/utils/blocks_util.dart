import '../models/content.dart';

String _segText(List<Seg> s) => s.map((x) => x.text).join();

/// Plain text of a block list, used for search.
String blocksToText(List<Block> blocks) {
  final parts = <String>[];
  void walk(List<Block> bs) {
    for (final b in bs) {
      switch (b.type) {
        case BlockType.h2:
        case BlockType.h3:
          parts.add(b.text);
        case BlockType.p:
        case BlockType.quote:
          parts.add(_segText(b.segs));
        case BlockType.ul:
        case BlockType.ol:
          for (final i in b.items) {
            parts.add(_segText(i));
          }
        case BlockType.table:
          for (final r in b.rows) {
            parts.add(r.join(' '));
          }
        case BlockType.callout:
          parts.add(b.title);
          walk(b.blocks);
      }
    }
  }

  walk(blocks);
  return parts.join(' ');
}

/// All unique external links in a content tree, in reading order.
List<({String label, String url})> externalLinks(List<Block> blocks) {
  final out = <({String label, String url})>[];
  void add(List<Seg> segs) {
    for (final s in segs) {
      final h = s.href;
      if (h != null &&
          RegExp(r'^https?://', caseSensitive: false).hasMatch(h) &&
          !h.contains('citizenshipnz.com') &&
          !out.any((o) => o.url == h)) {
        out.add((label: s.text.trim(), url: h));
      }
    }
  }

  void walk(List<Block> bs) {
    for (final b in bs) {
      if (b.type == BlockType.p || b.type == BlockType.quote) add(b.segs);
      if (b.type == BlockType.ul || b.type == BlockType.ol) {
        b.items.forEach(add);
      }
      if (b.type == BlockType.callout) walk(b.blocks);
    }
  }

  walk(blocks);
  return out;
}

/// Splits an article at each h2 (rendered as expandable sections).
List<({String? title, List<Block> blocks})> splitSections(List<Block> blocks) {
  final out = <({String? title, List<Block> blocks})>[];
  String? title;
  var cur = <Block>[];
  var started = false;
  for (final b in blocks) {
    if (b.type == BlockType.h2) {
      if (started || cur.isNotEmpty) out.add((title: title, blocks: cur));
      title = b.text;
      cur = [];
      started = true;
    } else {
      cur.add(b);
    }
  }
  if (started || cur.isNotEmpty) out.add((title: title, blocks: cur));
  return out;
}

bool matchesQuery(String haystack, String query) {
  final terms =
      query.toLowerCase().split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
  final h = haystack.toLowerCase();
  return terms.every(h.contains);
}
