import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/date_field.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/pages.dart';
import '../../dashboard/services/eligibility.dart';
import '../../profile/services/profile_state.dart';
import '../models/presence.dart';
import '../services/calculator_state.dart';
import '../services/dates.dart';

/// Add or edit a trip (full-screen dialog). With [planned], dates default to the future and the screen
/// previews how the trip would change the earliest eligibility date before it is saved.
class TripScreen extends ConsumerStatefulWidget {
  const TripScreen({super.key, this.tripId, this.planned = false});
  final String? tripId;
  final bool planned;

  @override
  ConsumerState<TripScreen> createState() => _TripScreenState();
}

class _TripScreenState extends ConsumerState<TripScreen> {
  late final Trip? _editing = ref
      .read(calculatorProvider)
      .trips
      .where((t) => t.id == widget.tripId)
      .firstOrNull;
  late String _dep = _editing?.departure ?? '';
  late String _ret = _editing?.returned ?? '';
  bool _submitted = false;

  String? get _depError => _dep.isEmpty && _submitted
      ? 'Select the date you left New Zealand.'
      : null;

  String? get _retError {
    if (_ret.isEmpty) {
      return _submitted ? 'Select the date you returned.' : null;
    }
    if (_dep.isNotEmpty &&
        isValidIsoDate(_dep) &&
        toDayNumber(_ret) < toDayNumber(_dep)) {
      return 'Return date must be on or after the departure date.';
    }
    return null;
  }

  List<Trip> _others() => [
        for (final t in ref.read(calculatorProvider).trips)
          if (t.id != _editing?.id) t
      ];

  List<TripIssue> _warnings() {
    if (!isValidIsoDate(_dep) || !isValidIsoDate(_ret)) return const [];
    final calc = ref.read(calculatorProvider);
    final id = _editing?.id ?? '__new__';
    final all = [..._others(), Trip(id: id, departure: _dep, returned: _ret)];
    return [
      for (final i in validateTrips(
          calc.visaIso.isEmpty ? '1990-01-01' : calc.visaIso, all))
        if (i.tripId == id && !i.isError) i
    ];
  }

  void _save() {
    setState(() => _submitted = true);
    if (_dep.isEmpty || _ret.isEmpty || _retError != null) return;
    ref.read(calculatorProvider.notifier).upsertTrip(
        Trip(id: _editing?.id ?? newTripId(), departure: _dep, returned: _ret));
    ref.read(profileProvider.notifier).setNoTravel(false);
    context.pop();
  }

  Future<void> _delete() async {
    final ok = await confirmAction(context,
        title: 'Delete trip?',
        message:
            'Remove this trip from your list? Your eligibility date will be recalculated.',
        confirmLabel: 'Delete',
        destructive: true);
    if (ok && mounted) {
      ref.read(calculatorProvider.notifier).removeTrip(_editing!.id);
      context.pop();
    }
  }

  // The impact preview runs the eligibility engine twice (about 15-20 ms each on a desktop VM), so it is cached per
  // input set instead of being recomputed on every rebuild.
  String? _impactKey;
  Widget? _impactCache;

  Widget? _impact() {
    final visa = ref.read(calculatorProvider).visaIso;
    final today0 = ref.read(todayProvider);
    final key = '$visa|$_dep|$_ret|$today0|${_others().map((t) => '${t.id}:${t.departure}:${t.returned}').join(',')}';
    if (key == _impactKey) return _impactCache;
    _impactKey = key;
    // With network access the effect comes from the website calculator only: a checking note first, then the answer or
    // a connection-required note. Never a local figure in its place.
    if (ref.read(calcApiProvider).enabled) {
      final ready = _inputsReady();
      if (ready) _scheduleApiImpact(key);
      return _impactCache = ready ? _note('Checking the effect on your date...') : null;
    }
    return _impactCache = _computeImpact();
  }

  bool _inputsReady() =>
      validateVisaDate(ref.read(calculatorProvider).visaIso) == null &&
      isValidIsoDate(_dep) &&
      isValidIsoDate(_ret) &&
      _retError == null;

  Widget _note(String text) => Callout(
      kind: CalloutKind.cream,
      title: 'Effect on your eligibility',
      child: Text(text, style: AppText.small.copyWith(color: AppColors.body, height: 1.5)));

  // The website calculator's answer for the same input replaces the checking note when it arrives.
  Timer? _impactTimer;
  int _impactSeq = 0;

  void _scheduleApiImpact(String key) {
    _impactTimer?.cancel();
    final api = ref.read(calcApiProvider);
    final visa = ref.read(calculatorProvider).visaIso;
    if (!api.enabled ||
        validateVisaDate(visa) != null ||
        !isValidIsoDate(_dep) ||
        !isValidIsoDate(_ret) ||
        _retError != null) return;
    final today = ref.read(todayProvider);
    final others = _others();
    final cand = Trip(id: '__preview__', departure: _dep, returned: _ret);
    final seq = ++_impactSeq;
    // The wheels fire on every roll: wait until they settle before asking.
    _impactTimer = Timer(const Duration(milliseconds: 400), () async {
      final r = await impactOfTripViaApi(api, visa, others, cand, today);
      if (!mounted || seq != _impactSeq || key != _impactKey) return;
      setState(() => _impactCache = r == null
          ? _note('Connect to the internet to see how this trip changes your date. You can still save the trip.')
          : _computeImpact(override: r));
    });
  }

  @override
  void dispose() {
    _impactTimer?.cancel();
    super.dispose();
  }

  Widget? _computeImpact({Impact? override}) {
    final visa = ref.read(calculatorProvider).visaIso;
    if (validateVisaDate(visa) != null ||
        !isValidIsoDate(_dep) ||
        !isValidIsoDate(_ret) ||
        _retError != null) return null;
    final today = ref.read(todayProvider);
    final r = override ??
        impactOfTrip(visa, _others(),
            Trip(id: '__preview__', departure: _dep, returned: _ret), today);
    final d = r.deltaDays;
    final String title;
    final String body;
    if (r.withTrip == null) {
      title = 'No eligible date found';
      body =
          'With this trip we could not find an eligible date in the next 25 years.';
    } else if (d == null || d == 0) {
      title = 'No change to your date';
      body =
          'Your earliest potential eligibility date stays ${formatLong(r.withTrip!)}.';
    } else if (d > 0) {
      title = 'Delays your date by $d day${d == 1 ? '' : 's'}';
      body =
          'From ${r.without == null ? 'no date' : formatLong(r.without!)} to ${formatLong(r.withTrip!)}.';
    } else {
      title = 'Brings your date forward by ${-d} day${d == -1 ? '' : 's'}';
      body = 'From ${formatLong(r.without!)} to ${formatLong(r.withTrip!)}.';
    }
    return Callout(
      kind: (d ?? 0) > 0 || r.withTrip == null
          ? CalloutKind.cream
          : CalloutKind.success,
      title: 'Effect on your eligibility: $title',
      child: Text(body,
          style: AppText.small.copyWith(color: AppColors.body, height: 1.5)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final max = DateTime.now().add(const Duration(days: 365 * 10));
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final depDate = isValidIsoDate(_dep) ? isoToLocalDate(_dep) : null;
    final planned = widget.planned ||
        (_editing != null && isPlannedTrip(_editing, ref.read(todayProvider)));
    final impact = _impact();
    return StackPage(
      title: _editing != null
          ? 'Edit trip'
          : (planned ? 'Plan a future trip' : 'Add trip'),
      leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Close',
          onPressed: () => context.pop()),
      footer: AppButton(
          label: _editing != null
              ? 'Save changes'
              : (planned ? 'Add to my plan' : 'Add trip'),
          onPressed: _save),
      children: [
        AppCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              planned
                  ? 'Enter when you would leave and return. Nothing is booked: this just shows how the trip would affect your date.'
                  : 'Enter the date you left New Zealand and the date you returned. Both days count as days in New Zealand.',
              style: AppText.small.copyWith(height: 1.5),
            ),
            const SizedBox(height: 18),
            DateField(
              label: 'Left NZ',
              compact: true,
              value: _dep,
              minDate: planned && _editing == null ? tomorrow : null,
              maxDate: max,
              initialPickerDate: planned ? tomorrow : DateTime.now(),
              error: _depError,
              onChanged: (v) => setState(() => _dep = v),
            ),
            const SizedBox(height: 18),
            DateField(
              label: 'Returned',
              compact: true,
              value: _ret,
              minDate: depDate,
              maxDate: max,
              initialPickerDate:
                  depDate ?? (planned ? tomorrow : DateTime.now()),
              error: _retError,
              onChanged: (v) => setState(() => _ret = v),
            ),
          ]),
        ),
        if (impact != null) impact,
        for (final w in _warnings())
          Callout(
              kind: CalloutKind.cream,
              child: Text(w.message,
                  style: AppText.small.copyWith(color: AppColors.amber))),
        if (_editing != null)
          AppButton(
              label: 'Delete this trip',
              kind: ButtonKind.danger,
              icon: Icons.delete_outline_rounded,
              onPressed: _delete),
        const Text(
            'Trips overlapping each other are merged so days are only counted once.',
            style: AppText.small),
      ],
    );
  }
}
