import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/models/content.dart';
import '../../../core/providers.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/pages.dart';
import '../models/quiz.dart';
import '../services/quiz_state.dart';

enum ReviewFilter { wrong, all }

class QuizReviewScreen extends ConsumerStatefulWidget {
  const QuizReviewScreen({super.key, this.initialFilter = ReviewFilter.wrong});
  final ReviewFilter initialFilter;

  @override
  ConsumerState<QuizReviewScreen> createState() => _QuizReviewScreenState();
}

class _QuizReviewScreenState extends ConsumerState<QuizReviewScreen> {
  late ReviewFilter _filter = widget.initialFilter;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(quizProvider);
    if (s == null) {
      return StackPage(title: 'Review answers', children: [
        EmptyState(
            icon: Icons.assignment_outlined,
            title: 'Nothing to review',
            message: 'Finish a practice test to review your answers.',
            actionLabel: 'Start a test',
            onAction: () => context.pushReplacement('/practice')),
      ]);
    }
    final bank = ref.read(contentProvider).requireValue.bank;
    final entries = [
      for (var i = 0; i < s.items.length; i++)
        if (_filter == ReviewFilter.all || !s.items[i].isCorrect)
          (i, s.items[i])
    ];
    final wrongCount = s.items.where((x) => !x.isCorrect).length;

    return StackPage(
      title: 'Review answers',
      children: [
        ChipRow(children: [
          AppChip(
              label: 'Incorrect',
              count: wrongCount,
              active: _filter == ReviewFilter.wrong,
              onTap: () => setState(() => _filter = ReviewFilter.wrong)),
          AppChip(
              label: 'All questions',
              count: s.items.length,
              active: _filter == ReviewFilter.all,
              onTap: () => setState(() => _filter = ReviewFilter.all)),
        ]),
        if (entries.isEmpty)
          EmptyState(
              icon: Icons.check_circle_outline_rounded,
              title: 'No incorrect answers',
              message: 'You answered every question correctly. Nice work.',
              actionLabel: 'Show all questions',
              onAction: () => setState(() => _filter = ReviewFilter.all))
        else
          for (final (i, it) in entries)
            _ReviewCard(
                index: i, item: it, source: bank.sources[it.def.source]),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard(
      {required this.index, required this.item, required this.source});
  final int index;
  final QuizItem item;
  final QuizSource? source;

  @override
  Widget build(BuildContext context) {
    final ok = item.isCorrect;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(ok ? Icons.check_circle_outline_rounded : Icons.cancel_outlined,
              size: 20, color: ok ? AppColors.success : AppColors.danger),
          const SizedBox(width: 8),
          Text('QUESTION ${index + 1}', style: AppText.label),
          const SizedBox(width: 8),
          Flexible(
              child: AppBadge(topicShortNames[item.def.topic] ?? item.def.topic,
                  tone: Tone.neutral)),
        ]),
        const SizedBox(height: 10),
        Text(item.def.question, style: AppText.title),
        const SizedBox(height: 10),
        Text.rich(TextSpan(style: AppText.small, children: [
          const TextSpan(text: 'Your answer: '),
          TextSpan(
              text: item.chosen == null
                  ? 'Not answered'
                  : item.options[item.chosen!],
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: ok ? AppColors.success : AppColors.danger)),
        ])),
        if (!ok)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text.rich(TextSpan(style: AppText.small, children: [
              const TextSpan(text: 'Correct answer: '),
              TextSpan(
                  text: item.options[item.correctIndex],
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: AppColors.success)),
            ])),
          ),
        const SizedBox(height: 10),
        Text(item.def.explanation,
            style: AppText.small.copyWith(color: AppColors.body, height: 1.5)),
        if (source != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: GestureDetector(
              onTap: () => openExternal(source!.url),
              child: Text('Source: ${source!.name}',
                  style: AppText.small.copyWith(
                      color: AppColors.brand,
                      decoration: TextDecoration.underline)),
            ),
          ),
      ]),
    );
  }
}
