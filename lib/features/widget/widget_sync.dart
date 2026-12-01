import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calculator/models/presence.dart';
import '../dashboard/services/eligibility.dart';
import '../profile/services/profile_state.dart';

/// What the home screen widget should show. Computed here (the Flutter app is the single source of truth for
/// eligibility); the native widgets only render it and keep the day count current with plain date subtraction.
enum WidgetStatus { pending, eligible, none, missing }

class WidgetSnapshot {
  const WidgetSnapshot({
    required this.status,
    required this.todayIso,
    this.earliestIso,
    this.visaIso,
    this.daysLeft,
    this.progress = 0,
  });

  final WidgetStatus status;

  /// The local date this snapshot was calculated for.
  final String todayIso;

  /// Earliest potential eligibility date (ISO), from the existing engine.
  final String? earliestIso;

  /// Residency start (ISO); with [earliestIso] it lets the widget keep the progress ring current.
  final String? visaIso;
  final int? daysLeft;

  /// 0..1, from the same `eligibilityProgress` the dashboard uses.
  final double progress;

  Map<String, Object?> toJson() => {
        'v': 1,
        'status': status.name,
        'todayIso': todayIso,
        'earliestIso': earliestIso,
        'visaIso': visaIso,
        'daysLeft': daysLeft,
        'progress': progress,
      };
}

/// Pure mapping from app state to widget state. No calculation of its own: every figure comes from [result].
WidgetSnapshot buildWidgetSnapshot({required bool onboarded, required EligibilityResult? result, required String todayIso}) {
  if (!onboarded || result == null) {
    return WidgetSnapshot(status: WidgetStatus.missing, todayIso: todayIso);
  }
  switch (result.status) {
    case EligibilityStatus.eligibleNow:
      return WidgetSnapshot(status: WidgetStatus.eligible, todayIso: todayIso, earliestIso: result.earliestIso, visaIso: result.visaIso, daysLeft: 0, progress: 1);
    case EligibilityStatus.notFound:
      return WidgetSnapshot(status: WidgetStatus.none, todayIso: todayIso, visaIso: result.visaIso);
    case EligibilityStatus.eligibleLater:
      return WidgetSnapshot(
        status: WidgetStatus.pending,
        todayIso: todayIso,
        earliestIso: result.earliestIso,
        visaIso: result.visaIso,
        daysLeft: result.daysUntilEarliest,
        progress: eligibilityProgress(result),
      );
  }
}

/// Platform channel to the native widget code (Android AppWidget, iOS WidgetKit). Safe to call where no native side
/// exists (tests, desktop): failures are swallowed because the widget is an extra, never a requirement.
class WidgetBridge {
  const WidgetBridge();
  static const _channel = MethodChannel('nz.citizenship/widget');

  Future<void> push(WidgetSnapshot s) async {
    try {
      await _channel.invokeMethod<void>('update', jsonEncode(s.toJson()));
    } on MissingPluginException {
      // no native widget support on this platform
    } on PlatformException {
      // widget refresh failed; the app itself is unaffected
    }
  }

  /// The screen a tapped widget asked for ('/dashboard', '/residency'), or null. Reading it clears it.
  Future<String?> consumeLaunchRoute() async {
    try {
      return await _channel.invokeMethod<String>('consumeLaunchRoute');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}

final widgetBridgeProvider = Provider<WidgetBridge>((ref) => const WidgetBridge());

/// Recomputes the snapshot from the live providers and pushes it to the native widget.
void syncWidget(WidgetRef ref) {
  final snap = buildWidgetSnapshot(
    onboarded: ref.read(profileProvider).onboarded,
    result: ref.read(eligibilityProvider),
    todayIso: ref.read(todayProvider),
  );
  ref.read(widgetBridgeProvider).push(snap);
}
