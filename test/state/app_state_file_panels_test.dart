// Тесты AppState: пути панелей (коды 26/27) и «избранное» (код 24).
//
// Покрывают:
//   • filePanelPathOf → null по умолчанию;
//   • setFilePanelPath сохраняет, читает, нормализует;
//   • «не изменилось» — не действие (undoDepth не растёт);
//   • «..» нормализация возвращает null → строка удаляется;
//   • toggleFavoriteFile добавляет/убирает;
//   • favoriteFilesOf и mediaAttachmentsOf читают одно и то же
//     (переиспользование кода 24);
//   • одна транзакция → один Ctrl+Z отменяет всё изменение.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart' show AppDatabase, FieldCodes;
import 'package:py_tasks2/core/media/media_attachments.dart'
    show MediaAttachment;
import 'package:py_tasks2/state/app_state.dart'
    show appDatabaseProvider, appStateProvider;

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

  Future<int> initAndCreateNote() async {
    final app = container.read(appStateProvider.notifier);
    await app.init();
    await app.createNote();
    final s = container.read(appStateProvider);
    return s.rows.first.note.id;
  }

  test('filePanelPathOf: null по умолчанию', () async {
    final id = await initAndCreateNote();
    final app = container.read(appStateProvider.notifier);
    expect(app.filePanelPathOf(id, 0), isNull);
    expect(app.filePanelPathOf(id, 1), isNull);
  });

  test('setFilePanelPath: сохраняет, читает, нормализует', () async {
    final id = await initAndCreateNote();
    final app = container.read(appStateProvider.notifier);

    await app.setFilePanelPath(id, 0, 'books/shelf1');
    await app.setFilePanelPath(id, 1, 'photos/2026');

    expect(app.filePanelPathOf(id, 0), 'books/shelf1');
    expect(app.filePanelPathOf(id, 1), 'photos/2026');
  });

  test('setFilePanelPath: «\\\\» и пробелы нормализуются', () async {
    final id = await initAndCreateNote();
    final app = container.read(appStateProvider.notifier);

    await app.setFilePanelPath(id, 0, '  books\\\\shelf1  ');
    expect(app.filePanelPathOf(id, 0), 'books/shelf1');
  });

  test('setFilePanelPath: не изменилось — не действие', () async {
    final id = await initAndCreateNote();
    final app = container.read(appStateProvider.notifier);
    await app.setFilePanelPath(id, 0, 'books');
    final undoDepthBefore = container.read(appStateProvider).undoDepth;

    await app.setFilePanelPath(id, 0, 'books');
    final undoDepthAfter = container.read(appStateProvider).undoDepth;

    expect(undoDepthAfter, undoDepthBefore,
        reason: 'то же значение — не действие');
  });

  test('setFilePanelPath: «..» — недопустимо, строка удаляется', () async {
    final id = await initAndCreateNote();
    final app = container.read(appStateProvider.notifier);
    await app.setFilePanelPath(id, 0, 'books/shelf1');
    expect(app.filePanelPathOf(id, 0), 'books/shelf1');

    // «..» → normalizeExternalFolder вернёт null → строка удаляется.
    await app.setFilePanelPath(id, 0, 'books/../x');
    expect(app.filePanelPathOf(id, 0), isNull);
  });

  test('setFilePanelPath: null стирает', () async {
    final id = await initAndCreateNote();
    final app = container.read(appStateProvider.notifier);
    await app.setFilePanelPath(id, 0, 'books');
    await app.setFilePanelPath(id, 0, null);
    expect(app.filePanelPathOf(id, 0), isNull);
  });

  test('filePanelLeft/Right — независимые атрибуты', () async {
    final id = await initAndCreateNote();
    final app = container.read(appStateProvider.notifier);
    await app.setFilePanelPath(id, 0, 'books');
    await app.setFilePanelPath(id, 1, 'photos');
    final row = container.read(appStateProvider).rows
        .firstWhere((r) => r.note.id == id);
    expect(row.attrs[FieldCodes.filePanelLeft], 'books');
    expect(row.attrs[FieldCodes.filePanelRight], 'photos');
  });

  test('clearFiles стирает папку, галерею и пути панелей', () async {
    final id = await initAndCreateNote();
    final app = container.read(appStateProvider.notifier);
    await app.setExternalFolder(id, 'books');
    await app.setFilePanelPath(id, 0, 'books/shelf1');
    await app.setFilePanelPath(id, 1, 'books/shelf2');
    await app.setMediaGallery(id, true);

    await app.clearFiles(id);

    final row = container.read(appStateProvider).rows
        .firstWhere((r) => r.note.id == id);
    expect(row.attrs[FieldCodes.externalFolder], isNull);
    expect(row.attrs[FieldCodes.mediaGallery], isNull);
    expect(row.attrs[FieldCodes.filePanelLeft], isNull);
    expect(row.attrs[FieldCodes.filePanelRight], isNull);
    expect(app.filePanelPathOf(id, 0), isNull);
    expect(app.filePanelPathOf(id, 1), isNull);
  });

  test('toggleFavoriteFile: добавление и удаление', () async {
    final id = await initAndCreateNote();
    final app = container.read(appStateProvider.notifier);

    const item = MediaAttachment(alias: 'books', relPath: 'readme.txt');
    await app.toggleFavoriteFile(id, item);
    expect(app.favoriteFilesOf(id), [item]);

    await app.toggleFavoriteFile(id, item);
    expect(app.favoriteFilesOf(id), isEmpty);
  });

  test('favoriteFilesOf == mediaAttachmentsOf (переиспользование 24)',
      () async {
    final id = await initAndCreateNote();
    final app = container.read(appStateProvider.notifier);

    const item = MediaAttachment(alias: 'books', relPath: 'a.txt');
    await app.toggleFavoriteFile(id, item);

    expect(app.favoriteFilesOf(id), app.mediaAttachmentsOf(id));
    expect(app.favoriteFilesOf(id), [item]);
  });

  test('toggleFavoriteFile: одна транзакция, один Ctrl+Z', () async {
    final id = await initAndCreateNote();
    final app = container.read(appStateProvider.notifier);

    const a = MediaAttachment(alias: 'books', relPath: 'a.txt');
    const b = MediaAttachment(alias: 'books', relPath: 'b.txt');
    await app.toggleFavoriteFile(id, a);
    await app.toggleFavoriteFile(id, b);
    expect(app.favoriteFilesOf(id), [a, b]);

    // Одна отмена — последний toggle (b), не оба.
    await app.undo();
    expect(app.favoriteFilesOf(id), [a]);
  });
}