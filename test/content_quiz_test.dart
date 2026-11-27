import 'dart:math';

import 'package:citizenshipnz/core/models/content.dart';
import 'package:citizenshipnz/core/services/content_repository.dart';
import 'package:citizenshipnz/core/utils/blocks_util.dart';
import 'package:citizenshipnz/core/utils/links.dart';
import 'package:citizenshipnz/features/checklist/services/checklist_state.dart';
import 'package:citizenshipnz/features/practice_test/models/quiz.dart';
import 'package:flutter_test/flutter_test.dart';

late AppContent content;

void collectLinks(List<Block> blocks, List<String> out) {
  for (final b in blocks) {
    for (final s in b.segs) {
      if (s.href != null) out.add(s.href!);
    }
    for (final i in b.items) {
      for (final s in i) {
        if (s.href != null) out.add(s.href!);
      }
    }
    collectLinks(b.blocks, out);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    content = await const ContentRepository().load();
  });

  group('bundled content', () {
    test('has the website guide set with structured bodies', () {
      final g = content.guides;
      expect(g.categories.map((c) => c.title), [
        'Before you apply: dates and eligibility',
        'By visa type',
        'By country',
        'Applying',
        'After you apply',
        'What citizenship changes',
      ]);
      expect(g.guides.length, greaterThanOrEqualTo(35));
      for (final guide in g.guides) {
        expect(guide.blocks.length, greaterThan(3), reason: guide.slug);
        expect(g.categories.any((c) => c.id == guide.category), isTrue);
      }
    });

    test('keeps lists and callouts, which carry the practical detail', () {
      final g = content.guide('count-days')!;
      expect(g.blocks.any((b) => b.type == BlockType.callout), isTrue);
      expect(
          g.blocks.any((b) => b.type == BlockType.ul || b.type == BlockType.ol),
          isTrue);
    });

    test('every link in guides, FAQ and updates resolves', () {
      final all = <String>[];
      for (final g in content.guides.guides) {
        collectLinks(g.blocks, all);
      }
      for (final c in content.faq) {
        for (final i in c.items) {
          collectLinks(i.blocks, all);
        }
      }
      for (final u in content.updates) {
        collectLinks(u.blocks, all);
      }
      expect(all.length, greaterThan(100));
      for (final href in all) {
        final t = resolveLink(href, content);
        switch (t) {
          case RouteTarget(:final path):
            expect(path.startsWith('/'), isTrue);
          case ExternalTarget(:final url):
            expect(RegExp(r'^(https?:|mailto:|tel:)').hasMatch(url), isTrue,
                reason: href);
        }
      }
    });

    test('updates carry dates, categories and official sources', () {
      expect(content.updates.length, greaterThanOrEqualTo(10));
      for (final u in content.updates) {
        expect(u.dateLabel, matches(RegExp(r'\d{4}$')));
        expect(u.sources, isNotEmpty);
      }
    });

    test('FAQ, legal and about content are present', () {
      expect(content.faq.length, greaterThanOrEqualTo(4));
      expect(content.privacy.blocks, isNotEmpty);
      expect(content.terms.blocks, isNotEmpty);
      expect(content.about.blocks, isNotEmpty);
      expect(content.links, isNotEmpty);
    });
  });

  group('link resolver', () {
    test('maps site paths to app routes', () {
      expect((resolveLink('/', content) as RouteTarget).path, '/dashboard');
      expect((resolveLink('/guides/fees/', content) as RouteTarget).path,
          '/guides/fees');
      expect((resolveLink('/citizenship-test/', content) as RouteTarget).path,
          '/test-info');
      expect(
          (resolveLink('/citizenship-test/practice/quiz/?topic=voting', content)
                  as RouteTarget)
              .path,
          '/practice');
      expect(
          (resolveLink('https://citizenshipnz.com/faq', content) as RouteTarget)
              .path,
          '/faq');
    });
    test('keeps official and unknown links external', () {
      expect(
          resolveLink('https://www.govt.nz/x', content), isA<ExternalTarget>());
      expect(
          (resolveLink('/citizenship-test/voting/', content) as ExternalTarget)
              .url,
          'https://citizenshipnz.com/citizenship-test/voting/');
      expect(resolveLink('mailto:info@citizenshipnz.com', content),
          isA<ExternalTarget>());
    });
  });

  group('block helpers', () {
    test('search, sections and external links', () {
      final g = content.guide('fees')!;
      expect(splitSections(g.blocks).length, greaterThan(1));
      expect(externalLinks(g.blocks).every((l) => l.url.startsWith('http')),
          isTrue);
      expect(matchesQuery('The good character requirement', 'good character'),
          isTrue);
      expect(matchesQuery('The good character requirement', 'fees'), isFalse);
    });
  });

  group('practice test', () {
    QuizBank bank() => content.bank;
    test('question bank is well formed', () {
      expect(bank().topics, hasLength(7));
      expect(bank().questions, hasLength(162));
      final ids = <String>{};
      for (final q in bank().questions) {
        expect(ids.add(q.id), isTrue);
        expect(q.options.length, greaterThanOrEqualTo(3));
        expect(q.options.toSet().length, q.options.length);
        expect(q.explanation.length, greaterThan(10));
        expect(bank().sources.containsKey(q.source), isTrue);
      }
    });

    test('draws 20 questions balanced across the 7 topics', () {
      final quiz = buildQuiz(bank(), rng: Random(1));
      expect(quiz, hasLength(20));
      final per = <String, int>{};
      for (final i in quiz) {
        per[i.def.topic] = (per[i.def.topic] ?? 0) + 1;
      }
      expect(per.length, 7);
      expect(per.values.toList()..sort(), [2, 3, 3, 3, 3, 3, 3]);
      expect(quiz.map((i) => i.def.id).toSet().length, 20);
    });

    test('tracks the correct answer after shuffling options', () {
      for (var seed = 1; seed <= 5; seed++) {
        for (final item in buildQuiz(bank(), rng: Random(seed))) {
          expect(item.options[item.correctIndex], item.def.options[0]);
          expect([...item.options]..sort(), [...item.def.options]..sort());
        }
      }
    });

    test('single-topic mode', () {
      final quiz = buildQuiz(bank(), topic: 'treaty', rng: Random(9));
      expect(quiz.length, inInclusiveRange(1, 20));
      expect(quiz.every((i) => i.def.topic == 'treaty'), isTrue);
    });

    List<QuizItem> answer(List<QuizItem> items, int nCorrect) => [
          for (var i = 0; i < items.length; i++)
            items[i].copyWith(
                chosen: i < nCorrect
                    ? items[i].correctIndex
                    : (items[i].correctIndex + 1) % items[i].options.length),
        ];

    test('passes at 15/20 and fails at 14/20', () {
      final base = buildQuiz(bank(), rng: Random(3));
      final pass = scoreQuiz(answer(base, 15));
      final fail = scoreQuiz(answer(base, 14));
      expect(passMarkFor(20), 15);
      expect((
        pass.correct,
        pass.incorrect,
        pass.passed,
        pass.percent,
        pass.passMark
      ), (
        15,
        5,
        true,
        75,
        15
      ));
      expect((fail.correct, fail.passed), (14, false));
    });

    test('counts unanswered as not correct and reports topics', () {
      final base = buildQuiz(bank(), rng: Random(4));
      final s = scoreQuiz(base);
      expect((s.correct, s.unanswered, s.passed), (0, 20, false));
      final all = scoreQuiz(answer(base, 20));
      expect(all.byTopic.fold<int>(0, (n, t) => n + t.total), 20);
      expect(all.byTopic.every((t) => t.correct == t.total), isTrue);
    });

    test('rounds pass marks up and formats durations', () {
      expect(passMarkFor(10), 8);
      expect(passMarkFor(22), 17);
      expect(formatDuration(0), '0:00');
      expect(formatDuration(65), '1:05');
      expect(formatDuration(600), '10:00');
    });
  });

  group('checklist model', () {
    test('has 7 sections and 21 online items', () {
      expect(content.checklist, hasLength(7));
      expect(
          overallProgress(content.checklist, ApplyMethod.online, {}).total, 21);
      expect(content.checklistTotalOnline, 21);
    });

    test('method-specific items and progress', () {
      final photo = content.checklist.firstWhere((g) => g.title == 'Photo');
      final online = photo.itemsFor(ApplyMethod.online).map((i) => i.id);
      final paper = photo.itemsFor(ApplyMethod.paper).map((i) => i.id);
      expect(online, contains('p2o'));
      expect(online, isNot(contains('p2p')));
      expect(paper, contains('p2p'));
      expect(paper, isNot(contains('p2o')));
      final p = groupProgress(photo, ApplyMethod.online, {'p1'});
      expect((p.done, p.total, p.percent), (1, 2, 50));
      final all = {
        for (final g in content.checklist)
          for (final i in g.itemsFor(ApplyMethod.online)) i.id
      };
      expect(
          overallProgress(content.checklist, ApplyMethod.online, all).percent,
          100);
    });
  });
}
