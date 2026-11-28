// Юнит-тесты AppState.setMediaAttachments / mediaAttachmentsOf.
// Никакого UI: только база (NativeDatabase.memory) и AppState.

import 'dart:typed_data' show Uint8List;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart'
    show AppDatabase, FieldCodes, NotesCompanion;
import 'package:py_tasks2/core/media/media_attachments.dart'
    show MediaAttachment, parseAttachments;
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

  test('mediaAttachmentsOf: пусто без строки', () async {
    final id = await makeTask();
    await container.read(appStateProvider.notifier).refresh();
    expect(
      container.read(appStateProvider.notifier).mediaAttachmentsOf(id),
      isEmpty,
    );
  });

  test('setMediaAttachments: пишет строку и отдаёт обратно', () async {
    final id = await makeTask();
    await container.read(appStateProvider.notifier).refresh();
    const items = [
      MediaAttachment(alias: 'photos', relPath: 'a/b.jpg'),
      MediaAttachment(alias: 'clips', relPath: 'x.mp4'),
    ];
    await container.read(appStateProvider.notifier).setMediaAttachments(id, items);

    // Проверка через attrs задачи после refresh.
    final state = container.read(appStateProvider);
    final row = state.rows.firstWhere((r) => r.note.id == id);
    final parsed = parseAttachments(row.attrs[FieldCodes.mediaAttachments]);
    expect(parsed, items);
  });

  test('setMediaAttachments: пустой список — строки атрибута нет', () async {
    final id = await makeTask();
    await container.read(appStateProvider.notifier).refresh();
    await container.read(appStateProvider.notifier).setMediaAttachments(
      id,
      const [MediaAttachment(alias: 'a', relPath: 'x.jpg')],
    );
    await container.read(appStateProvider.notifier).setMediaAttachments(id, const []);
    final state = container.read(appStateProvider);
    final row = state.rows.firstWhere((r) => r.note.id == id);
    expect(row.attrs.containsKey(FieldCodes.mediaAttachments), isFalse);
  });

  test('setMediaAttachments: тот же список — не действие (undo пуст)', () async {
    final id = await makeTask();
    await container.read(appStateProvider.notifier).refresh();
    const items = [MediaAttachment(alias: 'a', relPath: 'x.jpg')];
    await container.read(appStateProvider.notifier).setMediaAttachments(id, items);
    final undoBefore = container.read(appStateProvider).undoDepth;
    await container.read(appStateProvider.notifier).setMediaAttachments(id, items);
    final undoAfter = container.read(appStateProvider).undoDepth;
    expect(undoAfter, undoBefore);
  });

  test('setMediaAttachments: undo возвращает прежний список', () async {
    final id = await makeTask();
    await container.read(appStateProvider.notifier).refresh();
    const first = [MediaAttachment(alias: 'a', relPath: 'x.jpg')];
    const second = [
      MediaAttachment(alias: 'a', relPath: 'x.jpg'),
      MediaAttachment(alias: 'b', relPath: 'y.mp4'),
    ];
    await container.read(appStateProvider.notifier).setMediaAttachments(id, first);
    await container.read(appStateProvider.notifier).setMediaAttachments(id, second);
    await container.read(appStateProvider.notifier).undo();
    final state = container.read(appStateProvider);
    final row = state.rows.firstWhere((r) => r.note.id == id);
    final parsed = parseAttachments(row.attrs[FieldCodes.mediaAttachments]);
    expect(parsed, first);
  });
}