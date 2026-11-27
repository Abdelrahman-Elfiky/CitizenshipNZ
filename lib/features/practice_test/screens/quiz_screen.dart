import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/providers.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';
import '../../../core/widgets/progress.dart';
import '../models/quiz.dart';
import '../services/quiz_state.dart';

class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({super.key});

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  Timer? _timer;
  int _elapsed = 0;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final s = ref.read(quizProvider);
      if (s == null || s.finished) return;
      setState(
          () => _elapsed = DateTime.now().difference(s.startedAt).inSeconds);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _confirmLeave() async {
    final ok = await confirmAction(context,
        title: 'Leave the test?',
        message: 'Your answers so far will be lost.',
        confirmLabel: 'Leave',
        destructive: true);
    if (ok && mounted) {
      setState(() => _leaving = true);
      ref.read(quizProvider.notifier).discard();
      context.pop();
    }
  }

  void _submit() {
    setState(() => _leaving = true);
    ref.read(quizProvider.notifier).finish();
    context.pushReplacement('/practice/results');
  }

  Future<void> _trySubmit(QuizSession s) async {
    final unanswered = s.items.where((i) => i.chosen == null).length;
    final flagged = s.items.where((i) => i.flagged).length;
    if (unanswered > 0 || flagged > 0) {
      final ok = await confirmAction(
        context,
        title: 'Submit your test?',
        message:
            '${unanswered > 0 ? '$unanswered question${unanswered == 1 ? ' is' : 's are'} unanswered. ' : ''}${flagged > 0 ? '$flagged flagged. ' : ''}Unanswered questions count as incorrect.',
        confirmLabel: 'Submit',
      );
      if (!ok) return;
    }
    if (mounted) _submit();
  }

  void _openMap(QuizSession s) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _MapSheet(
        session: s,
        onGo: (i) {
          ref.read(quizProvider.notifier).goTo(i);
          Navigator.pop(ctx);
        },
        onSubmit: () {
          Navigator.pop(ctx);
          _trySubmit(ref.read(quizProvider)!);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(quizProvider);
    final n = ref.read(quizProvider.notifier);
    if (s == null) {
      return StackPage(title: 'Practice test', children: [
        EmptyState(
            icon: Icons.grid_view_rounded,
            title: 'No test in progress',
            message: 'Choose a mode and start a practice test.',
            actionLabel: 'Set up a test',
            onAction: () => context.pushReplacement('/practice')),
      ]);
    }
    final bank = ref.read(contentProvider).requireValue.bank;
    final it = s.current;
    final practice = s.mode == QuizMode.practice;
    final total = s.items.length;
    final last = s.index == total - 1;
    final answered = s.items.where((x) => x.chosen != null).length;
    final source = bank.sources[it.def.source];

    final primaryLabel = practice
        ? (!it.checked
            ? 'Check answer'
            : (last ? 'See your result' : 'Next question'))
        : (last ? 'Review and submit' : 'Next question');
    final primaryDisabled = practice && !it.checked && it.chosen == null;
    void onPrimary() {
      if (practice) {
        if (!it.checked) {
          n.check(s.index);
          HapticFeedback.lightImpact();
        } else if (last) {
          _submit();
        } else {
          n.goTo(s.index + 1);
        }
      } else if (last) {
        _openMap(s);
      } else {
        n.goTo(s.index + 1);
      }
    }

    return PopScope(
      canPop: _leaving || s.finished,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: StackPage(
        title: practice ? 'Practice mode' : 'Test mode',
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Semantics(
                label: 'Time taken ${formatDuration(_elapsed)}',
                child: Row(children: [
                  const Icon(Icons.timer_outlined,
                      size: 17, color: Colors.white),
                  const SizedBox(width: 4),
                  Text(formatDuration(_elapsed),
                      style: AppText.bodyStrong.copyWith(
                          color: Colors.white,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ]),
              ),
            ),
          ),
        ],
        footer: Row(children: [
          if (!practice) ...[
            SizedBox(
                width: 56,
                child: AppButton(
                    label: '',
                    kind: ButtonKind.secondary,
                    icon: Icons.arrow_back_rounded,
                    onPressed:
                        s.index == 0 ? null : () => n.goTo(s.index - 1))),
            const SizedBox(width: 12),
          ],
          Expanded(
              child: AppButton(
                  label: primaryLabel,
                  trailingIcon: Icons.arrow_forward_rounded,
                  onPressed: primaryDisabled ? null : onPrimary)),
        ]),
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Semantics(
                  label: 'Question ${s.index + 1} of $total',
                  child: Text('QUESTION ${s.index + 1} OF $total',
                      style: AppText.label)),
              if (!practice)
                Row(children: [
                  _Pill(
                      icon: it.flagged
                          ? Icons.flag_rounded
                          : Icons.outlined_flag_rounded,
                      label: it.flagged ? 'Flagged' : 'Flag',
                      active: it.flagged,
                      onTap: () => n.toggleFlag(s.index)),
                  const SizedBox(width: 8),
                  _Pill(
                      icon: Icons.grid_view_rounded,
                      label: 'Map',
                      onTap: () => _openMap(s)),
                ]),
            ]),
            const SizedBox(height: 8),
            AppProgressBar(
                value: (practice
                        ? s.items.where((x) => x.checked).length
                        : answered) /
                    total,
                semanticLabel: 'Quiz progress'),
          ]),
          AnimatedSwitcher(
            duration: reduceMotion(context)
                ? Duration.zero
                : const Duration(milliseconds: 260),
            transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                    position:
                        Tween(begin: const Offset(0.08, 0), end: Offset.zero)
                            .animate(a),
                    child: child)),
            layoutBuilder: (cur, prev) => Stack(
                alignment: Alignment.topCenter,
                children: [...prev, if (cur != null) cur]),
            child: Column(
              key: ValueKey(it.def.id),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                    alignment: Alignment.centerLeft,
                    child: AppBadge(
                        topicShortNames[it.def.topic] ?? it.def.topic,
                        tone: Tone.neutral)),
                const SizedBox(height: 12),
                Semantics(
                    header: true,
                    child: Text(it.def.question,
                        style: AppText.h2.copyWith(height: 1.3))),
                const SizedBox(height: 16),
                for (var i = 0; i < it.options.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _Option(
                      letter: String.fromCharCode(65 + i),
                      text: it.options[i],
                      state: _stateFor(practice, it, i),
                      onTap: practice && it.checked
                          ? null
                          : () {
                              n.choose(s.index, i);
                              HapticFeedback.selectionClick();
                            },
                    ),
                  ),
                if (practice && it.checked)
                  Reveal(
                    dy: 10,
                    child: Callout(
                      kind: it.isCorrect
                          ? CalloutKind.success
                          : CalloutKind.danger,
                      title: it.isCorrect ? 'Correct' : 'Not quite',
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!it.isCorrect)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text.rich(TextSpan(
                                    style: AppText.small
                                        .copyWith(color: AppColors.body),
                                    children: [
                                      const TextSpan(text: 'Correct answer: '),
                                      TextSpan(
                                          text: it.options[it.correctIndex],
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.text)),
                                    ])),
                              ),
                            Text(it.def.explanation,
                                style: AppText.small.copyWith(
                                    color: AppColors.body, height: 1.5)),
                            if (source != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: GestureDetector(
                                  onTap: () => openExternal(source.url),
                                  child: Text('Source: ${source.name}',
                                      style: AppText.small.copyWith(
                                          color: AppColors.brand,
                                          decoration:
                                              TextDecoration.underline)),
                                ),
                              ),
                          ]),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  _OptState _stateFor(bool practice, QuizItem it, int i) {
    if (practice && it.checked) {
      if (i == it.correctIndex) return _OptState.correct;
      if (i == it.chosen) return _OptState.wrong;
      return _OptState.dimmed;
    }
    return it.chosen == i ? _OptState.selected : _OptState.idle;
  }
}

enum _OptState { idle, selected, correct, wrong, dimmed }

class _Option extends StatefulWidget {
  const _Option(
      {required this.letter,
      required this.text,
      required this.state,
      required this.onTap});
  final String letter;
  final String text;
  final _OptState state;
  final VoidCallback? onTap;

  @override
  State<_Option> createState() => _OptionState();
}

class _OptionState extends State<_Option> with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 320));

  @override
  void didUpdateWidget(_Option old) {
    super.didUpdateWidget(old);
    if (old.state != _OptState.wrong &&
        widget.state == _OptState.wrong &&
        !reduceMotion(context)) _shake.forward(from: 0);
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.state;
    final (bg, border) = switch (st) {
      _OptState.selected => (AppColors.brandSoft, AppColors.brand),
      _OptState.correct => (AppColors.successSoft, AppColors.success),
      _OptState.wrong => (AppColors.dangerSoft, AppColors.danger),
      _ => (AppColors.surface, AppColors.line),
    };
    final keyBg = switch (st) {
      _OptState.selected => AppColors.brand,
      _OptState.correct => AppColors.success,
      _OptState.wrong => AppColors.danger,
      _ => const Color(0xFFE9EDF3),
    };
    final keyFg = (st == _OptState.idle || st == _OptState.dimmed)
        ? AppColors.muted
        : Colors.white;
    return Semantics(
      container: true,
      button: true,
      selected: st == _OptState.selected ||
          st == _OptState.correct ||
          st == _OptState.wrong,
      label: '${widget.letter}. ${widget.text}',
      child: PressScale(
        onTap: widget.onTap,
        enabled: widget.onTap != null,
        scale: 0.985,
        child: AnimatedBuilder(
          animation: _shake,
          builder: (_, child) => Transform.translate(
              offset: Offset(
                  _shake.isAnimating
                      ? 7 *
                          (1 - _shake.value) *
                          (((_shake.value * 6).floor()).isEven ? 1 : -1)
                      : 0,
                  0),
              child: child),
          child: AnimatedOpacity(
            opacity: st == _OptState.dimmed ? 0.6 : 1,
            duration: const Duration(milliseconds: 200),
            child: AnimatedContainer(
              duration: reduceMotion(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              constraints: const BoxConstraints(minHeight: 60),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                  border: Border.all(color: border, width: 2)),
              child: Row(children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration:
                      BoxDecoration(color: keyBg, shape: BoxShape.circle),
                  child: st == _OptState.correct
                      ? Icon(Icons.check_rounded, size: 18, color: keyFg)
                      : st == _OptState.wrong
                          ? Icon(Icons.close_rounded, size: 18, color: keyFg)
                          : Text(widget.letter,
                              style: AppText.label
                                  .copyWith(color: keyFg, letterSpacing: 0)),
                ),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(widget.text,
                        style: AppText.bodyStrong
                            .copyWith(fontSize: 15, height: 1.4))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(
      {required this.icon,
      required this.label,
      required this.onTap,
      this.active = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) => PressScale(
        onTap: onTap,
        semanticLabel: label,
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: active ? AppColors.warningSoft : AppColors.surface,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
                color: active ? const Color(0xFFF2D28B) : AppColors.line),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon,
                size: 16, color: active ? AppColors.warning : AppColors.muted),
            const SizedBox(width: 5),
            Text(label,
                style: AppText.small.copyWith(
                    fontWeight: FontWeight.w700,
                    color: active ? AppColors.warning : AppColors.muted)),
          ]),
        ),
      );
}

class _MapSheet extends StatelessWidget {
  const _MapSheet(
      {required this.session, required this.onGo, required this.onSubmit});
  final QuizSession session;
  final ValueChanged<int> onGo;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final items = session.items;
    final answered = items.where((x) => x.chosen != null).length;
    final flagged = items.where((x) => x.flagged).length;
    return SafeArea(
      child: Padding(
        padding:
            const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Question map', style: AppText.h3),
              Text(
                  '$answered of ${items.length} answered${flagged > 0 ? ' · $flagged flagged' : ''}',
                  style: AppText.small),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (var i = 0; i < items.length; i++)
                  Semantics(
                    container: true,
                    button: true,
                    label:
                        'Question ${i + 1}${items[i].chosen != null ? ', answered' : ', not answered'}${items[i].flagged ? ', flagged' : ''}',
                    child: GestureDetector(
                      onTap: () => onGo(i),
                      child: Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: items[i].flagged
                              ? AppColors.warningSoft
                              : (items[i].chosen != null
                                  ? AppColors.brand
                                  : AppColors.surface),
                          borderRadius: BorderRadius.circular(AppRadii.md),
                          border: Border.all(
                              color: i == session.index
                                  ? AppColors.navy
                                  : (items[i].flagged
                                      ? AppColors.warning
                                      : AppColors.line),
                              width: i == session.index ? 3 : 1),
                        ),
                        child: Text('${i + 1}',
                            style: AppText.bodyStrong.copyWith(
                                color: items[i].flagged
                                    ? AppColors.warning
                                    : (items[i].chosen != null
                                        ? Colors.white
                                        : AppColors.muted))),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 14),
              const Wrap(spacing: 16, runSpacing: 6, children: [
                _Legend(color: AppColors.brand, label: 'Answered'),
                _Legend(
                    color: AppColors.warningSoft,
                    border: AppColors.warning,
                    label: 'Flagged'),
                _Legend(
                    color: AppColors.surface,
                    border: AppColors.line,
                    label: 'Not answered'),
              ]),
              const SizedBox(height: 16),
              if (flagged > 0) ...[
                AppButton(
                    label: 'Go to first flagged question',
                    kind: ButtonKind.soft,
                    compact: true,
                    onPressed: () => onGo(items.indexWhere((q) => q.flagged))),
                const SizedBox(height: 8),
              ],
              AppButton(label: 'Submit test', onPressed: onSubmit),
              const SizedBox(height: 4),
              AppButton(
                  label: 'Keep answering',
                  kind: ButtonKind.ghost,
                  onPressed: () => Navigator.pop(context)),
            ]),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, this.border});
  final Color color;
  final Color? border;
  final String label;

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
                border: border == null ? null : Border.all(color: border!))),
        const SizedBox(width: 6),
        Text(label, style: AppText.small),
      ]);
}
