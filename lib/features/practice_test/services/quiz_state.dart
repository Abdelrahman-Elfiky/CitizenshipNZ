import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../models/quiz.dart';

class QuizSession {
  const QuizSession({
    required this.mode,
    required this.topic,
    required this.items,
    required this.index,
    required this.startedAt,
    this.finishedAt,
  });
  final QuizMode mode;
  final String? topic;
  final List<QuizItem> items;
  final int index;
  final DateTime startedAt;
  final DateTime? finishedAt;

  bool get finished => finishedAt != null;
  QuizItem get current => items[index];

  QuizSession copyWith(
          {List<QuizItem>? items, int? index, DateTime? finishedAt}) =>
      QuizSession(
        mode: mode,
        topic: topic,
        items: items ?? this.items,
        index: index ?? this.index,
        startedAt: startedAt,
        finishedAt: finishedAt ?? this.finishedAt,
      );
}

class QuizNotifier extends Notifier<QuizSession?> {
  @override
  QuizSession? build() => null;

  void start(QuizMode mode, String? topic) {
    final bank = ref.read(contentProvider).requireValue.bank;
    state = QuizSession(
        mode: mode,
        topic: topic,
        items: buildQuiz(bank, topic: topic),
        index: 0,
        startedAt: DateTime.now());
  }

  void _patch(int i, QuizItem Function(QuizItem) f) {
    final s = state;
    if (s == null) return;
    state = s.copyWith(items: [
      for (var k = 0; k < s.items.length; k++)
        k == i ? f(s.items[k]) : s.items[k]
    ]);
  }

  void choose(int index, int option) {
    final s = state;
    if (s == null || s.finished || s.items[index].checked) return;
    _patch(index, (it) => it.copyWith(chosen: option));
  }

  /// Practice mode: lock in the chosen answer and show feedback.
  void check(int index) {
    final s = state;
    if (s == null || s.items[index].chosen == null) return;
    _patch(index, (it) => it.copyWith(checked: true));
  }

  void goTo(int index) {
    final s = state;
    if (s == null || index < 0 || index >= s.items.length) return;
    state = s.copyWith(index: index);
  }

  void toggleFlag(int index) =>
      _patch(index, (it) => it.copyWith(flagged: !it.flagged));

  void finish() {
    final s = state;
    if (s == null || s.finished) return;
    state = s.copyWith(finishedAt: DateTime.now());
  }

  void discard() => state = null;
}

final quizProvider =
    NotifierProvider<QuizNotifier, QuizSession?>(QuizNotifier.new);
