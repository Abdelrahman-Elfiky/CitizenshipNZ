import 'package:citizenshipnz/core/models/content.dart';
import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/features/calculator/models/presence.dart';
import 'package:citizenshipnz/features/calculator/services/calculator_state.dart';
import 'package:citizenshipnz/features/calculator/services/dates.dart';
import 'package:citizenshipnz/features/checklist/services/checklist_state.dart';
import 'package:citizenshipnz/features/dashboard/services/eligibility.dart';
import 'package:citizenshipnz/features/practice_test/models/quiz.dart';
import 'package:citizenshipnz/features/practice_test/services/quiz_state.dart';
import 'package:citizenshipnz/features/profile/services/profile_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A clock the tests control (the real one schedules a midnight timer).
class FixedToday extends TodayNotifier {
  FixedToday(this.initial);
  final String initial;

  @override
  String build() => initial;

  void set(String iso) => state = iso;
}

Future<ProviderContainer> makeContainer(
    {Map<String, Object> initial = const {},
    String today = '2026-11-25'}) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(prefs),
    todayProvider.overrideWith(() => FixedToday(today)),
  ]);
  addTearDown(c.dispose);
  await c.read(contentProvider.future);
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('visa date validation', () {
    test('rejects empty, invalid, future and too-old dates', () {
      expect(validateVisaDate('', '2026-01-01'), contains('Enter'));
      expect(validateVisaDate('2020-02-31', '2026-01-01'), contains('valid'));
      expect(validateVisaDate('2030-01-01', '2026-01-01'), contains('future'));
      expect(validateVisaDate('1980-01-01', '2026-01-01'), contains('1990'));
      expect(validateVisaDate('2020-02-29', '2026-01-01'), isNull);
    });
  });

  group('calculator state', () {
    test('persists inputs and restores them after a restart; reset clears them',
        () async {
      final c1 = await makeContainer();
      c1.read(calculatorProvider.notifier)
        ..setVisa('2021-06-15')
        ..upsertTrip(const Trip(
            id: 'a', departure: '2025-03-01', returned: '2025-09-17'));
      final prefs = c1.read(sharedPrefsProvider);
      expect(prefs.getString('cnz.calculator.v1'), isNotNull);

      final c2 = ProviderContainer(overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        todayProvider.overrideWith(() => FixedToday('2026-11-25'))
      ]);
      addTearDown(c2.dispose);
      final s = c2.read(calculatorProvider);
      expect(s.visaIso, '2021-06-15');
      expect(s.trips.single.returned, '2025-09-17');

      c2.read(calculatorProvider.notifier).reset();
      expect(prefs.getString('cnz.calculator.v1'), isNull);
      expect(c2.read(calculatorProvider).trips, isEmpty);
    });
  });

  group('eligibility (derived, same engine as the calculator)', () {
    test('is null until a valid residency date exists', () async {
      final c = await makeContainer();
      expect(c.read(eligibilityProvider), isNull);
      c.read(calculatorProvider.notifier).setVisa('2030-01-01');
      expect(c.read(eligibilityProvider), isNull);
    });

    test('matches findEarliestDate and recalculates when trips change',
        () async {
      final c = await makeContainer(today: '2025-06-01');
      final n = c.read(calculatorProvider.notifier)..setVisa('2021-06-15');
      final base = c.read(eligibilityProvider)!;
      expect(base.earliestIso, '2026-02-10');
      expect(base.earliestIso,
          findEarliestDate('2021-06-15', const [], '2025-06-01').earliestIso);
      expect(base.status, EligibilityStatus.eligibleLater);

      n.upsertTrip(
          const Trip(id: 'p', departure: '2025-07-01', returned: '2025-12-20'));
      final delayed = c.read(eligibilityProvider)!;
      expect(toDayNumber(delayed.earliestIso!),
          greaterThan(toDayNumber(base.earliestIso!)));

      n.removeTrip('p');
      expect(c.read(eligibilityProvider)!.earliestIso, base.earliestIso);
    });

    test('days left and progress move as time passes', () async {
      final c = await makeContainer(today: '2025-06-01');
      c.read(calculatorProvider.notifier).setVisa('2021-06-15');
      final before = c.read(eligibilityProvider)!;
      final p1 = eligibilityProgress(before);

      (c.read(todayProvider.notifier) as FixedToday).set('2025-12-01');
      final after = c.read(eligibilityProvider)!;
      expect(after.daysUntilEarliest, lessThan(before.daysUntilEarliest!));
      expect(after.daysUntilEarliest, daysBetween('2025-12-01', '2026-02-10'));
      expect(eligibilityProgress(after), greaterThan(p1));

      (c.read(todayProvider.notifier) as FixedToday).set('2026-03-01');
      final done = c.read(eligibilityProvider)!;
      expect(done.status, EligibilityStatus.eligibleNow);
      expect(eligibilityProgress(done), 1);
      expect(done.daysUntilEarliest, 0);
    });

    test(
        'progress is time elapsed over time to the earliest date, clamped 0..1',
        () async {
      final c = await makeContainer(today: '2024-04-15');
      c.read(calculatorProvider.notifier).setVisa('2021-06-15');
      final r = c.read(eligibilityProvider)!;
      final expected = (daysBetween('2021-06-15', '2024-04-15') /
              daysBetween('2021-06-15', r.earliestIso!))
          .clamp(0.0, 1.0);
      expect(eligibilityProgress(r), closeTo(expected, 1e-9));
      expect(eligibilityProgress(r), inInclusiveRange(0, 1));
    });

    test('motivational messages follow the status and never promise an outcome',
        () async {
      final c = await makeContainer(today: '2025-06-01');
      c.read(calculatorProvider.notifier).setVisa('2021-06-15');
      final r = c.read(eligibilityProvider)!;
      final msg = motivationalMessage(r, eligibilityProgress(r));
      expect(msg, isNotEmpty);
      expect(msg.toLowerCase(), isNot(contains('guarantee')));
      (c.read(todayProvider.notifier) as FixedToday).set('2026-03-01');
      final now = c.read(eligibilityProvider)!;
      expect(motivationalMessage(now, 1), contains('DIA'));
    });

    test('impactOfTrip reports the shift a planned trip causes', () {
      const visa = '2021-06-15';
      const today = '2025-06-01';
      final none = impactOfTrip(
          visa,
          const [],
          const Trip(id: 'x', departure: '2025-07-01', returned: '2025-07-05'),
          today);
      expect(none.deltaDays, 0);
      final long = impactOfTrip(
          visa,
          const [],
          const Trip(id: 'x', departure: '2025-07-01', returned: '2025-12-20'),
          today);
      expect(long.deltaDays, greaterThan(0));
      expect(long.without, '2026-02-10');
    });

    test('planned trips are those departing after today', () {
      expect(
          isPlannedTrip(
              const Trip(
                  id: 'a', departure: '2026-12-01', returned: '2026-12-10'),
              '2026-11-25'),
          isTrue);
      expect(
          isPlannedTrip(
              const Trip(
                  id: 'a', departure: '2026-11-25', returned: '2026-12-10'),
              '2026-11-25'),
          isFalse);
      expect(
          isPlannedTrip(const Trip(id: 'a', departure: 'bad', returned: 'bad'),
              '2026-11-25'),
          isFalse);
    });

    test('incomplete or invalid trips never crash the calculation', () async {
      final c = await makeContainer();
      c.read(calculatorProvider.notifier)
        ..setVisa('2018-01-01')
        ..upsertTrip(const Trip(
            id: 'bad', departure: '2024-05-10', returned: '2024-05-01'))
        ..upsertTrip(const Trip(id: 'junk', departure: 'x', returned: 'y'));
      expect(c.read(eligibilityProvider), isNotNull);
      expect(c.read(eligibilityProvider)!.issues.any((i) => i.isError), isTrue);
    });
  });

  group('profile state', () {
    test('email is optional but must be valid when given', () {
      expect(validateEmail(''), isNull);
      expect(validateEmail('   '), isNull);
      expect(validateEmail('sam@example.com'), isNull);
      expect(validateEmail('sam@'), isNotNull);
      expect(validateEmail('not an email'), isNotNull);
    });

    test('persists details and the onboarded flag across a restart', () async {
      final c1 = await makeContainer();
      expect(c1.read(profileProvider).onboarded, isFalse);
      c1.read(profileProvider.notifier)
        ..setDetails(firstName: '  Sam ', email: 'sam@example.com')
        ..setNoTravel(true)
        ..completeOnboarding();
      final prefs = c1.read(sharedPrefsProvider);
      final c2 = ProviderContainer(overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        todayProvider.overrideWith(() => FixedToday('2026-11-25'))
      ]);
      addTearDown(c2.dispose);
      final p = c2.read(profileProvider);
      expect((p.onboarded, p.firstName, p.email, p.noTravel),
          (true, 'Sam', 'sam@example.com', true));
    });

    test('works with no name and no email', () async {
      final c = await makeContainer();
      c.read(profileProvider.notifier)
        ..setDetails(firstName: '', email: '')
        ..completeOnboarding();
      expect(c.read(profileProvider).firstName, isEmpty);
      expect(c.read(profileProvider).onboarded, isTrue);
    });

    test(
        'resetAll clears profile, residency, trips and checklist so onboarding shows again',
        () async {
      final c = await makeContainer();
      c.read(calculatorProvider.notifier)
        ..setVisa('2021-06-15')
        ..upsertTrip(const Trip(
            id: 'a', departure: '2024-01-01', returned: '2024-01-10'));
      c.read(checklistProvider.notifier).toggle('e1');
      c.read(profileProvider.notifier)
        ..setDetails(firstName: 'Sam', email: '')
        ..completeOnboarding();

      c.read(profileProvider.notifier).resetAll();
      final prefs = c.read(sharedPrefsProvider);
      expect(c.read(profileProvider).onboarded, isFalse);
      expect(c.read(calculatorProvider).visaIso, isEmpty);
      expect(c.read(calculatorProvider).trips, isEmpty);
      expect(c.read(checklistProvider).checked, isEmpty);
      expect(c.read(eligibilityProvider), isNull);
      for (final k in [
        'cnz.profile.v1',
        'cnz.calculator.v1',
        'cnz.checklist.v1'
      ]) {
        expect(prefs.getString(k), isNull, reason: k);
      }
    });
  });

  group('checklist state', () {
    test('persists ticks and notes, restores after restart, then clears',
        () async {
      final c1 = await makeContainer();
      final content = c1.read(contentProvider).requireValue;
      c1.read(checklistProvider.notifier)
        ..toggle('e1')
        ..setNote('e1', 'in the drawer');
      expect(
          overallProgress(content.checklist, ApplyMethod.online,
                  c1.read(checklistProvider).checked)
              .done,
          1);

      final prefs = c1.read(sharedPrefsProvider);
      final c2 = ProviderContainer(
          overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
      addTearDown(c2.dispose);
      final s = c2.read(checklistProvider);
      expect(s.checked, {'e1'});
      expect(s.notes['e1'], 'in the drawer');

      c2.read(checklistProvider.notifier).toggle('e1');
      expect(c2.read(checklistProvider).checked, isEmpty);
      c2.read(checklistProvider.notifier)
        ..toggle('e2')
        ..clear();
      expect(c2.read(checklistProvider).checked, isEmpty);
      expect(prefs.getString('cnz.checklist.v1'), isNull);
    });

    test('empty notes are removed and the method is saved', () async {
      final c = await makeContainer();
      final n = c.read(checklistProvider.notifier);
      n.setNote('e1', 'x');
      n.setNote('e1', '   ');
      expect(c.read(checklistProvider).notes, isEmpty);
      n.setMethod(ApplyMethod.paper);
      expect(c.read(sharedPrefsProvider).getString('cnz.checklist.v1'),
          contains('paper'));
    });
  });

  group('quiz session state', () {
    test(
        'choose, check, flag, navigate and finish (answers lock after finishing)',
        () async {
      final c = await makeContainer();
      final n = c.read(quizProvider.notifier);
      n.start(QuizMode.test, null);
      expect(c.read(quizProvider)!.items, hasLength(20));
      n.choose(0, 1);
      expect(c.read(quizProvider)!.items[0].chosen, 1);
      n.toggleFlag(0);
      expect(c.read(quizProvider)!.items[0].flagged, isTrue);
      n.goTo(1);
      expect(c.read(quizProvider)!.index, 1);
      n.goTo(99);
      expect(c.read(quizProvider)!.index, 1);
      n.finish();
      expect(c.read(quizProvider)!.finished, isTrue);
      n.choose(2, 0);
      expect(c.read(quizProvider)!.items[2].chosen, isNull);
      n.discard();
      expect(c.read(quizProvider), isNull);
    });

    test('practice mode needs an answer before checking', () async {
      final c = await makeContainer();
      final n = c.read(quizProvider.notifier);
      n.start(QuizMode.practice, 'voting');
      n.check(0);
      expect(c.read(quizProvider)!.items[0].checked, isFalse);
      n.choose(0, 0);
      n.check(0);
      expect(c.read(quizProvider)!.items[0].checked, isTrue);
      n.choose(0, 1);
      expect(c.read(quizProvider)!.items[0].chosen, 0);
    });
  });
}
