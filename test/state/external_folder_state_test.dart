// Проверки ссылки на внешнюю папку на уровне состояния: запись,
// чтение, нормализация, снятие, отмена — зеркально группе «Срок».
// Отдельный файл, чтобы не трогать существующие тесты.

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart'
    show AppDatabase, FieldCodes, Note;
import 'package:py_tasks2/core/db/note_repository.dart' show NoteRepository;
import 'package:py_tasks2/state/app_state.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late NoteRepository repo;
  late AppState appState;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    addTearDown(() =>
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);
    repo = container.read(noteRepositoryProvider);
    appState = container.read(appStateProvider.notifier);
    await appState.init();
  });

  Future<Note> newTask(String title) async {
    final note = await repo.createNote(title: title);
    await appState.refresh();
    return note;
  }

  UiTask rowOf(int id) =>
      appState.state.rows.where((r) => r.note.id == id).first;

  group('Внешняя папка', () {
    test('запись и чтение', () async {
      final note = await newTask('X');
      await appState.setExternalFolder(note.id, 'project/docs');
      expect(rowOf(note.id).attrs[FieldCodes.externalFolder],
          'project/docs');
    });

    test('нормализация при записи: пробелы, двойные слэши, «\»', () async {
      final note = await newTask('X');
      await appState.setExternalFolder(note.id, ' project//docs\\2026 ');
      expect(rowOf(note.id).attrs[FieldCodes.externalFolder],
          'project/docs/2026');
    });

    test('только алиас — корень', () async {
      final note = await newTask('X');
      await appState.setExternalFolder(note.id, 'project');
      expect(
          rowOf(note.id).attrs[FieldCodes.externalFolder], 'project');
    });

    test('снятие — null', () async {
      final note = await newTask('X');
      await appState.setExternalFolder(note.id, 'project');
      await appState.setExternalFolder(note.id, null);
      expect(rowOf(note.id).attrs[FieldCodes.externalFolder], isNull);
    });

    test('мусор («..», пусто) — строки не будет', () async {
      final note = await newTask('X');
      await appState.setExternalFolder(note.id, 'project/../x');
      expect(rowOf(note.id).attrs[FieldCodes.externalFolder], isNull);
      await appState.setExternalFolder(note.id, '   ');
      expect(rowOf(note.id).attrs[FieldCodes.externalFolder], isNull);
    });

    test('отмена Ctrl+Z возвращает прежнюю ссылку', () async {
      final note = await newTask('X');
      await appState.setExternalFolder(note.id, 'project');
      await appState.setExternalFolder(note.id, 'project/docs');
      await appState.undo();
      expect(
          rowOf(note.id).attrs[FieldCodes.externalFolder], 'project');
      await appState.undo();
      expect(rowOf(note.id).attrs[FieldCodes.externalFolder], isNull);
    });

    test('то же значение — не действие', () async {
      final note = await newTask('X');
      await appState.setExternalFolder(note.id, 'project');
      final depth = appState.state.undoDepth;
      await appState.setExternalFolder(note.id, 'project');
      expect(appState.state.undoDepth, depth);
    });
  });
}