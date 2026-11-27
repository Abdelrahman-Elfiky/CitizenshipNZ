import 'dart:math';

import '../../../core/models/content.dart';

enum QuizMode { practice, test }

const int fullTestQuestions = 20;
const double passFraction = 0.75;

int passMarkFor(int n) => (n * passFraction).ceil();

const topicShortNames = {
  'bora': 'Bill of Rights',
  'human': 'Human rights',
  'voting': 'Voting',
  'gov': 'Government',
  'treaty': 'Te Tiriti',
  'crime': 'Criminal offences',
  'travel': 'Passport and travel',
};

class QuizItem {
  const QuizItem({
    required this.def,
    required this.options,
    required this.correctIndex,
    this.chosen,
    this.flagged = false,
    this.checked = false,
  });
  final QuizQuestionDef def;
  final List<String> options;
  final int correctIndex;
  final int? chosen;
  final bool flagged;

  /// Practice mode: the answer has been checked and feedback is showing.
  final bool checked;

  bool get isCorrect => chosen != null && chosen == correctIndex;

  QuizItem copyWith({int? chosen, bool? flagged, bool? checked}) => QuizItem(
        def: def,
        options: options,
        correctIndex: correctIndex,
        chosen: chosen ?? this.chosen,
        flagged: flagged ?? this.flagged,
        checked: checked ?? this.checked,
      );
}

List<T> shuffled<T>(List<T> input, Random rng) {
  final a = [...input];
  for (var i = a.length - 1; i > 0; i--) {
    final j = rng.nextInt(i + 1);
    final t = a[i];
    a[i] = a[j];
    a[j] = t;
  }
  return a;
}

QuizItem _toItem(QuizQuestionDef def, Random rng) {
  final order = shuffled([for (var i = 0; i < def.options.length; i++) i], rng);
  return QuizItem(
      def: def,
      options: [for (final i in order) def.options[i]],
      correctIndex: order.indexOf(0));
}

/// Full test: balanced draw (equal share per topic, remainder to random topics). Topic mode: up to [count] from one topic.
List<QuizItem> buildQuiz(QuizBank bank,
    {String? topic, int count = fullTestQuestions, Random? rng}) {
  final r = rng ?? Random();
  List<QuizQuestionDef> picked;
  if (topic != null) {
    picked = shuffled(bank.questions.where((q) => q.topic == topic).toList(), r)
        .take(count)
        .toList();
  } else {
    final per = count ~/ bank.topics.length;
    final extra = count - per * bank.topics.length;
    picked = [];
    final order = shuffled([for (final t in bank.topics) t.id], r);
    for (var n = 0; n < order.length; n++) {
      final need = per + (n < extra ? 1 : 0);
      picked.addAll(
          shuffled(bank.questions.where((q) => q.topic == order[n]).toList(), r)
              .take(need));
    }
  }
  return [for (final d in shuffled(picked, r)) _toItem(d, r)];
}

class TopicScore {
  const TopicScore(this.topic, this.correct, this.total);
  final String topic;
  final int correct;
  final int total;
}

class QuizScore {
  const QuizScore({
    required this.total,
    required this.correct,
    required this.incorrect,
    required this.unanswered,
    required this.percent,
    required this.passMark,
    required this.passed,
    required this.byTopic,
  });
  final int total;
  final int correct;
  final int incorrect;
  final int unanswered;
  final int percent;
  final int passMark;
  final bool passed;
  final List<TopicScore> byTopic;
}

QuizScore scoreQuiz(List<QuizItem> items) {
  final total = items.length;
  final correct = items.where((i) => i.isCorrect).length;
  final unanswered = items.where((i) => i.chosen == null).length;
  final map = <String, List<int>>{};
  for (final it in items) {
    final t = map.putIfAbsent(it.def.topic, () => [0, 0]);
    t[1]++;
    if (it.isCorrect) t[0]++;
  }
  final mark = passMarkFor(total);
  return QuizScore(
    total: total,
    correct: correct,
    incorrect: total - correct - unanswered,
    unanswered: unanswered,
    percent: total == 0 ? 0 : (correct / total * 100).round(),
    passMark: mark,
    passed: total > 0 && correct >= mark,
    byTopic: [
      for (final e in map.entries) TopicScore(e.key, e.value[0], e.value[1])
    ],
  );
}

String formatDuration(int totalSeconds) {
  final s = totalSeconds < 0 ? 0 : totalSeconds;
  final m = s ~/ 60, r = s % 60;
  return '$m:${r < 10 ? '0' : ''}$r';
}
