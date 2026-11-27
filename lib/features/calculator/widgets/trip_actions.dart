import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/dialogs.dart';
import '../models/presence.dart';
import '../services/calculator_state.dart';

/// Confirm, delete, then offer Undo for five seconds. Shared by History, Planner and the onboarding travel step so
/// every delete (button or swipe) behaves the same.
Future<void> deleteTripWithUndo(BuildContext context, WidgetRef ref, Trip trip, {String title = 'Delete trip?', String confirmLabel = 'Delete'}) async {
  final ok = await confirmAction(context,
      title: title,
      message: 'Your eligibility date will be recalculated without this trip.',
      confirmLabel: confirmLabel,
      destructive: true);
  if (!ok || !context.mounted) return;
  ref.read(calculatorProvider.notifier).removeTrip(trip.id);
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger
    ?..clearSnackBars()
    ..showSnackBar(SnackBar(
      content: const Text('Trip deleted'),
      duration: const Duration(seconds: 5),
      action: SnackBarAction(label: 'Undo', onPressed: () => ref.read(calculatorProvider.notifier).upsertTrip(trip)),
    ));
}
