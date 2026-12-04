import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/motion.dart';
import 'typewriter_placeholder.dart';

/// Prompts shown in the empty search box. Android shows questions, kept short enough for a narrow phone; iOS keeps its
/// earlier wording.
List<String> get guideSearchSuggestions =>
    defaultTargetPlatform == TargetPlatform.android ? _questions : _phrases;

const _questions = [
  'When can I apply for citizenship?',
  'How long can I be overseas?',
  'Will my trips delay my date?',
  'What counts as a day in NZ?',
  'What documents do I need?',
  'How much does it cost to apply?',
  'How long does processing take?',
  'Do I need to pass an English test?',
  'What is the citizenship test?',
  'Can I travel after I apply?',
];

const _phrases = [
  'Search citizenship requirements...',
  'Search residency rules...',
  'Search travel requirements...',
  'Search application process...',
  'Search citizenship by grant...',
  'Search language requirements...',
];

const guideSearchHint = 'Search guides';

/// The Guides search box. While it is empty and not focused its placeholder fades through suggestions (or, with
/// [typewriter], types and deletes them); the timer is
/// stopped the rest of the time, including when the tab is hidden and when the device asks for reduced motion.
/// The suggestions are drawn over the field and ignore touches, so they never affect typing or the cursor.
class GuideSearchField extends StatefulWidget {
  const GuideSearchField({super.key, required this.controller, required this.focusNode, required this.onChanged, this.typewriter = false, this.label = guideSearchHint});
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final bool typewriter;

  /// The still placeholder, also spoken by screen readers.
  final String label;

  static const interval = Duration(milliseconds: 2800);

  @override
  State<GuideSearchField> createState() => _GuideSearchFieldState();
}

class _GuideSearchFieldState extends State<GuideSearchField> with AutomaticKeepAliveClientMixin {
  Timer? _timer;
  int _index = 0;
  bool _animate = false;

  // Keeps the field (and keyboard focus) alive when the results scroll it out of view.
  @override
  bool get wantKeepAlive => true;

  bool get _idle => widget.controller.text.isEmpty && !widget.focusNode.hasFocus;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    widget.focusNode.addListener(_changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animate = TickerMode.valuesOf(context).enabled && !reduceMotion(context);
    _syncTimer();
  }

  void _changed() {
    setState(_syncTimer);
  }

  void _syncTimer() {
    if (_animate && _idle && !widget.typewriter) {
      _timer ??= Timer.periodic(GuideSearchField.interval,
          (_) => setState(() => _index = (_index + 1) % guideSearchSuggestions.length));
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.controller.removeListener(_changed);
    widget.focusNode.removeListener(_changed);
    super.dispose();
  }

  static OutlineInputBorder _border(Color color, [double width = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadii.md), borderSide: BorderSide(color: color, width: width));

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final focused = widget.focusNode.hasFocus;
    final suggesting = _idle && !reduceMotion(context);
    final hintStyle = AppText.body.copyWith(color: AppColors.faint, fontSize: 16);
    final duration = reduceMotion(context) ? Duration.zero : AppMotion.base;

    return Stack(children: [
      AnimatedContainer(
        duration: duration,
        curve: AppMotion.enter,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.md),
          boxShadow: [
            BoxShadow(color: AppColors.brand.withOpacity(focused ? 0.16 : 0), spreadRadius: focused ? 3 : 0),
          ],
        ),
        child: Semantics(
          label: widget.label,
          child: TextField(
            controller: widget.controller,
            focusNode: widget.focusNode,
            onChanged: widget.onChanged,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            style: AppText.body.copyWith(color: AppColors.text, fontSize: 16),
            decoration: InputDecoration(
              hintText: suggesting ? null : widget.label,
              hintStyle: hintStyle,
              prefixIcon: Icon(Icons.search_rounded, color: focused ? AppColors.brand : AppColors.muted),
              suffixIcon: widget.controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded, color: AppColors.muted),
                      onPressed: () {
                        widget.controller.clear();
                        widget.onChanged('');
                      },
                    ),
              filled: true,
              fillColor: AppColors.surface,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: _border(AppColors.line),
              enabledBorder: _border(AppColors.line),
              focusedBorder: _border(AppColors.brand, 1.5),
            ),
          ),
        ),
      ),
      if (suggesting)
        Positioned.fill(
          left: 48,
          right: 12,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: widget.typewriter
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: TypewriterPlaceholder(phrases: guideSearchSuggestions, style: hintStyle))
                    : AnimatedSwitcher(
                  duration: AppMotion.slow,
                  switchInCurve: AppMotion.enter,
                  transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                          position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(a), child: child)),
                  layoutBuilder: (current, previous) =>
                      Stack(alignment: Alignment.centerLeft, children: [...previous, if (current != null) current]),
                  child: Align(
                    key: ValueKey(_index),
                    alignment: Alignment.centerLeft,
                    child: Text(guideSearchSuggestions[_index],
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: hintStyle),
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}
