import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/motion.dart';
import '../../profile/services/profile_state.dart';

/// Branded intro. It plays one short entrance while the bundled content loads, then fades into Home.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100));
  bool _animDone = false;
  bool _left = false;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        _animDone = true;
        _tryLeave();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.status == AnimationStatus.dismissed) {
      if (reduceMotion(context)) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
  }

  void _tryLeave() {
    if (_left || !mounted || !_animDone) return;
    if (ref.read(contentProvider).hasValue) {
      _left = true;
      context.go(
          ref.read(profileProvider).onboarded ? '/dashboard' : '/onboarding');
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(contentProvider, (_, __) => _tryLeave());
    final content = ref.watch(contentProvider);
    final fade = CurvedAnimation(
        parent: _c, curve: const Interval(0, 0.6, curve: Curves.easeOut));
    final slide = CurvedAnimation(
        parent: _c, curve: const Interval(0, 0.7, curve: Curves.easeOutCubic));
    final tag = CurvedAnimation(
        parent: _c, curve: const Interval(0.45, 1, curve: Curves.easeOut));
    final bar = CurvedAnimation(
        parent: _c,
        curve: const Interval(0.2, 0.9, curve: Curves.easeInOutCubic));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: AppColors.nav),
      child: Scaffold(
        backgroundColor: AppColors.nav,
        body: Center(
          child: content.hasError
              ? Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('Could not load the app content.',
                        style: TextStyle(color: Colors.white, fontSize: 16)),
                    const SizedBox(height: 16),
                    AppButton(
                        label: 'Try again',
                        fullWidth: false,
                        onPressed: () => ref.invalidate(contentProvider)),
                  ]),
                )
              : AnimatedBuilder(
                  animation: _c,
                  builder: (_, __) =>
                      Column(mainAxisSize: MainAxisSize.min, children: [
                    Opacity(
                      opacity: fade.value,
                      child: Transform.translate(
                        offset: Offset(0, 16 * (1 - slide.value)),
                        child: Semantics(
                          label: 'CitizenshipNZ',
                          child: ExcludeSemantics(
                            child: Transform.scale(
                              scale: 0.92 + 0.08 * slide.value,
                              child: Container(
                                width: 96,
                                height: 96,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
                                child: Image.asset('assets/brand/kiwi-logo-512.png', cacheWidth: 384, filterQuality: FilterQuality.medium),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: 120 * bar.value,
                      height: 3,
                      decoration: BoxDecoration(
                          color: AppColors.brand,
                          borderRadius: BorderRadius.circular(2)),
                    ),
                    const SizedBox(height: 14),
                    Opacity(
                      opacity: tag.value,
                      child: Text('NZ citizenship calculator',
                          style: AppText.body.copyWith(
                              color: AppColors.onDarkMuted,
                              letterSpacing: 0.3)),
                    ),
                  ]),
                ),
        ),
      ),
    );
  }
}
