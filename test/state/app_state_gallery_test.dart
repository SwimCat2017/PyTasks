// Юнит-тесты AppState.setMediaGallery / isGalleryOf.

import 'dart:typed_data' show Uint8List;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart'
    show AppDatabase, FieldCodes, NotesCompanion;
import 'package:py_tasks2/state/app_state.dart'
    show appDatabaseProvider, appStateProvider;

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    await container.read(appStateProvider.notifier).init();
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<int> makeTask() async {
    final now = DateTime.now();
    return db.into(db.notes).insert(
          NotesCompanion.insert(
            uuid: Uint8List(16)
              ..[0] = now.millisecondsSinceEpoch & 0xFF
              ..[1] = (now.millisecondsSinceEpoch >> 8) & 0xFF,
            createdAt: now,
            updatedAt: now,
            title: const Value('Задача'),
          ),
        );
  }

  test('isGalleryOf: false без строки', () async {
    final id = await makeTask();
    await container.read(appStateProvider.notifier).refresh();
    expect(container.read(appStateProvider.notifier).isGalleryOf(id), isFalse);
  });

  test('setMediaGallery(true): код 23 = "1"', () async {
    final id = await makeTask();
    await container.read(appStateProvider.notifier).refresh();
    await container.read(appStateProvider.notifier).setMediaGallery(id, true);
    final row = container
        .read(appStateProvider)
        .rows
        .firstWhere((r) => r.note.id == id);
    expect(row.attrs[FieldCodes.mediaGallery], '1');
    expect(container.read(appStateProvider.notifier).isGalleryOf(id), isTrue);
  });

  test('setMediaGallery(false): строки нет', () async {
    final id = await makeTask();
    await container.read(appStateProvider.notifier).refresh();
    await container.read(appStateProvider.notifier).setMediaGallery(id, true);
    await container.read(appStateProvider.notifier).setMediaGallery(id, false);
    final row = container
        .read(appStateProvider)
        .rows
        .firstWhere((r) => r.note.id == id);
    expect(row.attrs.containsKey(FieldCodes.mediaGallery), isFalse);
  });

  test('setMediaGallery: то же состояние — не действие (undo пуст)',
      () async {
    final id = await makeTask();
    await container.read(appStateProvider.notifier).refresh();
    // Изначально false. setMediaGallery(false) — не действие.
    final undoBefore = container.read(appStateProvider).undoDepth;
    await container.read(appStateProvider.notifier).setMediaGallery(id, false);
    expect(container.read(appStateProvider).undoDepth, undoBefore);
  });

  test('setMediaGallery: undo возвращает false', () async {
    final id = await makeTask();
    await container.read(appStateProvider.notifier).refresh();
    await container.read(appStateProvider.notifier).setMediaGallery(id, true);
    await container.read(appStateProvider.notifier).undo();
    expect(container.read(appStateProvider.notifier).isGalleryOf(id), isFalse);
  });
}