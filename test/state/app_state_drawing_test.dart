// Проверки рисунка заметки через AppState: сохранение/чтение сцены
// (параметр 22), «не действие» при неизменной сцене, отмена (сцена
// возвращается, превьюшка — нет: она производная, пересоздаётся при
// сохранении), удаление и правило «устаревшей превьюшки не бывает».

import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/state/app_state.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    addTearDown(db.close);
  });

  /// Заметка и загруженный AppState: список строк populated, заметка
  /// видна методам рисунка.
  Future<Note> noteWithState() async {
    final note = await container
        .read(noteRepositoryProvider)
        .createNote(title: 'с рисунком');
    await container.read(appStateProvider.notifier).init();
    return note;
  }

  test('сохранение: сцена в параметре, превьюшка в кэше, глубина 1',
      () async {
    final note = await noteWithState();
    final app = container.read(appStateProvider.notifier);

    await app.setDrawing(note.id, 'сцена', Uint8List.fromList([1, 2, 3]));

    expect(app.drawingOf(note.id), 'сцена');
    final attrs = await container
        .read(noteRepositoryProvider)
        .attrsOf(note.id);
    expect(attrs[FieldCodes.drawing], 'сцена');
    expect(
      (await container
          .read(drawingPreviewStoreProvider)
          .previewOf(note.uuid))!
          .toList(),
      [1, 2, 3],
    );
    expect(container.read(appStateProvider).undoDepth, 1);
  });

  test('сцена не изменилась — не действие', () async {
    final note = await noteWithState();
    final app = container.read(appStateProvider.notifier);
    await app.setDrawing(note.id, 'сцена', Uint8List.fromList([1]));

    await app.setDrawing(note.id, 'сцена', Uint8List.fromList([9]));

    // В журнале только создание заметки и первое сохранение.
    expect((await db.select(db.opJournal).get()).length, 2);
    // Превьюшку тоже не перезаписали — сцена та же.
    expect(
      (await container
          .read(drawingPreviewStoreProvider)
          .previewOf(note.uuid))!
          .toList(),
      [1],
    );
  });

  test('отмена: сцена возвращается, превьюшка — уходит из кэша',
      () async {
    final note = await noteWithState();
    final app = container.read(appStateProvider.notifier);
    await app.setDrawing(note.id, 'сцена', Uint8List.fromList([1]));

    await app.undo();

    expect(app.drawingOf(note.id), isNull);
    // Отмена тронула сцену — превьюшка-производное уходит из кэша:
    // в нём остался бы PNG откнутой версии («устаревшей превьюшки
    // не бывает»). Вернёт её следующее сохранение рисунка.
    expect(
      await container
          .read(drawingPreviewStoreProvider)
          .previewOf(note.uuid),
      isNull,
    );
  });

  test('удаление: сцены и превьюшки нет', () async {
    final note = await noteWithState();
    final app = container.read(appStateProvider.notifier);
    await app.setDrawing(note.id, 'сцена', Uint8List.fromList([1]));

    await app.setDrawing(note.id, null, null);

    expect(app.drawingOf(note.id), isNull);
    expect(
      await container
          .read(drawingPreviewStoreProvider)
          .previewOf(note.uuid),
      isNull,
    );
  });

  test('скрепка рисунка (код 28): пишется, читается и отменяется',
      () async {
    final note = await noteWithState();
    final app = container.read(appStateProvider.notifier);
    await app.setDrawing(note.id, 'сцена', Uint8List.fromList([1]));

    await app.setDrawingPinned(note.id, true);

    expect(app.isDrawingPinnedOf(note.id), isTrue);
    expect(
      (await container
          .read(noteRepositoryProvider)
          .attrsOf(note.id))[FieldCodes.drawingPinned],
      '1',
    );

    await app.undo();
    expect(app.isDrawingPinnedOf(note.id), isFalse);
  });

  test('скрепка без рисунка — не действие', () async {
    final note = await noteWithState();
    final app = container.read(appStateProvider.notifier);

    await app.setDrawingPinned(note.id, true);

    expect(app.isDrawingPinnedOf(note.id), isFalse);
  });

  test('удаление рисунка снимает скрепку', () async {
    final note = await noteWithState();
    final app = container.read(appStateProvider.notifier);
    await app.setDrawing(note.id, 'сцена', Uint8List.fromList([1]));
    await app.setDrawingPinned(note.id, true);

    await app.setDrawing(note.id, null, null);

    expect(app.isDrawingPinnedOf(note.id), isFalse);
    expect(
      (await container
          .read(noteRepositoryProvider)
          .attrsOf(note.id))[FieldCodes.drawingPinned],
      isNull,
    );
  });

  test('новая сцена без экспорта — устаревшей превьюшки не остаётся',
      () async {
    final note = await noteWithState();
    final app = container.read(appStateProvider.notifier);
    await app.setDrawing(note.id, 'старая', Uint8List.fromList([1]));

    await app.setDrawing(note.id, 'новая', null);

    expect(app.drawingOf(note.id), 'новая');
    expect(
      await container
          .read(drawingPreviewStoreProvider)
          .previewOf(note.uuid),
      isNull,
    );
  });
}