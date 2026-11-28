// Проверки «Действия по умолчанию» как свойства задачи: живёт в
// note_attributes (код 36), отменяется и повторяется одним действием,
// «ничего» строку в базе не держит.

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/view/task_default_action.dart';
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

  test('пока не выбирали — «ничего» и строки нет', () async {
    final id = await makeNote();
    expect(state.defaultActionOf(id), TaskDefaultAction.none);
    expect(state.state.rows.first.attrs[FieldCodes.defaultAction], isNull);
  });

  test('сохраняется в свойствах задачи (код 36)', () async {
    final id = await makeNote();
    await state.setDefaultAction(id, TaskDefaultAction.openPinned);

    expect(
      state.state.rows.first.attrs[FieldCodes.defaultAction],
      'openPinned',
    );
    expect(state.defaultActionOf(id), TaskDefaultAction.openPinned);
  });

  test('«ничего» стирает строку', () async {
    final id = await makeNote();
    await state.setDefaultAction(id, TaskDefaultAction.timer);
    await state.setDefaultAction(id, TaskDefaultAction.none);

    expect(state.state.rows.first.attrs[FieldCodes.defaultAction], isNull);
    expect(state.defaultActionOf(id), TaskDefaultAction.none);
  });

  group('Отмена', () {
    test('Ctrl+Z убирает выбор, Ctrl+Y возвращает', () async {
      final id = await makeNote();
      await state.setDefaultAction(id, TaskDefaultAction.timer);
      final afterFirst = state.state.undoDepth;

      await state.undo();
      expect(state.defaultActionOf(id), TaskDefaultAction.none);
      expect(state.state.undoDepth, afterFirst - 1);

      await state.redo();
      expect(state.defaultActionOf(id), TaskDefaultAction.timer);
    });

    test('смена действия — отдельный шаг отмены', () async {
      final id = await makeNote();
      await state.setDefaultAction(id, TaskDefaultAction.openPinned);
      await state.setDefaultAction(id, TaskDefaultAction.timer);

      await state.undo();
      expect(state.defaultActionOf(id), TaskDefaultAction.openPinned);
    });
  });
}
