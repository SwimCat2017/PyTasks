// Проверки календаря как свойства задачи: сохранение настроек в
// note_attributes (код 29), отмена и повтор правок секции «Календарь»,
// и — главное — что правки слоёв программы через задачу НЕ откатываются
// и в дневник отмены не попадают.

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/calendar/import_parser.dart';
import 'package:py_tasks2/core/calendar/task_calendar.dart';
import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/calendar_store.dart';
import 'package:py_tasks2/state/app_state.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late AppState state;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false,
    );
    state = container.read(appStateProvider.notifier);
    await state.init();
  });

  tearDown(() async {
    await db.close();
  });

  /// Создать задачу и вернуть её id (с завершённой правкой заголовка).
  Future<int> makeNote([String title = 'Задача']) async {
    await state.createNote();
    state.updateDraft(title);
    await state.commitEditing();
    return state.state.rows.first.note.id;
  }

  group('Настройки календаря задачи', () {
    test('пока не включали — настроек нет', () async {
      final id = await makeNote();
      expect(state.taskCalendarOf(id), isNull);
    });

    test('сохраняются одним параметром задачи (код 29)', () async {
      final id = await makeNote();
      const settings = TaskCalendarSettings(
        enabled: true,
        mode: CalendarMode.month,
        periodsBack: 2,
        periodsForward: 3,
        layerUuids: <String>['layer-a'],
      );
      await state.setTaskCalendar(id, settings);

      final row = state.state.rows.first;
      expect(row.attrs[FieldCodes.calendar], isNotNull);
      expect(state.taskCalendarOf(id), settings.normalized());
    });

    test('значения вне пределов сохраняются подрезанными', () async {
      final id = await makeNote();
      await state.setTaskCalendar(
        id,
        const TaskCalendarSettings(
          enabled: true,
          periodsBack: 999,
          periodsForward: -4,
        ),
      );
      final saved = state.taskCalendarOf(id)!;
      expect(saved.periodsBack, TaskCalendarSettings.maxWeekPeriods);
      expect(saved.periodsForward, 0);
    });
  });

  group('Отмена правок секции «Календарь»', () {
    test('Ctrl+Z возвращает прежние настройки, Ctrl+Y — новые', () async {
      final id = await makeNote();
      const first = TaskCalendarSettings(
        enabled: true,
        periodsBack: 1,
        periodsForward: 1,
      );
      await state.setTaskCalendar(id, first);
      final afterFirst = state.state.undoDepth;

      await state.setTaskCalendar(id, first.copyWith(periodsForward: 5));
      expect(state.taskCalendarOf(id)!.periodsForward, 5);

      // Отмена — прежние настройки целиком.
      await state.undo();
      expect(state.taskCalendarOf(id)!.periodsForward, 1);
      expect(state.state.undoDepth, afterFirst);

      // Повтор — снова новые.
      await state.redo();
      expect(state.taskCalendarOf(id)!.periodsForward, 5);
    });

    test('выключение календаря тоже отменяется', () async {
      final id = await makeNote();
      await state.setTaskCalendar(
        id,
        const TaskCalendarSettings(enabled: true, layerUuids: ['a']),
      );

      await state.setTaskCalendar(
        id,
        const TaskCalendarSettings(enabled: false, layerUuids: ['a']),
      );
      expect(state.taskCalendarOf(id)!.enabled, isFalse);

      await state.undo();
      expect(state.taskCalendarOf(id)!.enabled, isTrue);
      // Настройки (слои) при выключении не терялись.
      expect(state.taskCalendarOf(id)!.layerUuids, <String>['a']);
    });
  });

  group('Слои программы вне отмены задачи', () {
    test('правки слоёв не пишутся в дневник отмены', () async {
      final store = CalendarStore(db);
      final before = (await db.select(db.opJournal).get()).length;

      final layer = await store.createLayer('Праздники');
      await store.replaceRange(
        layerUuid: layer.uuid,
        from: '2026-01-01',
        to: '2026-12-31',
        entries: const <CalendarEntry>[(date: '2026-01-01', title: 'Новый год')],
      );
      await store.setShowAsBadge(layer.uuid, true);
      await store.renameLayer(layer.uuid, 'Праздники РФ');

      expect((await db.select(db.opJournal).get()).length, before);
    });

    test('отмена настроек задачи не трогает слои', () async {
      final store = CalendarStore(db);
      final layer = await store.createLayer('Праздники');
      await store.replaceRange(
        layerUuid: layer.uuid,
        from: '2026-01-01',
        to: '2026-12-31',
        entries: const <CalendarEntry>[(date: '2026-01-01', title: 'Новый год')],
      );

      final id = await makeNote();
      await state.setTaskCalendar(
        id,
        TaskCalendarSettings(enabled: true, layerUuids: [layer.uuid]),
      );
      await state.undo(); // отменяем выбор слоя

      expect(state.taskCalendarOf(id), isNull);
      // Слой и его запись живы: отмена задачи их не касается.
      expect((await store.loadLayers()).single.name, 'Праздники');
      expect(await store.entryCountOf(layer.uuid), 1);
    });
  });
}
