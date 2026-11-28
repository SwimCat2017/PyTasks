// Виджет-тесты блока «Файлы» редактора (файловый менеджер).
//
// Покрывают:
//   • блок показывает панели от папки задачи (код 21);
//   • включение блока у задачи без папки пишет код 21 (первый алиас);
//   • навигация панели пишет позицию панели (код 26/27) сразу;
//   • скрепка в панели пишет «Закреплено» задачи (код 24);
//   • кнопка «Галерея» открывает полноэкранную галерею папки активной
//     панели; выход из неё переводит эту панель в папку галереи;
//   • якорь: папка + признак «Галерея» (коды 21 и 23) одной группой,
//     повторное нажатие снимает признак, обе панели видят якорь.
//
// Диска нет: FakeFolderGateway + NativeDatabase.memory() + кэш-заглушка.

import 'dart:io' show Directory;
import 'dart:typed_data' show Uint8List;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:py_tasks2/core/db/app_database.dart' show AppDatabase, FieldCodes;
import 'package:py_tasks2/core/db/folder_alias_repository.dart'
    show FolderAliasRepository;
import 'package:py_tasks2/core/external/external_gateway.dart'
    show ExternalEntry, FakeFolderGateway;
import 'package:py_tasks2/core/media/media_attachments.dart'
    show MediaAttachment;
import 'package:py_tasks2/core/media/media_cache.dart';
import 'package:py_tasks2/core/media/media_types.dart' show MediaKind;
import 'package:py_tasks2/state/app_state.dart'
    show
        appDatabaseProvider,
        appStateProvider,
        externalGatewayProvider,
        folderAliasRepositoryProvider;
import 'package:py_tasks2/state/media_providers.dart' show mediaCacheProvider;
import 'package:py_tasks2/ui/appearance.dart' show AppAppearance;
import 'package:py_tasks2/ui/files/files_block.dart';
import 'package:py_tasks2/ui/media/media_gallery_screen.dart';
import 'package:py_tasks2/ui/media/media_thumb.dart';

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

/// Значки скрепки В ПУТИ панелей (у кнопок размер другой).
int _anchorMarks(WidgetTester tester) => tester
    .widgetList<Icon>(find.byIcon(Icons.attach_file))
    .where((i) => i.size == AppAppearance.anchorPathIconSize)
    .length;

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late FolderAliasRepository aliases;
  late FakeFolderGateway gateway;

  ExternalEntry _folder(String name) => ExternalEntry(
        name: name,
        isFolder: true,
        size: 0,
        modified: DateTime(2026, 1, 1),
      );

  ExternalEntry _file(String name, {int size = 10}) => ExternalEntry(
        name: name,
        isFolder: false,
        size: size,
        modified: DateTime(2026, 1, 1),
      );

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    final root = p.join('/books');
    gateway = FakeFolderGateway(
      folders: {
        root: [
          _folder('shelf1'),
          _folder('shelf2'),
          _file('readme.txt'),
          _file('cover.jpg'),
        ],
        p.join(root, 'shelf1'): [
          _file('a.txt'),
          _file('b.txt'),
        ],
      },
      files: {
        p.join(root, 'readme.txt'): 'hello'.codeUnits,
        p.join(root, 'cover.jpg'): [1, 2, 3],
        p.join(root, 'shelf1', 'a.txt'): 'aaa'.codeUnits,
        p.join(root, 'shelf1', 'b.txt'): 'bbb'.codeUnits,
      },
    );
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        externalGatewayProvider.overrideWithValue(gateway),
        mediaCacheProvider.overrideWith((ref) async => _NoopCache()),
      ],
    );
    aliases = container.read(folderAliasRepositoryProvider);
    addTearDown(container.dispose);
    addTearDown(db.close);
    addTearDown(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);
  });

  Future<void> prepareAlias([String name = 'books']) async {
    await aliases.create(name);
    await aliases.setPath(name, p.join('/$name'));
  }

  Future<int> newTask() async {
    final app = container.read(appStateProvider.notifier);
    await app.init();
    await app.createNote();
    return container.read(appStateProvider).rows.first.note.id;
  }

  Map<int, String> attrsOf(int id) => container
      .read(appStateProvider)
      .rows
      .firstWhere((r) => r.note.id == id)
      .attrs;

  Future<void> pumpBlock(WidgetTester tester, int noteId) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: FilesBlock(noteId: noteId)),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();
  }

  testWidgets('менеджер: переключатель и панели от папки задачи',
      (tester) async {
    await prepareAlias();
    final id = await newTask();
    await container.read(appStateProvider.notifier).setExternalFolder(id, 'books');

    await pumpBlock(tester, id);

    // Переключатель вида (иконки 30×30) и две панели (ширина 800 >= 700).
    expect(find.byTooltip('Файловый менеджер'), findsOneWidget);
    expect(find.byTooltip('Галерея'), findsOneWidget);
    expect(find.text('shelf1'), findsNWidgets(2));
    // Код 21 уже был — блок его не переписывает.
    expect(attrsOf(id)[FieldCodes.externalFolder], 'books');
  });

  testWidgets('включение блока у задачи без папки пишет код 21',
      (tester) async {
    await prepareAlias();
    final id = await newTask();
    expect(attrsOf(id)[FieldCodes.externalFolder], isNull);

    await pumpBlock(tester, id);

    expect(attrsOf(id)[FieldCodes.externalFolder], 'books');
  });

  testWidgets('навигация панели пишет позицию (код 26)', (tester) async {
    await prepareAlias();
    final id = await newTask();
    final app = container.read(appStateProvider.notifier);
    await app.setExternalFolder(id, 'books');

    await pumpBlock(tester, id);
    await tester.tap(find.text('shelf1').first);
    await tester.pumpAndSettle();

    expect(app.filePanelPathOf(id, 0), 'books/shelf1');
  });

  testWidgets('скрепка пишет «Закреплено» задачи (код 24)', (tester) async {
    await prepareAlias();
    final id = await newTask();
    final app = container.read(appStateProvider.notifier);
    await app.setExternalFolder(id, 'books');

    await pumpBlock(tester, id);
    // Обе панели стоят в books: скрепки только у файлов, папки
    // shelf1/shelf2 — без скрепок. Порядок строк: папки, затем файлы по
    // имени (cover.jpg, readme.txt) — первая скрепка у cover.jpg в левой
    // панели. Кнопки-скрепки «Галереи» в шапках — не в счёте.
    expect(find.byTooltip('Закрепить'), findsNWidgets(4));
    await tester.tap(find.byTooltip('Закрепить').first);
    await tester.pumpAndSettle();

    expect(
      app.favoriteFilesOf(id),
      const [MediaAttachment(alias: 'books', relPath: 'cover.jpg')],
    );
  });

  testWidgets('кнопка «Галерея» открывает полноэкранную галерею',
      (tester) async {
    await prepareAlias();
    final id = await newTask();
    final app = container.read(appStateProvider.notifier);
    await app.setExternalFolder(id, 'books');

    await pumpBlock(tester, id);
    // Прежней кнопки-режима «Галерея» больше нет, действие одноимённое.
    expect(find.byTooltip('Файловый менеджер'), findsOneWidget);
    expect(find.byTooltip('Галерея'), findsOneWidget);
    expect(find.byTooltip('Галерея на весь экран'), findsNothing);

    await tester.tap(find.byTooltip('Галерея'));
    await tester.pumpAndSettle();

    // Открылся отдельный экран: папка активной (левой) панели — books,
    // в ней единственный медиа-файл cover.jpg (readme.txt — не медиа).
    expect(find.byType(MediaGalleryScreen), findsOneWidget);
    expect(find.byType(MediaThumb), findsOneWidget);
  });

  testWidgets('галерея открывается из папки активной панели', (tester) async {
    await prepareAlias();
    final id = await newTask();
    final app = container.read(appStateProvider.notifier);
    await app.setExternalFolder(id, 'books');

    await pumpBlock(tester, id);
    // Правую панель — внутрь shelf1; она же становится активной.
    await tester.tap(find.text('shelf1').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Галерея'));
    await tester.pumpAndSettle();

    // Галерея стоит в books/shelf1 (путь в шапке), медиа там нет.
    expect(find.byType(MediaGalleryScreen), findsOneWidget);
    expect(find.text('shelf1'), findsOneWidget);
    expect(find.text('пусто'), findsOneWidget);
  });

  testWidgets('якорь в панели: папка и тип задачи (коды 21 и 23)',
      (tester) async {
    await prepareAlias();
    final id = await newTask();
    final app = container.read(appStateProvider.notifier);
    await app.setExternalFolder(id, 'books');

    await pumpBlock(tester, id);
    // Обе панели стоят в books: кнопок «Сделать «Галереей»» две.
    expect(find.byTooltip('Сделать «Галереей»'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Сделать «Галереей»').first);
    await tester.pumpAndSettle();

    expect(attrsOf(id)[FieldCodes.externalFolder], 'books');
    expect(attrsOf(id)[FieldCodes.mediaGallery], '1');
    expect(app.isGalleryOf(id), isTrue);
    // Якорь виден в обеих панелях: кнопки предлагают снять признак.
    expect(find.byTooltip('Снять «Галерею»'), findsNWidgets(2));
    expect(_anchorMarks(tester), 2);
  });

  testWidgets('якорь в панели: повторное нажатие снимает «Галерею»',
      (tester) async {
    await prepareAlias();
    final id = await newTask();
    final app = container.read(appStateProvider.notifier);
    await app.setExternalFolder(id, 'books');

    await pumpBlock(tester, id);
    await tester.tap(find.byTooltip('Сделать «Галереей»').first);
    await tester.pumpAndSettle();
    expect(app.isGalleryOf(id), isTrue);
    expect(_anchorMarks(tester), 2);

    await tester.tap(find.byTooltip('Снять «Галерею»').first);
    await tester.pumpAndSettle();

    // Папка задачи остаётся, признак «Галерея» снят.
    expect(attrsOf(id)[FieldCodes.externalFolder], 'books');
    expect(attrsOf(id)[FieldCodes.mediaGallery], isNull);
    expect(app.isGalleryOf(id), isFalse);
    // Значки якоря в путях обеих панелей пропали.
    expect(_anchorMarks(tester), 0);
    expect(find.byTooltip('Снять «Галерею»'), findsNothing);
  });

  testWidgets('якорь обновляет вторую панель, если он есть в её пути',
      (tester) async {
    await prepareAlias();
    final id = await newTask();
    final app = container.read(appStateProvider.notifier);
    await app.setExternalFolder(id, 'books');

    await pumpBlock(tester, id);
    // Правую панель — внутрь shelf1 (books/shelf1).
    await tester.tap(find.text('shelf1').last);
    await tester.pumpAndSettle();

    // Якорь ставим левой панелью (она в books).
    await tester.tap(find.byTooltip('Сделать «Галереей»').first);
    await tester.pumpAndSettle();

    // Значок якоря — у «books» в обеих панелях (левая стоит в books,
    // правая — в books/shelf1: якорь есть в её пути).
    expect(_anchorMarks(tester), 2);
  });

  testWidgets('якорь в галерее ставит и снимает «Галерею» задачи',
      (tester) async {
    await prepareAlias();
    final id = await newTask();
    final app = container.read(appStateProvider.notifier);
    await app.setExternalFolder(id, 'books');

    await pumpBlock(tester, id);
    await tester.tap(find.byTooltip('Галерея'));
    await tester.pumpAndSettle();

    // В шапке галереи кнопка якоря — одна (панели под маршрутом скрыты).
    await tester.tap(find.byTooltip('Сделать «Галереей»'));
    await tester.pumpAndSettle();
    expect(attrsOf(id)[FieldCodes.externalFolder], 'books');
    expect(attrsOf(id)[FieldCodes.mediaGallery], '1');
    expect(find.byTooltip('Снять «Галерею»'), findsOneWidget);

    await tester.tap(find.byTooltip('Снять «Галерею»'));
    await tester.pumpAndSettle();
    expect(attrsOf(id)[FieldCodes.mediaGallery], isNull);
  });

  testWidgets('выход из галереи переводит панель в её папку',
      (tester) async {
    await prepareAlias();
    final id = await newTask();
    final app = container.read(appStateProvider.notifier);
    await app.setExternalFolder(id, 'books');

    await pumpBlock(tester, id);
    // Активной делаем ПРАВУЮ панель: тап по файлу в ней.
    await tester.tap(find.text('cover.jpg').last);
    await tester.pumpAndSettle();
    expect(app.filePanelPathOf(id, 1), 'books/cover.jpg');

    await tester.tap(find.byTooltip('Галерея'));
    await tester.pumpAndSettle();
    expect(find.byType(MediaGalleryScreen), findsOneWidget);

    // В галерее — внутрь папки shelf1 и назад.
    await tester.tap(find.text('shelf1'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();

    // Обновилась именно правая панель (из неё открывали), левая не тронута.
    expect(app.filePanelPathOf(id, 1), 'books/shelf1');
    expect(app.filePanelPathOf(id, 0), isNull);
    // Правая панель показывает содержимое shelf1 (a.txt → «a»).
    expect(find.text('a'), findsOneWidget);
  });
}
