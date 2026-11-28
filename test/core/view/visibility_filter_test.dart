// Проверки фильтра видимости — чистыми списками, без базы и экрана.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/view/visibility_filter.dart';

void main() {
  final dt = DateTime.utc(2024, 1, 1);

  // Помощник: собрать задачу руками, без базы.
  Note makeNote(
    int id,
    String sortKey, {
    int? parentId,
    String title = '',
    DateTime? doneAt,
  }) =>
      Note(
        id: id,
        uuid: Uint8List(16),
        parentId: parentId,
        sortKey: sortKey,
        title: title,
        content: '',
        createdAt: dt,
        updatedAt: dt,
        deletedAt: null,
        doneAt: doneAt,
        version: 1,
      );

  List<String> titles(List<VisibleTask> rows) =>
      rows.map((r) => r.note.title).toList();

  test('плоский список сортируется по ключам, все на глубине 0', () {
    // Подаем «перепутанном» порядке — фильтр сам построит порядок.
    final rows = filterVisible(
      notes: [makeNote(2, 'X', title: 'B'), makeNote(3, 'W', title: 'C'),
          makeNote(1, 'V', title: 'A')],
      attrsByNote: const {},
      settings: const VisibilitySettings(),
    );
    expect(titles(rows), ['A', 'C', 'B']);
    expect(rows.every((r) => r.depth == 0), isTrue);
  });

  test('дети идут за папкой с нужной глубиной, внуки глубже', () {
    final rows = filterVisible(
      notes: [
        makeNote(2, 'V', parentId: 1, title: 'Р1'),
        makeNote(4, 'V', parentId: 2, title: 'Внук'),
        makeNote(3, 'W', parentId: 1, title: 'Р2'),
        makeNote(1, 'V', title: 'Папка'),
      ],
      attrsByNote: const {},
      settings: const VisibilitySettings(),
    );
    expect(titles(rows), ['Папка', 'Р1', 'Внук', 'Р2']);
    expect(rows.map((r) => r.depth).toList(), [0, 1, 2, 1]);
  });

  test('свёрнутая папка прячет поддерево; без пометки — показывает', () {
    final notes = [
      makeNote(1, 'V', title: 'Папка'),
      makeNote(2, 'V', parentId: 1, title: 'Р1'),
      makeNote(3, 'W', parentId: 1, title: 'Р2'),
    ];

    final collapsed = filterVisible(
      notes: notes,
      attrsByNote: {
        1: {FieldCodes.collapsed: '1'},
      },
      settings: const VisibilitySettings(),
    );
    expect(titles(collapsed), ['Папка']);

    final expanded = filterVisible(
      notes: notes,
      attrsByNote: const {},
      settings: const VisibilitySettings(),
    );
    expect(titles(expanded).length, 3);
  });

  test('«скрывать сразу» прячет завершённую вместе с поддеревом', () {
    final done = DateTime.utc(2024, 1, 2);
    final rows = filterVisible(
      notes: [
        makeNote(1, 'V', title: 'Готовая', doneAt: done),
        makeNote(2, 'V', parentId: 1, title: 'Её ребёнок'),
        makeNote(3, 'X', title: 'Живая'),
      ],
      attrsByNote: const {},
      settings: const VisibilitySettings(
        completedVisibility: CompletedVisibility.hideCompleted,
      ),
    );
    expect(titles(rows), ['Живая']); // и задача, и её ребёнок скрыты
  });

  test('дефолт «показывать» — завершённые видны', () {
    final rows = filterVisible(
      notes: [
        makeNote(1, 'V', title: 'Готовая', doneAt: dt),
        makeNote(3, 'X', title: 'Живая'),
      ],
      attrsByNote: const {},
      settings: const VisibilitySettings(),
    );
    expect(titles(rows), ['Готовая', 'Живая']);
  });

  test('«через время»: до порога видна, на границе и позже — скрыта', () {
    final done = DateTime.utc(2024, 1, 2, 12, 0, 0);
    final notes = [
      makeNote(1, 'V', title: 'Готовая', doneAt: done),
      makeNote(2, 'X', title: 'Живая'),
    ];
    const settings = VisibilitySettings(
      completedVisibility: CompletedVisibility.hideLateCompleted,
      hideCompletedAfter: Duration(seconds: 5),
    );
    // 4 секунды спустя — ещё видна.
    expect(
      titles(filterVisible(
        notes: notes,
        attrsByNote: const {},
        settings: settings,
        now: done.add(const Duration(seconds: 4)),
      )),
      ['Готовая', 'Живая'],
    );
    // Ровно на пороге — уже скрыта (граница принадлежит «скрыто»).
    expect(
      titles(filterVisible(
        notes: notes,
        attrsByNote: const {},
        settings: settings,
        now: done.add(const Duration(seconds: 5)),
      )),
      ['Живая'],
    );
    // Гораздо позже — скрыта.
    expect(
      titles(filterVisible(
        notes: notes,
        attrsByNote: const {},
        settings: settings,
        now: done.add(const Duration(minutes: 1)),
      )),
      ['Живая'],
    );
  });

  test('«через время»: дозревшая задача скрывается с поддеревом', () {
    final done = DateTime.utc(2024, 1, 2, 12, 0, 0);
    final rows = filterVisible(
      notes: [
        makeNote(1, 'V', title: 'Готовая', doneAt: done),
        makeNote(2, 'V', parentId: 1, title: 'Её ребёнок'),
      ],
      attrsByNote: const {},
      settings: const VisibilitySettings(
        completedVisibility: CompletedVisibility.hideLateCompleted,
        hideCompletedAfter: Duration(seconds: 5),
      ),
      now: done.add(const Duration(seconds: 30)),
    );
    expect(titles(rows), isEmpty);
  });
}