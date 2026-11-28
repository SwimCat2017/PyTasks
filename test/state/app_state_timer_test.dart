// Проверки таймера как свойства задачи: настройки живут одним параметром
// note_attributes (код 30), отменяются и повторяются как одно действие.

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/timer/task_timer.dart';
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

  Future<int> makeNote([String title = 'Задача']) async {
    await state.createNote();
    state.updateDraft(title);
    await state.commitEditing();
    return state.state.rows.first.note.id;
  }

  group('Настройки таймера задачи', () {
    test('пока не включали — настроек нет', () async {
      final id = await makeNote();
      expect(state.taskTimerOf(id), isNull);
    });

    test('сохраняются одним параметром задачи (код 30)', () async {
      final id = await makeNote();
      const settings = TaskTimerSettings(
        enabled: true,
        mode: TaskTimerMode.timer,
        targetSeconds: 90,
      );
      await state.setTaskTimer(id, settings);

      final row = state.state.rows.first;
      expect(row.attrs[FieldCodes.timer], isNotNull);
      expect(state.taskTimerOf(id), settings);
    });

    test('выключение сохраняет режим и значение', () async {
      final id = await makeNote();
      await state.setTaskTimer(
        id,
        const TaskTimerSettings(
          enabled: true,
          mode: TaskTimerMode.timer,
          targetSeconds: 42,
        ),
      );
      await state.setTaskTimer(
        id,
        const TaskTimerSettings(
          enabled: false,
          mode: TaskTimerMode.timer,
          targetSeconds: 42,
        ),
      );

      final saved = state.taskTimerOf(id)!;
      expect(saved.enabled, isFalse);
      expect(saved.mode, TaskTimerMode.timer);
      expect(saved.targetSeconds, 42);
    });

    test('отрицательное значение нормализуется в ноль', () async {
      final id = await makeNote();
      await state.setTaskTimer(
        id,
        const TaskTimerSettings(
          enabled: true,
          mode: TaskTimerMode.timer,
          targetSeconds: -5,
        ),
      );
      expect(state.taskTimerOf(id)!.targetSeconds, 0);
    });
  });

  group('Отмена настроек таймера', () {
    test('Ctrl+Z убирает параметр, Ctrl+Y возвращает', () async {
      final id = await makeNote();
      const settings = TaskTimerSettings(
        enabled: true,
        mode: TaskTimerMode.timer,
        targetSeconds: 30,
      );
      await state.setTaskTimer(id, settings);
      final afterFirst = state.state.undoDepth;

      await state.undo();
      expect(state.taskTimerOf(id), isNull);
      expect(state.state.undoDepth, afterFirst - 1);

      await state.redo();
      expect(state.taskTimerOf(id), settings);
    });

    test('правки режима и значения — отдельные шаги отмены', () async {
      final id = await makeNote();
      await state.setTaskTimer(
        id,
        const TaskTimerSettings(enabled: true, targetSeconds: 10),
      );
      await state.setTaskTimer(
        id,
        const TaskTimerSettings(
          enabled: true,
          mode: TaskTimerMode.timer,
          targetSeconds: 10,
        ),
      );

      await state.undo();
      expect(state.taskTimerOf(id)!.mode, TaskTimerMode.stopwatch);
      await state.undo();
      expect(state.taskTimerOf(id), isNull);
    });
  });
}
