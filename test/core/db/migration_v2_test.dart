// Проверки миграции v2: поле «выполнено», таблица истории выполнений
// и досев новых кодов в словарь. Здесь же — v4 → v5: таблица
// состояния внешних файлов (files_states), и v5 → v6: описание файла,
// и v6 → v7: превьюшки рисунков (drawing_previews),
// и v7 → v8: слои календаря (calendar_layers/calendar_entries),
// и v8 → v9: обзоры (review_types/reviews/review_blocks),
// и v9 → v10: заголовки обзоров (review_headings) + признак selected.

import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/view/view_elements.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('версия схемы — 10', () {
    expect(db.schemaVersion, 10);
  });

  test('у задач есть поле «выполнено» и оно сохраняется', () async {
    final dt = DateTime.utc(2024, 6, 1, 12, 0);
    final id = await db
        .into(db.notes)
        .insert(
          NotesCompanion.insert(
            uuid: Uint8List.fromList(List.filled(16, 7)),
            createdAt: dt,
            updatedAt: dt,
            doneAt: Value(dt),
          ),
        );
    final row = await (db.select(
      db.notes,
    )..where((n) => n.id.equals(id))).getSingle();
    // Дату сравниваем по «моменту», а не по объекту: drift читает даты
    // в местном поясе, и прямое сравнение с utc-эталоном ложно (Часть 1).
    expect(row.doneAt!.millisecondsSinceEpoch, dt.millisecondsSinceEpoch);
  });

  test('таблица истории выполнений принимает строки', () async {
    final dt = DateTime.utc(2024, 6, 1, 12, 0);
    final id = await db
        .into(db.noteCompletions)
        .insert(
          NoteCompletionsCompanion.insert(
            noteId: 1,
            doneAt: dt,
            createdAt: dt,
            value: 2,
            deadlineDate: '2024-06-01',
          ),
        );
    expect(id, greaterThan(0));
    expect((await db.select(db.noteCompletions).get()).length, 1);
  });

  test('словарь полей засеян новыми кодами (6–14)', () async {
    final rows = await db.select(db.fieldDictionary).get();
    final codes = rows.map((r) => r.code).toSet();
    expect(
      codes,
      containsAll([
        ViewFieldCodes.showCheckbox,
        ViewFieldCodes.showDeadline,
        ViewFieldCodes.showProgress,
        ViewFieldCodes.showTitle,
        ViewFieldCodes.showPreview,
        FieldCodes.progressType,
        FieldCodes.progressGoal,
        FieldCodes.progressValue,
      ]),
    );
  });

  // ── v5: состояние внешних файлов ─────────────────────────────────────

  test('таблица files_states принимает строки с дефолтами', () async {
    final dt = DateTime.utc(2026, 11, 1, 12, 0);
    await db.into(db.filesStates).insert(
          FilesStatesCompanion.insert(
            fileKey: 'books/классика/война и мир.txt',
            fileHash: 'a430d84680aabd0b',
            createdAt: dt,
            updatedAt: dt,
          ),
        );
    final row = await (db.select(db.filesStates)
          ..where((f) => f.fileKey.equals('books/классика/война и мир.txt')))
        .getSingle();
    expect(row.rating, 0); // оценка отдельным полем, дефолт 0
    expect(row.stateJson, '{}'); // позиция — JSON в тексте
    expect(row.title, isNull); // нет правленного названия — имя файла
    expect(row.description, isNull); // нет описания
    expect(row.fileHash, 'a430d84680aabd0b');
  });

  test('files_states: ключ — первичный, дубль отвергается', () async {
    final dt = DateTime.utc(2026, 11, 1, 12, 0);
    await db.into(db.filesStates).insert(
          FilesStatesCompanion.insert(
            fileKey: 'a/b.txt',
            fileHash: 'h1',
            createdAt: dt,
            updatedAt: dt,
          ),
        );
    // Вторая строка с тем же ключом — конфликт первичного ключа.
    await expectLater(
      db.into(db.filesStates).insert(
            FilesStatesCompanion.insert(
              fileKey: 'a/b.txt',
              fileHash: 'h2',
              createdAt: dt,
              updatedAt: dt,
            ),
          ),
      throwsA(isA<Exception>()),
    );
  });

  test('files_states: хранит оценку, название и позицию', () async {
    final dt = DateTime.utc(2026, 11, 1, 12, 0);
    await db.into(db.filesStates).insert(
          FilesStatesCompanion.insert(
            fileKey: 'a/b.txt',
            fileHash: 'h1',
            rating: const Value(4),
            title: const Value('Война и мир'),
            stateJson: const Value('{"pos":12345,"frac":0.42,'
                '"upd":"2026-11-01T12:00:00.000"}'),
            createdAt: dt,
            updatedAt: dt,
          ),
        );
    final row = await (db.select(db.filesStates)
          ..where((f) => f.fileKey.equals('a/b.txt')))
        .getSingle();
    expect(row.rating, 4);
    expect(row.title, 'Война и мир');
    expect(row.stateJson, contains('12345'));
  });

  // ── v6: описание внешнего файла ──────────────────────────────────

  test('v6: описание файла хранится и читается', () async {
    final dt = DateTime.utc(2026, 11, 4, 12, 0);
    await db.into(db.filesStates).insert(
          FilesStatesCompanion.insert(
            fileKey: 'a/b.txt',
            fileHash: 'h1',
            description: const Value('перечитать главу 3'),
            createdAt: dt,
            updatedAt: dt,
          ),
        );
    final row = await (db.select(db.filesStates)
          ..where((f) => f.fileKey.equals('a/b.txt')))
        .getSingle();
    expect(row.description, 'перечитать главу 3');
  });

  // ── v7: превьюшки рисунков ───────────────────────────────────────

  test('v7: таблица превьюшек принимает строки', () async {
    final dt = DateTime.utc(2026, 11, 13, 12, 0);
    await db.into(db.drawingPreviews).insert(
          DrawingPreviewsCompanion.insert(
            noteUuid: Uint8List.fromList(List.filled(16, 9)),
            png: Uint8List.fromList([1, 2, 3]),
            updatedAt: dt,
          ),
        );
    final row = await db.select(db.drawingPreviews).getSingle();
    expect(row.noteUuid.toList(), List.filled(16, 9));
    expect(row.png.toList(), [1, 2, 3]);
    expect(
      row.updatedAt.millisecondsSinceEpoch,
      dt.millisecondsSinceEpoch,
    );
  });

  test('v7: словарь знает код 22 «Рисунок»', () async {
    final rows = await db.select(db.fieldDictionary).get();
    final row = rows.firstWhere((r) => r.code == FieldCodes.drawing);
    expect(row.name, 'Рисунок');
    expect(row.valueType, 'text');
  });

  // ── v8: слои календаря ───────────────────────────────────────────

  test('v8: таблица слоёв принимает строки с дефолтами', () async {
    final dt = DateTime.utc(2026, 11, 25, 12, 0);
    await db.into(db.calendarLayers).insert(
          CalendarLayersCompanion.insert(
            uuid: Uint8List.fromList(List.filled(16, 3)),
            name: const Value('Производственный'),
            createdAt: dt,
            updatedAt: dt,
          ),
        );
    final row = await db.select(db.calendarLayers).getSingle();
    expect(row.name, 'Производственный');
    expect(row.bold, isFalse);
    expect(row.showAsBadge, isFalse);
    expect(row.icon, 'circle');
    expect(row.textColor, isNull); // слой ничего не задаёт
    expect(row.backgroundColor, isNull);
    expect(row.sortKey, 'V');
  });

  test('v8: записи слоя — дата текстом и nullable название', () async {
    final layerUuid = Uint8List.fromList(List.filled(16, 4));
    await db.into(db.calendarEntries).insert(
          CalendarEntriesCompanion.insert(
            layerUuid: layerUuid,
            date: '2026-01-01',
            title: const Value('Новый год'),
          ),
        );
    await db.into(db.calendarEntries).insert(
          CalendarEntriesCompanion.insert(
            layerUuid: layerUuid,
            date: '2026-01-01', // та же дата — норма: две записи
          ),
        );
    final rows = await db.select(db.calendarEntries).get();
    expect(rows.length, 2);
    expect(rows.first.date, '2026-01-01');
    expect(rows.first.title, 'Новый год');
    expect(rows.last.title, isNull);
  });

  test('v8: словарь знает код 29 «Календарь задачи»', () async {
    final rows = await db.select(db.fieldDictionary).get();
    final row = rows.firstWhere((r) => r.code == FieldCodes.calendar);
    expect(row.name, 'Календарь задачи');
    expect(row.valueType, 'json');
  });

  // ── v9: обзоры ───────────────────────────────────────────────────

  test('v9: типы обзоров засеяны в заданном порядке', () async {
    final rows = await (db.select(
      db.reviewTypes,
    )..orderBy([(t) => OrderingTerm.asc(t.sortKey)])).get();
    expect(
      rows.map((r) => r.name).toList(),
      ['Прогноз', 'День', 'Неделя', 'Месяц', 'Год'],
    );
    expect(rows.map((r) => r.sortKey).toList(), ['V', 'W', 'X', 'Y', 'Z']);
    expect(rows.every((r) => r.deletedAt == null), isTrue);
  });

  test('v9: обзор принимает строку, умолчания на месте', () async {
    final dt = DateTime.utc(2026, 11, 27, 12, 0);
    final type = (await db.select(db.reviewTypes).get()).first;
    await db.into(db.reviews).insert(
          ReviewsCompanion.insert(
            uuid: Uint8List.fromList(List.filled(16, 5)),
            typeUuid: type.uuid,
            date: '2026-11-27',
            createdAt: dt,
            updatedAt: dt,
          ),
        );
    final row = await db.select(db.reviews).getSingle();
    expect(row.date, '2026-11-27');
    expect(row.version, 1);
    expect(row.deletedAt, isNull);

    await db.into(db.reviewBlocks).insert(
          ReviewBlocksCompanion.insert(
            uuid: Uint8List.fromList(List.filled(16, 6)),
            reviewUuid: row.uuid,
            kind: 'rating',
            value: const Value('4'),
            createdAt: dt,
            updatedAt: dt,
          ),
        );
    final block = await db.select(db.reviewBlocks).getSingle();
    expect(block.kind, 'rating');
    expect(block.value, '4');
    expect(block.sortKey, 'V');
  });

  test('v9: пара «тип + дата» уникальна среди живых обзоров', () async {
    final dt = DateTime.utc(2026, 11, 27, 12, 0);
    final type = (await db.select(db.reviewTypes).get()).first;
    await db.into(db.reviews).insert(
          ReviewsCompanion.insert(
            uuid: Uint8List.fromList(List.filled(16, 7)),
            typeUuid: type.uuid,
            date: '2026-11-27',
            createdAt: dt,
            updatedAt: dt,
          ),
        );

    // Вторая живая строка с той же парой — конфликт уникального индекса.
    await expectLater(
      db.into(db.reviews).insert(
            ReviewsCompanion.insert(
              uuid: Uint8List.fromList(List.filled(16, 8)),
              typeUuid: type.uuid,
              date: '2026-11-27',
              createdAt: dt,
              updatedAt: dt,
            ),
          ),
      throwsA(isA<Exception>()),
    );

    // Пометили удалённой — пара свободна (частичный индекс).
    await (db.update(db.reviews)
          ..where((r) => r.date.equals('2026-11-27')))
        .write(ReviewsCompanion(deletedAt: Value(dt)));
    await db.into(db.reviews).insert(
          ReviewsCompanion.insert(
            uuid: Uint8List.fromList(List.filled(16, 9)),
            typeUuid: type.uuid,
            date: '2026-11-27',
            createdAt: dt,
            updatedAt: dt,
          ),
        );
    expect((await db.select(db.reviews).get()).length, 2);
  });

  // ── v10: заголовки обзоров и признак выделения ─────────────────────

  test('v10: таблица review_headings принимает строки', () async {
    final dt = DateTime.utc(2026, 11, 27, 12, 0);
    final uuid = Uint8List.fromList(List.filled(16, 4));
    await db.into(db.reviewHeadings).insert(
          ReviewHeadingsCompanion.insert(
            uuid: uuid,
            name: const Value('Итоги'),
            createdAt: dt,
            updatedAt: dt,
          ),
        );
    final row = await db.select(db.reviewHeadings).getSingle();
    expect(row.name, 'Итоги');
    expect(row.sortKey, 'V');
    expect(row.deletedAt, isNull);
  });

  test('v10: признак selected у блока по умолчанию false', () async {
    final dt = DateTime.utc(2026, 11, 27, 12, 0);
    final type = (await db.select(db.reviewTypes).get()).first;
    await db.into(db.reviews).insert(
          ReviewsCompanion.insert(
            uuid: Uint8List.fromList(List.filled(16, 10)),
            typeUuid: type.uuid,
            date: '2026-11-28',
            createdAt: dt,
            updatedAt: dt,
          ),
        );
    final review = await db.select(db.reviews).getSingle();
    await db.into(db.reviewBlocks).insert(
          ReviewBlocksCompanion.insert(
            uuid: Uint8List.fromList(List.filled(16, 11)),
            reviewUuid: review.uuid,
            kind: 'text',
            value: const Value('строка'),
            createdAt: dt,
            updatedAt: dt,
          ),
        );
    final block = await db.select(db.reviewBlocks).getSingle();
    expect(block.selected, isFalse);
  });
}

