// hide_later_test.dart — правило «дальние»: лист со сроком дальше
// «сегодня + N дней» скрывается, если у предка включено правило.
//
// Логика — lib/core/view/visibility_filter.dart. Адаптация
// hideLaterThen из стороннего приложения: у нас нет «папок» как типа —
// правило вешается на любую задачу, прячутся только ЛИСТЬЯ (задачи без
// детей), без срока — не прячутся, несколько предков с правилом —
// самая ранняя отсечка. Граница «сегодня + N» — ещё видна.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/db/app_database.dart' show FieldCodes, Note;
import 'package:py_tasks2/core/view/visibility_filter.dart';

void main() {
  // «Сегодня» — 10.01.2026; время не должно влиять на отсечки.
  final DateTime now = DateTime(2026, 1, 10, 14, 30);

  Note n(int id, {int? parent}) => Note(
        id: id,
        uuid: Uint8List.fromList(<int>[id, ...List<int>.filled(15, 0)]),
        parentId: parent,
        sortKey: 'V',
        title: '',
        content: '',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
        deletedAt: null,
        doneAt: null,
        version: 1,
      );

  List<VisibleTask> run(
    List<Note> notes,
    Map<int, Map<int, String>> attrs, {
    DateTime? nowOverride,
  }) =>
      filterVisible(
        notes: notes,
        attrsByNote: attrs,
        settings: const VisibilitySettings(),
        now: nowOverride ?? now,
      );

  List<int> ids(List<VisibleTask> v) => <int>[for (final r in v) r.note.id];

  test('дальше сегодня+N скрыт; на границе, ближе и без срока — видны', () {
    final v = run(
      <Note>[n(1), n(2, parent: 1), n(3, parent: 1), n(4, parent: 1)],
      <int, Map<int, String>>{
        1: {
          FieldCodes.hideLaterOn: '1',
          FieldCodes.hideLaterDays: '3',
        },
        2: {FieldCodes.deadline: '2026-01-14T00:00:00'}, // +4 — скрыт
        3: {FieldCodes.deadline: '2026-01-13T00:00:00'}, // +3 — граница
        4: <int, String>{}, // без срока
      },
    );
    expect(ids(v), <int>[1, 3, 4]);
  });

  test('правило выключено или N мусорный — никто не скрыт', () {
    final notes = <Note>[n(1), n(2, parent: 1)];
    final Map<int, String> far = {FieldCodes.deadline: '2026-02-01T00:00:00'};
    // '0' — выключено глазом; N = 0, отрицательный, мусор — правило
    // не действует (защита от битых данных).
    for (final MapEntry<String, String> rule in <MapEntry<String, String>>[
      MapEntry<String, String>('0', '3'),
      MapEntry<String, String>('1', '0'),
      MapEntry<String, String>('1', '-5'),
      MapEntry<String, String>('1', 'abc'),
    ]) {
      final v = run(notes, <int, Map<int, String>>{
        1: {
          FieldCodes.hideLaterOn: rule.key,
          FieldCodes.hideLaterDays: rule.value,
        },
        2: far,
      });
      expect(ids(v), <int>[1, 2], reason: 'on=${rule.key}, N=${rule.value}');
    }
  });

  test('задача с детьми не прячется; её дальний лист-внук скрыт', () {
    // 1 (правило N=3) → 2 (срок далеко, но есть ребёнок) → 3 (лист, далеко).
    final v = run(
      <Note>[n(1), n(2, parent: 1), n(3, parent: 2)],
      <int, Map<int, String>>{
        1: {
          FieldCodes.hideLaterOn: '1',
          FieldCodes.hideLaterDays: '3',
        },
        2: {FieldCodes.deadline: '2026-02-01T00:00:00'},
        3: {FieldCodes.deadline: '2026-02-01T00:00:00'},
      },
    );
    expect(ids(v), <int>[1, 2]);
  });

  test('вложенные правила — самая ранняя отсечка', () {
    final notes = <Note>[n(1), n(2, parent: 1), n(3, parent: 2)];
    final Map<int, String> leaf = {
      FieldCodes.deadline: '2026-01-20T00:00:00', // сегодня+10
    };
    // Внешняя N=30, внутренняя N=3: строгое — сегодня+3 → скрыт.
    final v = run(notes, <int, Map<int, String>>{
      1: {
        FieldCodes.hideLaterOn: '1',
        FieldCodes.hideLaterDays: '30',
      },
      2: {
        FieldCodes.hideLaterOn: '1',
        FieldCodes.hideLaterDays: '3',
      },
      3: leaf,
    });
    expect(ids(v), <int>[1, 2]);
    // Только внешняя N=30: сегодня+10 внутри — виден.
    final v2 = run(notes, <int, Map<int, String>>{
      1: {
        FieldCodes.hideLaterOn: '1',
        FieldCodes.hideLaterDays: '30',
      },
      2: <int, String>{},
      3: leaf,
    });
    expect(ids(v2), <int>[1, 2, 3]);
  });

  test('своё правило на задачу не действует — только на её детей', () {
    final v = run(
      <Note>[n(1)],
      <int, Map<int, String>>{
        1: {
          FieldCodes.hideLaterOn: '1',
          FieldCodes.hideLaterDays: '3',
          FieldCodes.deadline: '2026-02-01T00:00:00', // далеко
        },
      },
    );
    expect(ids(v), <int>[1]);
  });

  test('свёрнутая папка: детей нет — правило не участвует', () {
    final v = run(
      <Note>[n(1), n(2, parent: 1)],
      <int, Map<int, String>>{
        1: {
          FieldCodes.collapsed: '1',
          FieldCodes.hideLaterOn: '1',
          FieldCodes.hideLaterDays: '3',
        },
        2: {FieldCodes.deadline: '2026-02-01T00:00:00'},
      },
    );
    expect(ids(v), <int>[1]);
  });

  test('переход через месяц: сегодня 30.01, N=3 → отсечка 02.02', () {
    final v = run(
      <Note>[n(1), n(2, parent: 1), n(3, parent: 1)],
      <int, Map<int, String>>{
        1: {
          FieldCodes.hideLaterOn: '1',
          FieldCodes.hideLaterDays: '3',
        },
        2: {FieldCodes.deadline: '2026-02-03T00:00:00'}, // дальше — скрыт
        3: {FieldCodes.deadline: '2026-02-02T00:00:00'}, // граница — виден
      },
      nowOverride: DateTime(2026, 1, 30, 23, 59),
    );
    expect(ids(v), <int>[1, 3]);
  });
}