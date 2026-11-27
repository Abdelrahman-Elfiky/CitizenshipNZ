import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/dashboard/services/eligibility.dart';
import '../features/profile/services/profile_state.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class CitizenshipApp extends ConsumerStatefulWidget {
  const CitizenshipApp({super.key});

  @override
  ConsumerState<CitizenshipApp> createState() => _CitizenshipAppState();
}

class _CitizenshipAppState extends ConsumerState<CitizenshipApp> {
  /// Pinged when the onboarded flag changes so the router re-evaluates its redirect.
  final _routerRefresh = ValueNotifier<int>(0);
  late final _router = buildRouter(
      isOnboarded: () => ref.read(profileProvider).onboarded,
      refresh: _routerRefresh);
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // When the app returns to the foreground the date may have changed: recalculate every countdown.
    _lifecycle = AppLifecycleListener(
        onResume: () => ref.read(todayProvider.notifier).refresh());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _router.dispose();
    _routerRefresh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(profileProvider.select((p) => p.onboarded),
        (_, __) => _routerRefresh.value++);
    return MaterialApp.router(
      title: 'CitizenshipNZ',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: _router,
      builder: (context, child) {
        // Allow system text scaling but cap it so layouts stay intact.
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
              textScaler: mq.textScaler
                  .clamp(minScaleFactor: 0.9, maxScaleFactor: 1.35)),
          child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.dark,
              child: child ?? const SizedBox.shrink()),
        );
      },
    );
  }
}
