import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';
import '../../../core/widgets/progress.dart';
import '../models/quiz.dart';
import '../services/quiz_state.dart';

class QuizResultsScreen extends ConsumerStatefulWidget {
  const QuizResultsScreen({super.key});

  @override
  ConsumerState<QuizResultsScreen> createState() => _QuizResultsScreenState();
}

class _QuizResultsScreenState extends ConsumerState<QuizResultsScreen> {
  bool _buzzed = false;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(quizProvider);
    if (s == null) {
      return StackPage(title: 'Your result', children: [
        EmptyState(
            icon: Icons.assignment_outlined,
            title: 'No result to show',
            message: 'Complete a practice test to see your score here.',
            actionLabel: 'Start a test',
            onAction: () => context.pushReplacement('/practice')),
      ]);
    }
    final score = scoreQuiz(s.items);
    final elapsed =
        (s.finishedAt ?? DateTime.now()).difference(s.startedAt).inSeconds;
    if (score.passed && !_buzzed) {
      _buzzed = true;
      HapticFeedback.mediumImpact();
    }
    final wrong = score.incorrect + score.unanswered;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          ref.read(quizProvider.notifier).discard();
          context.go('/learn');
        }
      },
      child: StackPage(
        title: 'Your result',
        gap: 20,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Close',
          onPressed: () {
            ref.read(quizProvider.notifier).discard();
            context.go('/learn');
          },
        ),
        children: [
          Reveal(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.xl),
              child: Container(
                padding: const EdgeInsets.all(AppSpace.xxl),
                decoration: BoxDecoration(
                  color: score.passed ? const Color(0xFF0F5132) : AppColors.nav,
                ),
                child: Column(children: [
                  SizedBox(
                    height: 48,
                    width: 140,
                    child: Stack(alignment: Alignment.center, children: [
                      if (score.passed)
                        const Positioned.fill(child: Celebration()),
                      Icon(
                          score.passed
                              ? Icons.check_circle_outline_rounded
                              : Icons.highlight_off_rounded,
                          size: 40,
                          color: Colors.white),
                    ]),
                  ),
                  Text(score.passed ? 'YOU PASSED' : 'NOT YET AT THE PASS MARK',
                      style: AppText.label
                          .copyWith(color: const Color(0xCCFFFFFF))),
                  const SizedBox(height: 4),
                  Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        TweenAnimationBuilder<int>(
                          tween: IntTween(begin: 0, end: score.correct),
                          duration: reduceMotion(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 800),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, __) => Text('$v',
                              style: AppText.hero
                                  .copyWith(fontSize: 56, height: 1.1)),
                        ),
                        Text(' / ${score.total}',
                            style: AppText.h1
                                .copyWith(color: const Color(0xCCFFFFFF))),
                      ]),
                  Text(
                      '${score.percent}% · pass mark ${score.passMark}/${score.total} (75%)',
                      style: AppText.body
                          .copyWith(color: const Color(0xE0FFFFFF))),
                  const SizedBox(height: 4),
                  Text(
                      '${s.mode == QuizMode.practice ? 'Practice mode' : 'Test mode'} · unofficial sample questions',
                      style: AppText.small
                          .copyWith(color: const Color(0xB3FFFFFF))),
                ]),
              ),
            ),
          ),
          Row(children: [
            Expanded(
                child: _Stat(
                    label: 'Correct',
                    value: '${score.correct}',
                    color: AppColors.success)),
            const SizedBox(width: 12),
            Expanded(
                child: _Stat(
                    label: 'Incorrect',
                    value: '$wrong',
                    color: AppColors.danger)),
            const SizedBox(width: 12),
            Expanded(
                child: _Stat(
                    label: 'Time taken',
                    value: formatDuration(elapsed),
                    color: AppColors.brand)),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionHeader('Your score by topic'),
            const SizedBox(height: 12),
            AppCard(
              child: Column(children: [
                for (final t in score.byTopic)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(children: [
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(topicShortNames[t.topic] ?? t.topic,
                                style: AppText.bodyStrong),
                            Text('${t.correct}/${t.total}',
                                style: AppText.bodyStrong.copyWith(
                                    color: t.correct / t.total >= 0.75
                                        ? AppColors.success
                                        : AppColors.warning)),
                          ]),
                      const SizedBox(height: 6),
                      AppProgressBar(
                          value: t.correct / t.total,
                          color: t.correct / t.total >= 0.75
                              ? AppColors.success
                              : AppColors.warning,
                          semanticLabel:
                              '${topicShortNames[t.topic] ?? t.topic} score'),
                    ]),
                  ),
              ]),
            ),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionHeader('Review your answers'),
            const SizedBox(height: 12),
            AppButton(
                label: 'Review incorrect answers ($wrong)',
                kind: ButtonKind.soft,
                onPressed: wrong == 0
                    ? null
                    : () => context.push('/practice/review?filter=wrong')),
            const SizedBox(height: 8),
            AppButton(
                label: 'Review all answers',
                kind: ButtonKind.secondary,
                onPressed: () => context.push('/practice/review?filter=all')),
          ]),
          Column(children: [
            AppButton(
              label:
                  s.topic == null ? 'Try another 20' : 'Try this topic again',
              icon: Icons.replay_rounded,
              onPressed: () {
                ref.read(quizProvider.notifier).start(s.mode, s.topic);
                context.pushReplacement('/practice/quiz');
              },
            ),
            const SizedBox(height: 8),
            AppButton(
              label: 'Change mode or topic',
              kind: ButtonKind.secondary,
              onPressed: () {
                ref.read(quizProvider.notifier).discard();
                context.pushReplacement('/practice');
              },
            ),
          ]),
          const IndependenceNotice(compact: true),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(children: [
          Text(value, style: AppText.h1.copyWith(color: color)),
          Text(label, style: AppText.small)
        ]),
      );
}
