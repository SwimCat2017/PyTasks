import 'dart:convert' show utf8;
import 'dart:io' show Directory;
import 'dart:typed_data' show Uint8List;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/db/app_database.dart'
    show AppDatabase, FieldCodes, FilesStatesCompanion;
import 'package:py_tasks2/core/external/external_gateway.dart'
    show ExternalEntry, ExternalFolderGateway, FakeFolderGateway;
import 'package:py_tasks2/core/media/media_cache.dart';
import 'package:py_tasks2/core/media/media_types.dart';
import 'package:py_tasks2/state/app_state.dart' show appDatabaseProvider;
import 'package:py_tasks2/ui/media/media_thumb.dart';
import 'package:py_tasks2/ui/media/media_preview_row.dart';
import 'package:py_tasks2/ui/reader_screen.dart';

ExternalEntry _file(String name, {int size = 4, int mtimeMs = 100}) =>
    ExternalEntry(
      name: name, isFolder: false, size: size,
      modified: DateTime.fromMillisecondsSinceEpoch(mtimeMs),
    );

/// Кэш-заглушка: диск не трогает, read → null. Нужен, чтобы testWidgets
/// (FakeAsync) не зависал на реальном I/O внутри MediaThumb.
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

void main() {
  late MediaCache cache;
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    cache = _NoopCache();
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> pump(WidgetTester tester, {
    required Map<int, String> attrs,
    ExternalFolderGateway? gateway,
    String? galleryRootAbs,
  }) async {
    final gw = gateway ?? FakeFolderGateway();
    final abs = galleryRootAbs ?? '/abs';

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              child: MediaPreviewRow(
                attrs: attrs,
                gateway: gw,
                aliasPathResolver: (alias) async =>
                    alias == 'photos' ? abs : null,
                cache: cache,
                // Путь фиктивный: с _NoopCache реальный файл не
                // читается, а _readImageBytes для '/nonexistent'
                // вернёт null без зависаний (быстрая проверка exists).
                pathFor: (s) => '/nonexistent/${s.relPath}',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('нет медиа — пусто', (tester) async {
    await pump(tester, attrs: const {});
    expect(find.byType(MediaThumb), findsNothing);
  });

  testWidgets('галерея без файлов — пусто', (tester) async {
    await pump(
      tester,
      attrs: {
        FieldCodes.mediaGallery: '1',
        FieldCodes.externalFolder: 'photos',
      },
      gateway: FakeFolderGateway(folders: {'/abs': const []}),
    );
    expect(find.byType(MediaThumb), findsNothing);
  });

  testWidgets('галерея с картинками — все влезают (колонки без ограничения)',
      (tester) async {
    // Файлов 3, ограничения по колонкам нет (настройка пуста) — по
    // ширине влезают все три.
    await pump(
      tester,
      attrs: {
        FieldCodes.mediaGallery: '1',
        FieldCodes.externalFolder: 'photos',
      },
      gateway: FakeFolderGateway(folders: {
        '/abs': [_file('a.png'), _file('b.png'), _file('c.png')],
      }),
    );
    expect(find.byType(MediaThumb), findsNWidgets(3));
  });

  testWidgets('ограничение колонок у задачи — не больше него', (tester) async {
    await pump(
      tester,
      attrs: {
        FieldCodes.mediaGallery: '1',
        FieldCodes.externalFolder: 'photos',
        FieldCodes.mediaPreview: '{"cols":2}',
      },
      gateway: FakeFolderGateway(folders: {
        '/abs': [_file('a.png'), _file('b.png'), _file('c.png')],
      }),
    );
    expect(find.byType(MediaThumb), findsNWidgets(2));
  });

  testWidgets('showInList=false в override — превью не показывается',
      (tester) async {
    await pump(
      tester,
      attrs: {
        FieldCodes.mediaAttachments:
            '[{"alias":"a","relPath":"x.jpg"}]',
        FieldCodes.mediaPreview: '{"showInList":false}',
      },
    );
    expect(find.byType(MediaThumb), findsNothing);
  });

  testWidgets('per-task override cols=1 — одна ячейка', (tester) async {
    await pump(
      tester,
      attrs: {
        FieldCodes.mediaAttachments:
            '[{"alias":"a","relPath":"x.jpg"},'
            '{"alias":"a","relPath":"y.jpg"}]',
        FieldCodes.mediaPreview: '{"cols":1,"rows":1}',
      },
    );
    expect(find.byType(MediaThumb), findsOneWidget);
  });

  testWidgets('вложения: не-медиа показываются с подписью', (tester) async {
    await pump(
      tester,
      attrs: {
        FieldCodes.mediaAttachments:
            '[{"alias":"a","relPath":"readme.txt"},'
            '{"alias":"a","relPath":"x.jpg"}]',
      },
    );
    // Закреплённый txt больше не пропадает: ячейка с именем файла.
    expect(find.byType(MediaThumb), findsNWidgets(2));
    expect(find.text('readme.txt'), findsOneWidget);
  });

  testWidgets('вложения: непустое название из свойств важнее имени файла',
      (tester) async {
    final now = DateTime.now();
    await db.into(db.filesStates).insert(
          FilesStatesCompanion.insert(
            fileKey: 'a/readme.txt',
            fileHash: '',
            title: const Value('Моя книга'),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await pump(
      tester,
      attrs: {
        FieldCodes.mediaAttachments:
            '[{"alias":"a","relPath":"readme.txt"}]',
      },
    );
    // Название приезжает из базы отдельным шагом — даём кадр.
    await tester.pumpAndSettle();
    expect(find.text('Моя книга'), findsOneWidget);
    expect(find.text('readme.txt'), findsNothing);
  });

  testWidgets('тап по txt открывает читалку, а не заглушку с именем',
      (tester) async {
    final gw = FakeFolderGateway(files: {
      '/nonexistent/readme.txt': utf8.encode(
        'Первая строка.\n\nВторая строка.',
      ),
    });
    await pump(
      tester,
      attrs: {
        FieldCodes.mediaAttachments:
            '[{"alias":"a","relPath":"readme.txt"}]',
      },
      gateway: gw,
    );
    await tester.tap(find.byType(MediaThumb));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderScreen), findsOneWidget);
  });
}