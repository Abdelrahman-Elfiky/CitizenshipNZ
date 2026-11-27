import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';
import '../models/quiz.dart';
import '../services/quiz_state.dart';

class PracticeSetupScreen extends ConsumerStatefulWidget {
  const PracticeSetupScreen({super.key});

  @override
  ConsumerState<PracticeSetupScreen> createState() =>
      _PracticeSetupScreenState();
}

class _PracticeSetupScreenState extends ConsumerState<PracticeSetupScreen> {
  QuizMode _mode = QuizMode.practice;
  String? _topic;

  @override
  Widget build(BuildContext context) {
    final bank = ref.watch(contentProvider).requireValue.bank;
    final count = _topic == null
        ? fullTestQuestions
        : bank.questions
            .where((q) => q.topic == _topic)
            .length
            .clamp(0, fullTestQuestions);
    final pass = passMarkFor(count);

    return StackPage(
      title: 'Practice test',
      footer: AppButton(
        label: _topic == null ? 'Start the practice test' : 'Start this topic',
        onPressed: () {
          ref.read(quizProvider.notifier).start(_mode, _topic);
          context.push('/practice/quiz');
        },
      ),
      children: [
        Reveal(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('NZ CITIZENSHIP TEST 2027',
                style: AppText.label.copyWith(color: AppColors.brand)),
            const SizedBox(height: 6),
            Semantics(
                header: true,
                child: const Text('Practice test', style: AppText.h1)),
            const SizedBox(height: 6),
            Text(
              '${_topic == null ? '$count random questions across the 7 topic areas.' : '$count questions on this topic.'} You need $pass right (75%) to reach the pass mark, the same as the planned real test.',
              style: AppText.body,
            ),
          ]),
        ),
        Row(children: [
          Expanded(child: _Fact(big: '$count', text: 'questions')),
          const SizedBox(width: 12),
          Expanded(child: _Fact(big: '$pass', text: 'to pass (75%)')),
          const SizedBox(width: 12),
          Expanded(
              child: _Fact(
                  big: '~${(count / 2).round().clamp(3, 99)}',
                  text: 'minutes')),
        ]),
        const SectionHeader('Choose how you want to practise'),
        _ModeCard(
          selected: _mode == QuizMode.practice,
          icon: Icons.check_circle_outline_rounded,
          iconColor: AppColors.success,
          title: 'Practice mode',
          text:
              "See the right answer and why after each question. Best while you're learning.",
          onTap: () => setState(() => _mode = QuizMode.practice),
        ),
        _ModeCard(
          selected: _mode == QuizMode.test,
          icon: Icons.timer_outlined,
          iconColor: AppColors.brand,
          title: 'Test mode',
          text:
              'Like the real test: no hints, flag questions to come back to, and your result at the end.',
          onTap: () => setState(() => _mode = QuizMode.test),
        ),
        const SectionHeader('Or practise one topic'),
        ChipRow(children: [
          AppChip(
              label: 'All topics',
              active: _topic == null,
              onTap: () => setState(() => _topic = null)),
          for (final t in bank.topics)
            AppChip(
                label: topicShortNames[t.id] ?? t.name,
                active: _topic == t.id,
                onTap: () => setState(() => _topic = t.id)),
        ]),
        Callout(
          kind: CalloutKind.cream,
          title: 'Not official DIA questions',
          child: Text(
            'The ${bank.questions.length} questions in this practice bank were written by CitizenshipNZ from official sources. They are not the real test questions, and every answer links to its source. The real test has not started yet.',
            style: AppText.small.copyWith(color: AppColors.amber, height: 1.5),
          ),
        ),
        const IndependenceNotice(compact: true),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.big, required this.text});
  final String big;
  final String text;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Column(children: [
          Text(big, style: AppText.h1.copyWith(color: AppColors.brand)),
          Text(text, style: AppText.small, textAlign: TextAlign.center)
        ]),
      );
}

class _ModeCard extends StatelessWidget {
  const _ModeCard(
      {required this.selected,
      required this.icon,
      required this.iconColor,
      required this.title,
      required this.text,
      required this.onTap});
  final bool selected;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        inMutuallyExclusiveGroup: true,
        selected: selected,
        button: true,
        label: '$title. $text',
        child: PressScale(
          onTap: onTap,
          scale: 0.985,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(AppSpace.lg),
            decoration: BoxDecoration(
              color: selected ? AppColors.brandSoft : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(
                  color: selected ? AppColors.brand : AppColors.line, width: 2),
            ),
            child: Row(children: [
              Icon(icon, color: iconColor, size: 26),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(title, style: AppText.title),
                    const SizedBox(height: 2),
                    Text(text, style: AppText.small)
                  ])),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: selected
                            ? AppColors.brand
                            : const Color(0xFFB8C2D0),
                        width: 2)),
                child: selected
                    ? Center(
                        child: Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                                color: AppColors.brand,
                                shape: BoxShape.circle)))
                    : null,
              ),
            ]),
          ),
        ),
      );
}
