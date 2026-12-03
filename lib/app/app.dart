import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers.dart';
import '../features/account/services/entry_choice.dart';
import '../features/dashboard/services/eligibility.dart';
import '../features/profile/services/profile_state.dart';
import '../features/widget/widget_sync.dart';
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
      refresh: _routerRefresh,
      needsWelcome: () => needsAccountWelcome(ref.read(sharedPrefsProvider)));
  late final AppLifecycleListener _lifecycle;
  late final WidgetBridge _bridge = ref.read(widgetBridgeProvider);

  @override
  void initState() {
    super.initState();
    // Someone who used the app before the welcome screen existed is recorded as a guest, so that resetting the
    // profile later does not present it to them as a first launch.
    final prefs = ref.read(sharedPrefsProvider);
    if (prefs.getString(entryChoiceStoreKey) == null && !needsAccountWelcome(prefs)) saveEntryChoice(prefs, 'guest');
    // When the app returns to the foreground the date may have changed: recalculate every countdown.
    _lifecycle = AppLifecycleListener(onResume: () {
      ref.read(todayProvider.notifier).refresh();
      syncWidget(ref);
      _openWidgetRoute();
    });
    // iOS warm start: the native side pushes a tapped widget's route straight to us (no-op on Android).
    _bridge.listenForRoutes((route) {
      if (mounted) _router.go(route);
    });
    // First frame: publish the current state to the home screen widget and honour a widget tap that launched the app.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      syncWidget(ref);
      _openWidgetRoute();
    });
  }

  /// A tap on the home screen widget asks for a screen ('/dashboard', or '/residency' when setup is incomplete).
  Future<void> _openWidgetRoute() async {
    final route = await ref.read(widgetBridgeProvider).consumeLaunchRoute();
    if (route != null && mounted) _router.go(route);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _bridge.stopListening();
    _router.dispose();
    _routerRefresh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(profileProvider.select((p) => p.onboarded), (_, __) {
      _routerRefresh.value++;
      syncWidget(ref);
    });
    // Whenever the engine's result changes (residency or trips edited, midnight roll), refresh the widget.
    ref.listen(eligibilityProvider, (_, __) => syncWidget(ref));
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
