import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';

/// A placeholder that types a suggestion character by character, pauses with a blinking cursor, deletes it and moves
/// on to the next. The search field only builds it while it is empty and unfocused; it also stops while its page is
/// hidden (another tab or a screen on top) and while the app is in the background.
class TypewriterPlaceholder extends StatefulWidget {
  const TypewriterPlaceholder({super.key, required this.phrases, required this.style});
  final List<String> phrases;
  final TextStyle style;

  static const typeStep = Duration(milliseconds: 65);
  static const deleteStep = Duration(milliseconds: 30);
  static const blinkStep = Duration(milliseconds: 400);
  static const gap = Duration(milliseconds: 350);

  /// The full sentence stays for this many blink steps.
  static const holdBlinks = 4;

  @override
  State<TypewriterPlaceholder> createState() => _TypewriterPlaceholderState();
}

class _TypewriterPlaceholderState extends State<TypewriterPlaceholder> with WidgetsBindingObserver {
  Timer? _timer;
  int _phrase = 0;
  int _length = 0;
  int _held = 0;
  bool _deleting = false;
  bool _cursor = true;
  bool _visible = true;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    if (!_visible || !_foreground) {
      _timer?.cancel();
      _timer = null;
    } else if (_timer == null) {
      _schedule();
    }
  }

  void _schedule() {
    final full = widget.phrases[_phrase].length;
    final wait = !_deleting && _length == full
        ? TypewriterPlaceholder.blinkStep
        : _deleting
            ? TypewriterPlaceholder.deleteStep
            : _length == 0
                ? TypewriterPlaceholder.gap
                : TypewriterPlaceholder.typeStep;
    _timer = Timer(wait, _step);
  }

  void _step() {
    setState(() {
      final full = widget.phrases[_phrase].length;
      if (_deleting) {
        _length--;
        if (_length == 0) {
          _deleting = false;
          _phrase = (_phrase + 1) % widget.phrases.length;
        }
      } else if (_length < full) {
        _length++;
        _cursor = true;
      } else if (++_held < TypewriterPlaceholder.holdBlinks) {
        _cursor = !_cursor;
      } else {
        _held = 0;
        _cursor = true;
        _deleting = true;
      }
    });
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // The cursor is always laid out and only changes colour, so blinking never moves anything.
  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(text: widget.phrases[_phrase].substring(0, _length), children: [
          TextSpan(text: '|', style: TextStyle(color: _cursor ? AppColors.brand : Colors.transparent)),
        ]),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.clip,
        style: widget.style,
      );
}
