import 'package:citizenshipnz/app/theme/app_theme.dart';
import 'package:citizenshipnz/core/utils/wheel_date_logic.dart';
import 'package:citizenshipnz/core/widgets/date_field.dart';
import 'package:citizenshipnz/features/calculator/services/dates.dart';
import 'package:flutter/material.dart';
import 'wheel_helper.dart';
import 'package:flutter_test/flutter_test.dart';

final _min = DateTime(1990);
final _max = DateTime(2026, 11, 26);

WheelDate n(int y, int m, int d, {DateTime? min, DateTime? max}) => normalizeWheelDate(y, m, d, min: min ?? _min, max: max ?? _max);

void main() {
  group('wheel date rules', () {
    test('month lengths and leap years', () {
      expect(daysInMonth(2023, 2), 28);
      expect(daysInMonth(2024, 2), 29);
      expect(daysInMonth(1900, 2), 28); // century, not leap
      expect(daysInMonth(2000, 2), 29); // divisible by 400
      expect(daysInMonth(2025, 4), 30);
      expect(daysInMonth(2025, 12), 31);
    });

    test('impossible combinations snap to the nearest real date', () {
      expect(n(2023, 2, 29), const WheelDate(2023, 2, 28));
      expect(n(2024, 2, 29), const WheelDate(2024, 2, 29));
      expect(n(2024, 2, 31), const WheelDate(2024, 2, 29));
      expect(n(2025, 4, 31), const WheelDate(2025, 4, 30));
      expect(n(2025, 6, 31), const WheelDate(2025, 6, 30));
      expect(n(2025, 1, 31), const WheelDate(2025, 1, 31));
    });

    test('moving from a long month to a short one keeps a valid day', () {
      // user is on 31 January and rolls the month wheel to February
      expect(n(2025, 2, 31), const WheelDate(2025, 2, 28));
      // and on 29 Feb 2024 rolls the year to 2025
      expect(n(2025, 2, 29), const WheelDate(2025, 2, 28));
    });

    test('future dates beyond the maximum are pulled back', () {
      expect(n(2026, 11, 30), const WheelDate(2026, 11, 26));
      expect(n(2026, 12, 5), const WheelDate(2026, 11, 26));
      expect(n(2030, 1, 1), const WheelDate(2026, 11, 26));
      expect(n(2026, 11, 26), const WheelDate(2026, 11, 26));
    });

    test('dates before the minimum are pushed forward', () {
      final min = DateTime(2020, 3, 15);
      expect(n(2019, 1, 1, min: min), const WheelDate(2020, 3, 15));
      expect(n(2020, 1, 20, min: min), const WheelDate(2020, 3, 15));
      expect(n(2020, 3, 2, min: min), const WheelDate(2020, 3, 15));
      expect(n(2020, 3, 16, min: min), const WheelDate(2020, 3, 16));
    });

    test('every normalised result is a real date inside the bounds (exhaustive 1990-2026)', () {
      for (var y = 1990; y <= 2026; y++) {
        for (var m = 1; m <= 12; m++) {
          for (var d = 1; d <= 31; d++) {
            final r = n(y, m, d);
            final dt = r.toDateTime();
            expect(dt.year, r.year);
            expect(dt.month, r.month);
            expect(dt.day, r.day, reason: '$y-$m-$d -> $r');
            expect(!dt.isBefore(DateTime(1990)) && !dt.isAfter(DateTime(2026, 11, 26, 23)), isTrue, reason: '$y-$m-$d -> $r');
          }
        }
      }
    });

    test('selectable ranges follow the bounds', () {
      expect(isMonthAllowed(2026, 11, _min, _max), isTrue);
      expect(isMonthAllowed(2026, 12, _min, _max), isFalse);
      expect(isDayAllowed(2026, 11, 26, _min, _max), isTrue);
      expect(isDayAllowed(2026, 11, 27, _min, _max), isFalse);
      expect(isDayAllowed(2025, 2, 29, _min, _max), isFalse);
      expect(isDayAllowed(2024, 2, 29, _min, _max), isTrue);
    });
  });

  group('inline wheel selector', () {
    Widget host(Widget child) => MaterialApp(theme: AppTheme.light(), home: Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: child))));

    Widget field(String initial, void Function(String) on, {DateTime? min, DateTime? max, DateTime? start, String? Function()? val}) => StatefulBuilder(
          builder: (context, setState) {
            var value = initial;
            return DateField(
              label: 'Resident visa granted',
              value: val != null ? (val() ?? '') : value,
              minDate: min ?? DateTime(1990),
              maxDate: max ?? DateTime(2026, 11, 26),
              initialPickerDate: start ?? DateTime(2022, 1, 1),
              onChanged: on,
            );
          },
        );

    testWidgets('wheels are visible immediately, with no value chosen yet', (tester) async {
      await tester.pumpWidget(host(field('', (_) {})));
      expect(find.byKey(const ValueKey('wheel-day')), findsOneWidget);
      expect(find.byKey(const ValueKey('wheel-month')), findsOneWidget);
      expect(find.byKey(const ValueKey('wheel-year')), findsOneWidget);
      expect(find.text('Roll the wheels to choose a date'), findsOneWidget);
    });

    testWidgets('rolling a wheel reports a valid date; month wheel snaps 31 to the month length', (tester) async {
      var value = '2025-01-31';
      await tester.pumpWidget(host(StatefulBuilder(
        builder: (context, setState) => DateField(label: 'X', value: value, minDate: DateTime(1990), maxDate: DateTime(2026, 11, 26), onChanged: (v) => setState(() => value = v)),
      )));
      expect(wheelsShow(tester), '31 / 01 / 2025');
      await tester.drag(find.byKey(const ValueKey('wheel-month')), const Offset(0, -56));
      await tester.pumpAndSettle();
      expect(value, '2025-02-28');
      expect(wheelsShow(tester), '28 / 02 / 2025');
    });

    testWidgets('the order is DD / MM / YYYY, labelled, with numeric months, left to right', (tester) async {
      await tester.pumpWidget(host(field('2024-02-29', (_) {})));
      final dd = tester.getCenter(find.text('DD')).dx, mm = tester.getCenter(find.text('MM')).dx, yyyy = tester.getCenter(find.text('YYYY')).dx;
      expect(dd, lessThan(mm));
      expect(mm, lessThan(yyyy));
      // nothing sits above the wheels: the column codes are underneath them, in the same box
      expect(tester.getRect(find.text('DD')).top, greaterThan(tester.getRect(find.byKey(const ValueKey('wheel-day'))).bottom - 1));
      // the wheels themselves sit in the same order
      final d = tester.getCenter(find.byKey(const ValueKey('wheel-day'))).dx;
      final m = tester.getCenter(find.byKey(const ValueKey('wheel-month'))).dx;
      final y = tester.getCenter(find.byKey(const ValueKey('wheel-year'))).dx;
      expect(d, lessThan(m));
      expect(m, lessThan(y));
      expect(wheelsShow(tester), '29 / 02 / 2024');
      expect(find.text('Feb'), findsNothing, reason: 'months are numbers, not names');
      expect(find.text('02'), findsWidgets);
    });

    testWidgets('29 February is kept in a leap year and becomes 28 February when the year moves to a non-leap year; the value stays ISO', (tester) async {
      var value = '2024-02-29';
      await tester.pumpWidget(host(StatefulBuilder(
        builder: (context, setState) => DateField(label: 'X', value: value, minDate: DateTime(1990), maxDate: DateTime(2026, 11, 26), onChanged: (v) => setState(() => value = v)),
      )));
      expect(wheelsShow(tester), '29 / 02 / 2024');
      await tester.drag(find.byKey(const ValueKey('wheel-year')), const Offset(0, -56)); // 2024 -> 2025
      await tester.pumpAndSettle();
      expect(value, '2025-02-28');
      expect(wheelsShow(tester), '28 / 02 / 2025');
      expect(RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value), isTrue);
    });

    testWidgets('first roll of an unset field reports a date', (tester) async {
      String? got;
      await tester.pumpWidget(host(field('', (v) => got = v)));
      await tester.drag(find.byKey(const ValueKey('wheel-day')), const Offset(0, -56));
      await tester.pumpAndSettle();
      expect(got, '2022-01-02');
    });

    testWidgets('a future initial date is pulled back to the maximum', (tester) async {
      await tester.pumpWidget(host(StatefulBuilder(
        builder: (context, setState) => DateField(label: 'X', value: '2030-05-05', minDate: DateTime(1990), maxDate: DateTime(2026, 11, 26), onChanged: (_) {}),
      )));
      await tester.pumpAndSettle();
      expect(wheelsShow(tester), '26 / 11 / 2026');
    });

    testWidgets('return date is pushed forward when the departure moves past it', (tester) async {
      var dep = '2025-03-10';
      var ret = '2025-03-12';
      await tester.pumpWidget(host(StatefulBuilder(
        builder: (context, setState) => Column(children: [
          DateField(key: const ValueKey('dep'), label: 'Left', compact: true, value: dep, minDate: DateTime(2020), maxDate: DateTime(2030), onChanged: (v) => setState(() => dep = v)),
          DateField(key: const ValueKey('ret'), label: 'Returned', compact: true, value: ret, minDate: isoToLocalDate(dep), maxDate: DateTime(2030), onChanged: (v) => setState(() => ret = v)),
        ]),
      )));
      final depDay = find.descendant(of: find.byKey(const ValueKey('dep')), matching: find.byKey(const ValueKey('wheel-day')));
      await tester.drag(depDay, const Offset(0, -46 * 5));
      await tester.pumpAndSettle();
      expect(dep, '2025-03-15');
      expect(ret.compareTo(dep) >= 0, isTrue, reason: 'return $ret must not precede departure $dep');
    });
  });
}
