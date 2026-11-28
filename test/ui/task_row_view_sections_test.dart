// ─────────────────────────────────────────────────────────────────────────
// task_row_view_sections_test.dart — разделы задачи в строке дерева и
// переключатели «Вид»: рисунок, «Закреплено», «Медиа», календарь, таймер.
//
// Проверяем именно гейты строки: параметр вида у задачи ('1'/'0') решает,
// строится ли раздел. Как нарисован раздел — забота его собственных тестов.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io' show Directory;
import 'dart:typed_data' show Uint8List;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/calendar/task_calendar.dart';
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
import 'package:py_tasks2/core/timer/task_timer.dart';
import 'package:py_tasks2/core/view/view_elements.dart' show ViewFieldCodes;
import 'package:py_tasks2/state/app_state.dart'
    show
        UiTask,
        appDatabaseProvider,
        appStateProvider,
        externalGatewayProvider;
import 'package:py_tasks2/state/media_providers.dart'
    show aliasPathResolverProvider, mediaCacheProvider;
import 'package:py_tasks2/state/timer_quick_visibility.dart'
    show timerQuickVisibilityProvider;
import 'package:py_tasks2/ui/calendar/task_calendar_row.dart';
import 'package:py_tasks2/ui/drag_controller.dart';
import 'package:py_tasks2/ui/media/drawing_preview_row.dart';
import 'package:py_tasks2/ui/media/justified_preview.dart';
import 'package:py_tasks2/ui/task_row.dart';
import 'package:py_tasks2/ui/timer/task_timer_row.dart';

/// Кэш-заглушка: диск не трогаем.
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

  /// Создать задачу напрямую через drift + записать атрибуты.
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

  Future<UiTask> loadUiTask(int id) async {
    await container.read(appStateProvider.notifier).refresh();
    for (final r in container.read(appStateProvider).rows) {
      if (r.note.id == id) return r;
    }
    throw StateError('UiTask id=$id не найден в state.rows');
  }

  DragController drag() => DragController(
        listKey: GlobalKey(),
        scrollController: ScrollController(),
        viewportRect: () => Rect.zero,
        appStateGetter: () => container.read(appStateProvider.notifier),
      );

  Future<void> pumpRow(WidgetTester tester, UiTask task) async {
    final d = drag();
    addTearDown(d.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: TaskRow(
              task: task,
              isSelected: false,
              isEditing: false,
              dragController: d,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Рисунок', () {
    const pinnedDrawing = {
      FieldCodes.drawing: 'сцена',
      FieldCodes.drawingPinned: '1',
    };

    testWidgets('показывается без переопределения', (tester) async {
      final id = await makeTask(title: 'X', attrs: pinnedDrawing);
      await pumpRow(tester, await loadUiTask(id));
      expect(find.byType(DrawingPreviewRow), findsOneWidget);
    });

    testWidgets('«скрыть» у задачи прячет раздел', (tester) async {
      final id = await makeTask(
        title: 'X',
        attrs: {...pinnedDrawing, ViewFieldCodes.showDrawing: '0'},
      );
      await pumpRow(tester, await loadUiTask(id));
      expect(find.byType(DrawingPreviewRow), findsNothing);
    });
  });

  group('Закреплено и медиа', () {
    const mediaAttrs = {
      FieldCodes.mediaGallery: '1',
      FieldCodes.externalFolder: 'photos',
      FieldCodes.mediaAttachments:
          '[{"alias":"photos","relPath":"pinned.jpg"}]',
    };

    List<String> previewNames(WidgetTester tester) {
      final preview =
          tester.widget<JustifiedPreview>(find.byType(JustifiedPreview));
      return preview.specs.map((s) => s.name).toList();
    }

    setUp(() {
      // Пересобираем контейнер под готовый шлюз с папкой галереи.
      container.dispose();
      gateway = FakeFolderGateway(folders: {
        '/abs/photos': [_file('a.png')],
      });
      container = _buildContainer(db, gateway, cache);
    });

    testWidgets('оба источника видны по умолчанию', (tester) async {
      final id = await makeTask(title: 'X', attrs: mediaAttrs);
      await pumpRow(tester, await loadUiTask(id));
      expect(previewNames(tester), ['pinned.jpg', 'a.png']);
    });

    testWidgets('«Закреплено» скрыто — остаётся галерея', (tester) async {
      final id = await makeTask(
        title: 'X',
        attrs: {...mediaAttrs, ViewFieldCodes.showPinned: '0'},
      );
      await pumpRow(tester, await loadUiTask(id));
      expect(previewNames(tester), ['a.png']);
    });

    testWidgets('«Медиа» скрыто — остаются закреплённые файлы',
        (tester) async {
      final id = await makeTask(
        title: 'X',
        attrs: {...mediaAttrs, ViewFieldCodes.showMedia: '0'},
      );
      await pumpRow(tester, await loadUiTask(id));
      expect(previewNames(tester), ['pinned.jpg']);
    });

    testWidgets('оба скрыты — блока превью нет', (tester) async {
      final id = await makeTask(
        title: 'X',
        attrs: {
          ...mediaAttrs,
          ViewFieldCodes.showPinned: '0',
          ViewFieldCodes.showMedia: '0',
        },
      );
      await pumpRow(tester, await loadUiTask(id));
      expect(find.byType(JustifiedPreview), findsNothing);
    });
  });

  group('Календарь', () {
    testWidgets('показывается и скрывается переключателем', (tester) async {
      final calendarJson = taskCalendarToJson(
        const TaskCalendarSettings(enabled: true),
      );

      final id = await makeTask(
        title: 'X',
        attrs: {FieldCodes.calendar: calendarJson},
      );
      await pumpRow(tester, await loadUiTask(id));
      expect(find.byType(TaskCalendarRow), findsOneWidget);

      final hiddenId = await makeTask(
        title: 'Y',
        attrs: {
          FieldCodes.calendar: calendarJson,
          ViewFieldCodes.showCalendar: '0',
        },
      );
      await pumpRow(tester, await loadUiTask(hiddenId));
      expect(find.byType(TaskCalendarRow), findsNothing);
    });
  });

  group('Таймер', () {
    testWidgets('показывается и скрывается переключателем', (tester) async {
      final timerJson = taskTimerToJson(
        const TaskTimerSettings(enabled: true),
      );

      final id = await makeTask(
        title: 'X',
        attrs: {FieldCodes.timer: timerJson},
      );
      await pumpRow(tester, await loadUiTask(id));
      expect(find.byType(TaskTimerRow), findsOneWidget);

      final hiddenId = await makeTask(
        title: 'Y',
        attrs: {
          FieldCodes.timer: timerJson,
          ViewFieldCodes.showTimer: '0',
        },
      );
      await pumpRow(tester, await loadUiTask(hiddenId));
      expect(find.byType(TaskTimerRow), findsNothing);
    });

    testWidgets('скрытый таймер виден, пока его помнит быстрое действие',
        (tester) async {
      final timerJson = taskTimerToJson(
        const TaskTimerSettings(enabled: true),
      );
      final id = await makeTask(
        title: 'X',
        attrs: {
          FieldCodes.timer: timerJson,
          ViewFieldCodes.showTimer: '0',
        },
      );
      final task = await loadUiTask(id);

      container.read(timerQuickVisibilityProvider.notifier).show(id);
      await pumpRow(tester, task);
      expect(find.byType(TaskTimerRow), findsOneWidget);

      // Сброс/выключение свойства снимают флаг — раздел снова скрыт.
      container.read(timerQuickVisibilityProvider.notifier).hide(id);
      await tester.pumpAndSettle();
      expect(find.byType(TaskTimerRow), findsNothing);
    });
  });
}
