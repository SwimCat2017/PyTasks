// ─────────────────────────────────────────────────────────────────────────
// media_preview_row_in_task_row_test.dart — интеграция MediaPreviewRow
// в TaskRow: галерея и вложения показывают тумбнейлы, обычные задачи — нет.
//
// Переопределяем mediaCacheProvider на _NoopCache (диск не трогаем),
// externalGatewayProvider — на FakeFolderGateway, aliasPathResolver —
// на простую функцию.
//
// Задача теста — не «как нарисован тумбнейл» (это media_thumb_test), а
// «TaskRow встроил MediaPreviewRow тогда и только тогда, когда надо».
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert' show base64Decode;
import 'dart:io' show Directory;
import 'dart:typed_data' show Uint8List;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart'
    show
        AppDatabase,
        FieldCodes,
        NoteAttributesCompanion,
        NotesCompanion;
import 'package:py_tasks2/core/external/external_gateway.dart'
    show ExternalEntry, FakeFolderGateway;
import 'package:py_tasks2/core/media/media_cache.dart';
import 'package:py_tasks2/core/media/media_types.dart';
import 'package:py_tasks2/state/app_state.dart'
    show
        UiTask,
        appDatabaseProvider,
        appStateProvider,
        drawingPreviewStoreProvider,
        externalGatewayProvider;
import 'package:py_tasks2/state/media_providers.dart'
    show aliasPathResolverProvider, mediaCacheProvider;
import 'package:py_tasks2/ui/drag_controller.dart';
import 'package:py_tasks2/ui/media/drawing_preview_row.dart';
import 'package:py_tasks2/ui/media/justified_preview.dart';
import 'package:py_tasks2/ui/media/media_thumb.dart';
import 'package:py_tasks2/ui/task_row.dart';

/// Кэш-заглушка (как в других media-тестах) — диск не трогаем.
class _NoopCache extends MediaCache {
  _NoopCache() : super(root: Directory('.'));

  @override
  Future<Uint8List?> read({
    required String alias,
    required String relPath,
    required int size,
    required int mtimeMs,
    required MediaKind kind,
    required int bucket,
  }) async => null;

  @override
  Future<void> save({
    required String alias,
    required String relPath,
    required int size,
    required int mtimeMs,
    required MediaKind kind,
    required int bucket,
    required Uint8List bytes,
  }) async {}
}

ExternalEntry _file(String name) => ExternalEntry(
      name: name,
      isFolder: false,
      size: 4,
      modified: DateTime.fromMillisecondsSinceEpoch(100),
    );

/// Собрать ProviderContainer с фейками (кэш-заглушка, фейк-шлюз,
/// простой резолвер путей). Вынесено в топ-уровень: в main() локальная
/// функция не видна до объявления, а setUp зовёт её раньше.
ProviderContainer _buildContainer(
  AppDatabase db,
  FakeFolderGateway gateway,
  MediaCache cache,
) {
  return ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      mediaCacheProvider.overrideWith((ref) async => cache),
      externalGatewayProvider.overrideWithValue(gateway),
      aliasPathResolverProvider.overrideWithValue(
        (aliasOrRef) async => '/abs/$aliasOrRef',
      ),
    ],
  );
}

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late FakeFolderGateway gateway;
  late MediaCache cache;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    gateway = FakeFolderGateway();
    cache = _NoopCache();
    container = _buildContainer(db, gateway, cache);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  /// Валидный PNG 1×1 — превьюшка рисунка декодируется настоящим Image.
  final png1x1 = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhf'
    'DwAChwGA60e6kgAAAABJRU5ErkJggg==',
  );

  /// Создать задачу напрямую через drift + записать атрибуты.
  /// UUID — уникальный на задачу (16 байт), чтобы вставить без коллизий.
  Future<int> makeTask({
    required String title,
    Map<int, String> attrs = const {},
  }) async {
    final now = DateTime.now();
    final uuid = Uint8List(16)
      ..[0] = now.millisecondsSinceEpoch & 0xFF
      ..[1] = (now.millisecondsSinceEpoch >> 8) & 0xFF
      ..[2] = (now.millisecondsSinceEpoch >> 16) & 0xFF
      ..[3] = (now.millisecondsSinceEpoch >> 24) & 0xFF
      ..[4] = now.microsecondsSinceEpoch & 0xFF;
    final id = await db.into(db.notes).insert(
          NotesCompanion.insert(
            uuid: uuid,
            createdAt: now,
            updatedAt: now,
            title: Value(title),
          ),
        );
    for (final e in attrs.entries) {
      await db.into(db.noteAttributes).insert(
            NoteAttributesCompanion.insert(
              noteId: id,
              fieldCode: e.key,
              value: e.value,
            ),
          );
    }
    return id;
  }

  /// Загрузить UiTask по id.
  Future<UiTask> loadUiTask(int id) async {
    await container.read(appStateProvider.notifier).refresh();
    final rows = container.read(appStateProvider).rows;
    for (final r in rows) {
      if (r.note.id == id) return r;
    }
    throw StateError('UiTask id=$id не найден в state.rows');
  }

  DragController _drag() => DragController(
        listKey: GlobalKey(),
        scrollController: ScrollController(),
        viewportRect: () => Rect.zero,
        appStateGetter: () => container.read(appStateProvider.notifier),
      );

  Future<void> pumpRow(
    WidgetTester tester,
    UiTask task, {
    required DragController drag,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: TaskRow(
              task: task,
              isSelected: false,
              isEditing: false,
              dragController: drag,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('обычная задача — превью-виджетов нет', (tester) async {
    final id = await makeTask(title: 'Обычная');
    final task = await loadUiTask(id);
    final drag = _drag();
    addTearDown(drag.dispose);
    await pumpRow(tester, task, drag: drag);
    expect(find.byType(JustifiedPreview), findsNothing);
    expect(find.byType(MediaThumb), findsNothing);
  });

  testWidgets('галерея с файлами — превью показано', (tester) async {
    // Пересобираем контейнер с готовым gateway (папки на месте).
    container.dispose();
    gateway = FakeFolderGateway(folders: {
      '/abs/photos': [_file('a.png'), _file('b.png')],
    });
    container = _buildContainer(db, gateway, cache);

    final id = await makeTask(
      title: 'Галерея',
      attrs: {
        FieldCodes.mediaGallery: '1',
        FieldCodes.externalFolder: 'photos',
      },
    );
    final task = await loadUiTask(id);
    final drag = _drag();
    addTearDown(drag.dispose);
    await pumpRow(tester, task, drag: drag);

    expect(find.byType(JustifiedPreview), findsOneWidget);
    expect(find.byType(MediaThumb), findsNWidgets(2));
  });

  testWidgets('закреплённый txt — превью с именем файла', (tester) async {
    final id = await makeTask(
      title: 'С книгой',
      attrs: {
        FieldCodes.mediaAttachments:
            '[{"alias":"a","relPath":"readme.txt"}]',
      },
    );
    final task = await loadUiTask(id);
    final drag = _drag();
    addTearDown(drag.dispose);
    await pumpRow(tester, task, drag: drag);

    // Файл без превью не исчезает из дерева: ячейка с именем.
    expect(find.byType(MediaThumb), findsOneWidget);
    expect(find.text('readme.txt'), findsOneWidget);
  });

  testWidgets('порядок: закреплённый рисунок → файлы → галерея',
      (tester) async {
    container.dispose();
    gateway = FakeFolderGateway(folders: {
      '/abs/photos': [_file('a.png')],
    });
    container = _buildContainer(db, gateway, cache);

    final id = await makeTask(
      title: 'Рисунок и медиа',
      attrs: {
        FieldCodes.drawing: 'сцена',
        FieldCodes.drawingPinned: '1',
        FieldCodes.mediaGallery: '1',
        FieldCodes.externalFolder: 'photos',
        FieldCodes.mediaAttachments:
            '[{"alias":"photos","relPath":"pinned.jpg"}]',
      },
    );
    final task = await loadUiTask(id);
    await container
        .read(drawingPreviewStoreProvider)
        .savePreview(task.note.uuid, png1x1);

    final drag = _drag();
    addTearDown(drag.dispose);
    await pumpRow(tester, task, drag: drag);
    await tester.pump(); // превьюшка рисунка приезжает из кэша

    expect(find.byType(DrawingPreviewRow), findsOneWidget);
    expect(find.byType(Image), findsAtLeastNWidgets(1));
    expect(find.byType(JustifiedPreview), findsOneWidget);

    // Файл — раньше медиа папки-«Галереи».
    final preview =
        tester.widget<JustifiedPreview>(find.byType(JustifiedPreview));
    expect(preview.specs.map((s) => s.name).toList(), ['pinned.jpg', 'a.png']);

    // Рисунок — выше медиа в той же строке.
    expect(
      tester.getTopLeft(find.byType(DrawingPreviewRow)).dy,
      lessThan(tester.getTopLeft(find.byType(JustifiedPreview)).dy),
    );
  });

  testWidgets('незакреплённый рисунок в строке не показывается',
      (tester) async {
    final id = await makeTask(
      title: 'Без скрепки',
      attrs: {FieldCodes.drawing: 'сцена'},
    );
    final task = await loadUiTask(id);
    await container
        .read(drawingPreviewStoreProvider)
        .savePreview(task.note.uuid, png1x1);

    final drag = _drag();
    addTearDown(drag.dispose);
    await pumpRow(tester, task, drag: drag);

    expect(find.byType(DrawingPreviewRow), findsNothing);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('showInList=false — превью не показано', (tester) async {
    final id = await makeTask(
      title: 'Скрыть',
      attrs: {
        FieldCodes.mediaAttachments:
            '[{"alias":"a","relPath":"x.jpg"}]',
        FieldCodes.mediaPreview: '{"showInList":false}',
      },
    );
    final task = await loadUiTask(id);
    final drag = _drag();
    addTearDown(drag.dispose);
    await pumpRow(tester, task, drag: drag);
    expect(find.byType(MediaThumb), findsNothing);
  });
}