import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/calculator/widgets/offline_dialog.dart';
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
      refresh: _routerRefresh);
  late final AppLifecycleListener _lifecycle;
  late final WidgetBridge _bridge = ref.read(widgetBridgeProvider);

  @override
  void initState() {
    super.initState();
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
      _offlinePopup();
    });
  }

  /// A tap on the home screen widget asks for a screen ('/dashboard', or '/residency' when setup is incomplete).
  Future<void> _openWidgetRoute() async {
    final route = await ref.read(widgetBridgeProvider).consumeLaunchRoute();
    if (route != null && mounted) _router.go(route);
  }

  bool _offlineAsked = false;
  int _popupTries = 0;

  /// Once per offline spell, after setup: a returning person with a saved result may continue offline or retry; with
  /// nothing saved a connection is needed. (A first calculation is also asked about on the onboarding results step.)
  Future<void> _offlinePopup() async {
    // The overlay's context sits below the Navigator, which showDialog needs (the navigator's own context does not).
    final ctx = _router.routerDelegate.navigatorKey.currentState?.overlay?.context;
    final v = ref.read(calcViewProvider);
    if (_offlineAsked || !ref.read(profileProvider).onboarded) return;
    final path = _router.routerDelegate.currentConfiguration.uri.path;
    if (ctx == null || path == '/') {
      // Still on the splash screen (or the router has no overlay yet): the popup would be removed when the router moves
      // on to the dashboard, so try again shortly.
      if (_popupTries++ < 40) Future<void>.delayed(const Duration(milliseconds: 300), () => mounted ? _offlinePopup() : null);
      return;
    }
    if (v.loading || (v.status != CalcStatus.saved && v.status != CalcStatus.needsConnection)) return;
    _offlineAsked = true;
    final choice = await showOfflineDialog(ctx, firstTime: v.status == CalcStatus.needsConnection);
    if (choice == OfflineChoice.retry && mounted) {
      _offlineAsked = false;
      retryCalculation(ref);
    }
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
      WidgetsBinding.instance.addPostFrameCallback((_) => _offlinePopup());
    });
    // Whenever the engine's result changes (residency or trips edited, midnight roll), refresh the widget.
    ref.listen(eligibilityProvider, (_, __) => syncWidget(ref));
    ref.listen(calcViewProvider, (_, v) {
      if (v.status == CalcStatus.online) {
        _offlineAsked = false; // connectivity is back: the next outage asks again
      } else {
        _offlinePopup();
      }
    });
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
