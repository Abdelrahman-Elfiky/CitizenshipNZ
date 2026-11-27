import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/services.dart';

import '../models/content.dart';

/// Loads the bundled content. The CitizenshipNZ site exposes no public API, so this reads local JSON
/// generated from the website (see docs/BACKEND.md). A future API/CMS can replace [load] without UI changes.
class ContentRepository {
  const ContentRepository({AssetBundle? bundle}) : _bundle = bundle;
  final AssetBundle? _bundle;

  static const _names = ['guides', 'citizenshipTest', 'updates', 'faq', 'checklist', 'legal', 'about', 'helpfulLinks', 'questions'];

  /// Reads the bundled JSON on the UI isolate (asset access needs it), then decodes it and builds the content graph on
  /// a short-lived worker isolate: about 650 KB of JSON is real CPU work and would otherwise land on the splash
  /// animation's frames. The finished graph is handed back without copying.
  Future<AppContent> load() async {
    final bundle = _bundle ?? rootBundle;
    final raws = await Future.wait([for (final n in _names) bundle.loadString('assets/data/$n.json')]);
    return Isolate.run(() => const ContentRepository()._build(raws));
  }

  AppContent _build(List<String> raws) {
    final r = [for (final raw in raws) jsonDecode(raw)];
    return AppContent(
      guides: _guides(r[0] as Map<String, dynamic>),
      test: _doc(r[1] as Map<String, dynamic>),
      updates: _updates(r[2] as List),
      faq: _faq(r[3] as List),
      checklist: _checklist(r[4] as Map<String, dynamic>),
      privacy: _legal(
          (r[5] as Map<String, dynamic>)['privacy'] as Map<String, dynamic>),
      terms: _legal(
          (r[5] as Map<String, dynamic>)['terms'] as Map<String, dynamic>),
      about: _doc(r[6] as Map<String, dynamic>),
      links: _links(r[7] as List),
      bank: _bank(r[8] as Map<String, dynamic>),
    );
  }

  GuidesData _guides(Map<String, dynamic> j) => GuidesData(
        [
          for (final c in (j['categories'] as List))
            GuideCategory(c['id'] as String, c['title'] as String)
        ],
        [
          for (final g in (j['guides'] as List))
            Guide(
              slug: g['slug'] as String,
              category: g['category'] as String,
              title: g['title'] as String,
              heading: (g['heading'] as String?) ?? (g['title'] as String),
              desc: (g['desc'] as String?) ?? '',
              reviewed: g['reviewed'] as String?,
              readMinutes: g['readMinutes'] as int,
              blocks: parseBlocks(g['blocks']),
            ),
        ],
      );

  SimpleDoc _doc(Map<String, dynamic> j) => SimpleDoc(
      j['title'] as String, j['reviewed'] as String?, parseBlocks(j['blocks']));

  LegalDoc _legal(Map<String, dynamic> j) => LegalDoc(j['title'] as String,
      (j['reviewed'] as String?) ?? '', parseBlocks(j['blocks']));

  List<UpdateItem> _updates(List l) => [
        for (final u in l)
          UpdateItem(
            slug: u['slug'] as String,
            title: u['title'] as String,
            category: u['category'] as String,
            dateLabel: u['dateLabel'] as String,
            summary: u['summary'] as String,
            source: u['source'] as String,
            sources: [
              for (final s in (u['sources'] as List))
                UpdateSource(s['label'] as String, s['url'] as String)
            ],
            blocks: parseBlocks(u['blocks']),
          ),
      ];

  List<FaqCategory> _faq(List l) => [
        for (final c in l)
          FaqCategory(c['id'] as String, c['title'] as String, [
            for (final i in (c['items'] as List))
              FaqItem(i['q'] as String, parseBlocks(i['blocks'])),
          ]),
      ];

  List<ChecklistGroup> _checklist(Map<String, dynamic> j) => [
        for (final g in (j['groups'] as List))
          ChecklistGroup(
            id: g['id'].toString(),
            title: g['title'] as String,
            optional: g['optional'] as bool,
            badge: g['badge'] as String?,
            items: [
              for (final i in (g['items'] as List))
                ChecklistItem(
                  id: i['id'] as String,
                  title: i['title'] as String,
                  note: i['note'] as String?,
                  variant: i['variant'] == 'online'
                      ? ApplyMethod.online
                      : (i['variant'] == 'paper' ? ApplyMethod.paper : null),
                ),
            ],
          ),
      ];

  List<HelpfulLinkGroup> _links(List l) => [
        for (final g in l)
          HelpfulLinkGroup(g['title'] as String, [
            for (final k in (g['links'] as List))
              HelpfulLink(k['title'] as String, k['url'] as String,
                  (k['desc'] as String?) ?? ''),
          ]),
      ];

  QuizBank _bank(Map<String, dynamic> j) => QuizBank(
        [
          for (final t in (j['topics'] as List))
            QuizTopic(t['id'] as String, t['name'] as String)
        ],
        {
          for (final e in (j['sources'] as Map<String, dynamic>).entries)
            e.key:
                QuizSource(e.value['name'] as String, e.value['url'] as String),
        },
        [
          for (final q in (j['questions'] as List))
            QuizQuestionDef(
              id: q['id'] as String,
              topic: q['topic'] as String,
              source: q['source'] as String,
              question: q['question'] as String,
              options: [for (final o in (q['options'] as List)) o as String],
              explanation: q['explanation'] as String,
            ),
        ],
      );
}
