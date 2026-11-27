import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/content.dart';
import '../../../core/providers.dart';

const _storeKey = 'cnz.checklist.v1';

class Progress {
  const Progress(this.done, this.total);
  final int done;
  final int total;
  double get fraction => total == 0 ? 0 : done / total;
  int get percent => (fraction * 100).round();
}

Progress groupProgress(ChecklistGroup g, ApplyMethod m, Set<String> checked) {
  final items = g.itemsFor(m);
  return Progress(
      items.where((i) => checked.contains(i.id)).length, items.length);
}

Progress overallProgress(
    List<ChecklistGroup> groups, ApplyMethod m, Set<String> checked) {
  var done = 0, total = 0;
  for (final g in groups) {
    final p = groupProgress(g, m, checked);
    done += p.done;
    total += p.total;
  }
  return Progress(done, total);
}

class ChecklistState {
  const ChecklistState(
      {this.method = ApplyMethod.online,
      this.checked = const {},
      this.notes = const {}});
  final ApplyMethod method;
  final Set<String> checked;
  final Map<String, String> notes;

  ChecklistState copyWith(
          {ApplyMethod? method,
          Set<String>? checked,
          Map<String, String>? notes}) =>
      ChecklistState(
          method: method ?? this.method,
          checked: checked ?? this.checked,
          notes: notes ?? this.notes);
}

class ChecklistNotifier extends Notifier<ChecklistState> {
  @override
  ChecklistState build() {
    final raw = ref.read(sharedPrefsProvider).getString(_storeKey);
    if (raw == null) return const ChecklistState();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final checkedMap = (j['checked'] as Map<String, dynamic>? ?? const {});
      final notes = (j['notes'] as Map<String, dynamic>? ?? const {});
      return ChecklistState(
        method: j['method'] == 'paper' ? ApplyMethod.paper : ApplyMethod.online,
        checked: {
          for (final e in checkedMap.entries)
            if (e.value == true) e.key
        },
        notes: {for (final e in notes.entries) e.key: '${e.value}'},
      );
    } catch (_) {
      return const ChecklistState();
    }
  }

  void _set(ChecklistState s) {
    state = s;
    ref.read(sharedPrefsProvider).setString(
          _storeKey,
          jsonEncode({
            'method': s.method == ApplyMethod.paper ? 'paper' : 'online',
            'checked': {for (final id in s.checked) id: true},
            'notes': s.notes,
          }),
        );
  }

  void setMethod(ApplyMethod m) => _set(state.copyWith(method: m));

  void toggle(String id) {
    final next = {...state.checked};
    if (!next.remove(id)) next.add(id);
    _set(state.copyWith(checked: next));
  }

  void setNote(String id, String note) {
    final next = {...state.notes};
    if (note.trim().isEmpty) {
      next.remove(id);
    } else {
      next[id] = note;
    }
    _set(state.copyWith(notes: next));
  }

  void clear() {
    state = ChecklistState(method: state.method);
    ref.read(sharedPrefsProvider).remove(_storeKey);
  }
}

final checklistProvider =
    NotifierProvider<ChecklistNotifier, ChecklistState>(ChecklistNotifier.new);
