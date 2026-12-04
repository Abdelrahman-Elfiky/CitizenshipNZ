import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_typography.dart';
import 'buttons.dart';

/// The one primary action of first-time setup (Get started, Continue, Go to my dashboard). On Android: a brand-blue
/// surface lit from above with a soft coloured shadow; pressing it settles it into the page and nudges the arrow
/// forward. Change its look here only. iOS keeps the app's standard button.
class PrimaryCtaButton extends StatefulWidget {
  const PrimaryCtaButton({super.key, required this.label, required this.onPressed, this.loading = false, this.iosIcon = Icons.arrow_forward_rounded});

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final bool loading;

  /// Trailing icon of the iOS button.
  final IconData? iosIcon;

  static const height = 58.0;
  static const radius = 20.0;

  @override
  State<PrimaryCtaButton> createState() => _PrimaryCtaButtonState();
}

class _PrimaryCtaButtonState extends State<PrimaryCtaButton> {
  bool _down = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  void _press(bool down) {
    if (_enabled || !down) setState(() => _down = down);
  }

  void _tap() {
    HapticFeedback.lightImpact();
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return AppButton(label: widget.label, trailingIcon: widget.iosIcon, loading: widget.loading, onPressed: widget.onPressed);
    }
    final down = _down && _enabled;
    final still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final duration = still ? Duration.zero : const Duration(milliseconds: 130);
    return Semantics(
      container: true,
      button: true,
      enabled: _enabled,
      label: widget.label,
      onTap: _enabled ? _tap : null,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _press(true),
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          onTap: _enabled ? _tap : null,
          child: Opacity(
            opacity: _enabled || widget.loading ? 1 : 0.45,
            child: AnimatedScale(
              scale: down ? 0.975 : 1,
              duration: duration,
              curve: Curves.easeOutCubic,
              child: AnimatedContainer(
                duration: duration,
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: PrimaryCtaButton.height),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: down ? const [Color(0xFF2C46C8), Color(0xFF2539AA)] : const [Color(0xFF4867F8), Color(0xFF2E49D2)],
                  ),
                  borderRadius: BorderRadius.circular(PrimaryCtaButton.radius),
                  border: Border.all(color: const Color(0x38FFFFFF), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: down ? const Color(0x333B5BF6) : const Color(0x593B5BF6),
                      blurRadius: down ? 8 : 20,
                      offset: Offset(0, down ? 3 : 9),
                    ),
                  ],
                ),
                child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (widget.loading)
                    const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                  else
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Flexible(
                        child: Text(widget.label,
                            textAlign: TextAlign.center,
                            style: AppText.button.copyWith(color: Colors.white, fontSize: 17, letterSpacing: 0.2)),
                      ),
                      AnimatedPadding(
                        duration: duration,
                        padding: EdgeInsets.only(left: down ? 14 : 10),
                        child: const Icon(Icons.arrow_forward_rounded, size: 21, color: Colors.white),
                      ),
                    ]),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
