import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The date the wheels themselves rest on, as "DD / MM / YYYY". [minYear] is the first year on the year wheel.
String wheelsShow(WidgetTester t, {int minYear = 1990}) {
  int at(String key) => (t.widget<ListWheelScrollView>(find.byKey(ValueKey(key)).first).controller! as FixedExtentScrollController).selectedItem;
  String two(int v) => '$v'.padLeft(2, '0');
  return '${two(at('wheel-day') + 1)} / ${two(at('wheel-month') + 1)} / ${minYear + at('wheel-year')}';
}
