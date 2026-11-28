// Виджет-тесты FilePropsScreen (фаза 6 плана медиа).
//
// Покрываем:
//   • вход (алиас, путь): загрузка строки ПО ОТПЕЧАТКУ — файл переехал
//     или переименован, свойства на месте;
//   • экран один для всех типов: «Открыть» — читалка у txt, полный
//     просмотр у картинки, плеер у видео, просмотр страниц у PDF, у
//     прочих файлов кнопки нет;
//   • правка звёзд/названия/описания пишется одной операцией журнала;
//   • картинке можно поставить звёзды и описание (критерий плана).
//
// Диска нет: FakeFolderGateway + NativeDatabase.memory().

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:py_tasks2/core/db/app_database.dart' show AppDatabase, OpTypes;
import 'package:py_tasks2/core/external/external_gateway.dart'
    show FakeFolderGateway;
import 'package:py_tasks2/core/external/external_open_result.dart'
    show ExternalOpenFailure, ExternalOpenResult;
import 'package:py_tasks2/core/external/files_state_store.dart'
    show FilesStateStore;
import 'package:py_tasks2/state/app_state.dart'
    show appDatabaseProvider, externalGatewayProvider;
import 'package:py_tasks2/state/external_open_settings.dart'
    show
        ExternalOpenSettings,
        ExternalOpenSettingsNotifier,
        externalFileOpenerProvider,
        externalOpenSettingsProvider;
import 'package:py_tasks2/state/media_providers.dart'
    show aliasPathResolverProvider;
import 'package:py_tasks2/ui/file_props_screen.dart';
import 'package:py_tasks2/ui/reader_screen.dart' show ReaderScreen;

/// Настройка «Внешнее открытие» с готовым списком: Notifier.build
/// синхронный, поэтому в тестах состояние задаётся подменой notifier'а,
/// а не чтением из базы.
class _PresetExternalOpenSettings extends ExternalOpenSettingsNotifier {
  _PresetExternalOpenSettings(this.initial);

  final ExternalOpenSettings initial;

  @override
  ExternalOpenSettings build() => initial;
}

void main() {
  late AppDatabase db;
  late FilesStateStore store;
  late FakeFolderGateway gateway;

  // Пути строим через p.join — как ExternalTree (на Windows '\').
  final root = p.join('/books');

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = FilesStateStore(db);
    addTearDown(db.close);
    gateway = FakeFolderGateway(
      files: {
        p.join(root, 'cover.jpg'): [1, 2, 3, 4],
        p.join(root, 'book.txt'): 'книга'.codeUnits,
        p.join(root, 'doc.pdf'): [9, 9, 9],
        p.join(root, 'notes.dat'): [7],
        p.join(root, 'clip.mp4'): [5, 5, 5],
        p.join(root, 'archive', 'moved.jpg'): [1, 2, 3, 4],
      },
    );
  });

  Future<void> pumpProps(
    WidgetTester tester, {
    required String alias,
    required String relPath,
    List<String> externalExtensions = const [],
    Future<ExternalOpenResult> Function(String path)? opener,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          externalGatewayProvider.overrideWithValue(gateway),
          // Полный путь — простым фейком: алиасов в базе нет, диск не
          // нужен. Провайдер разрешено переопределять в тестах экранов.
          // Собираем ПО СЕГМЕНТАМ, как ExternalTree.rootPathOf: иначе
          // подпуть остаётся с '/' внутри, а ключи FakeFolderGateway
          // собраны через p.join — на Windows это '\'.
          aliasPathResolverProvider.overrideWithValue(
            (aliasOrRef) async => p.joinAll([
              root,
              ...aliasOrRef.split('/').skip(1),
            ]),
          ),
          if (externalExtensions.isNotEmpty)
            externalOpenSettingsProvider.overrideWith(
              () => _PresetExternalOpenSettings(
                ExternalOpenSettings(externalExtensions.join('\n')),
              ),
            ),
          if (opener != null)
            externalFileOpenerProvider.overrideWithValue(opener),
        ],
        child: MaterialApp(
          home: FilePropsScreen(alias: alias, relPath: relPath),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('картинка: звёзды и описание сохраняются (по отпечатку)',
      (tester) async {
    await pumpProps(tester, alias: 'books', relPath: 'cover.jpg');

    // Кнопка «Открыть» — полноэкранный просмотр картинки.
    expect(find.text('Открыть'), findsOneWidget);
    expect(find.byIcon(Icons.fullscreen), findsOneWidget);

    await tester.tap(find.byIcon(Icons.star_border).at(3)); // 4 звезды
    await tester.enterText(find.byType(TextField).at(1), 'обложка книги');
    await tester.pumpAndSettle();

    // Уход с экрана — сохранение.
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    final row = await store.byKey('books/cover.jpg');
    expect(row, isNotNull);
    expect(row!.rating, 4);
    expect(row.description, 'обложка книги');
    // Идентичность — отпечаток, а не текст (картинка текста не имеет).
    expect(row.fileHash, startsWith('4:'));
  });

  testWidgets('txt: кнопка «Открыть» ведёт в читалку', (tester) async {
    await pumpProps(tester, alias: 'books', relPath: 'book.txt');
    expect(find.text('Открыть'), findsOneWidget);
    expect(find.byIcon(Icons.menu_book), findsOneWidget);
    expect(find.byIcon(Icons.fullscreen), findsNothing);
  });

  testWidgets('видео: кнопка «Открыть» ведёт в плеер', (tester) async {
    await pumpProps(tester, alias: 'books', relPath: 'clip.mp4');
    // Сама кнопка: тап открыл бы плеер (media_kit) — виджет-тест не тянет
    // нативную текстуру, поэтому проверяем только её наличие.
    expect(find.text('Открыть'), findsOneWidget);
    expect(find.byIcon(Icons.fullscreen), findsOneWidget);
  });

  testWidgets('PDF: кнопка «Открыть» ведёт в просмотр страниц',
      (tester) async {
    await pumpProps(tester, alias: 'books', relPath: 'doc.pdf');
    // Сама кнопка: тап открыл бы просмотр (pdfium) — виджет-тест не тянет
    // нативный рендер, поэтому проверяем только её наличие и значок.
    expect(find.text('Открыть'), findsOneWidget);
    expect(find.byIcon(Icons.picture_as_pdf_outlined), findsOneWidget);
  });

  testWidgets('прочие файлы: кнопки «Открыть» нет', (tester) async {
    await pumpProps(tester, alias: 'books', relPath: 'notes.dat');
    expect(find.text('Открыть'), findsNothing);
  });

  testWidgets('свойства находятся по отпечатку: файл переехал', (tester) async {
    // Файл был в корне: завели строку по настоящему отпечатку и записали
    // название, описание и оценку.
    final fp = (await gateway.fingerprintOf(p.join(root, 'cover.jpg')))!;
    await store.openFile(fileKey: 'books/cover.jpg', fileHash: fp.key);
    await store.setFileProps(
      'books/cover.jpg',
      title: 'Обложка',
      description: 'издание 2026',
      rating: 5,
    );

    // Тот же файл теперь в подпапке (содержимое не менялось).
    await pumpProps(tester, alias: 'books', relPath: 'archive/moved.jpg');

    expect(find.text('Обложка'), findsOneWidget);
    expect(find.text('издание 2026'), findsOneWidget);
    // Пять залитых звёзд, пустых нет.
    expect(find.byIcon(Icons.star), findsNWidgets(5));
    expect(find.byIcon(Icons.star_border), findsNothing);
  });

  testWidgets('название, описание и оценка — одна запись журнала',
      (tester) async {
    await pumpProps(tester, alias: 'books', relPath: 'cover.jpg');

    await tester.enterText(find.byType(TextField).first, 'Обложка');
    await tester.enterText(find.byType(TextField).at(1), 'описание');
    await tester.tap(find.byIcon(Icons.star_border).at(2)); // 3 звезды
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    final ops = await db.select(db.opJournal).get();
    expect(ops.length, 3);
    expect(ops.first.txId, ops.last.txId); // один Ctrl+Z на всё
    expect(
      ops.map((o) => o.opType).toSet(),
      {OpTypes.fileTitle, OpTypes.fileDescription, OpTypes.fileRating},
    );
  });

  // ── Внешнее открытие: список расширений важнее встроенного просмотра ──

  testWidgets('txt в списке: «Открыть» запускает внешнюю программу, а не '
      'читалку', (tester) async {
    final opened = <String>[];
    await pumpProps(
      tester,
      alias: 'books',
      relPath: 'book.txt',
      externalExtensions: const ['.txt'],
      opener: (path) async {
        opened.add(path);
        return const ExternalOpenResult.opened();
      },
    );

    // Значок — внешний запуск; встроенной читалки (книги) нет.
    expect(find.byIcon(Icons.open_in_new), findsOneWidget);
    expect(find.byIcon(Icons.menu_book), findsNothing);

    await tester.tap(find.text('Открыть'));
    await tester.pumpAndSettle();

    expect(opened, [p.join(root, 'book.txt')]);
    expect(find.byType(ReaderScreen), findsNothing);
  });

  testWidgets('прочий файл в списке: кнопка «Открыть» появляется',
      (tester) async {
    final opened = <String>[];
    await pumpProps(
      tester,
      alias: 'books',
      relPath: 'notes.dat',
      externalExtensions: const ['.dat'],
      opener: (path) async {
        opened.add(path);
        return const ExternalOpenResult.opened();
      },
    );

    expect(find.text('Открыть'), findsOneWidget);
    expect(find.byIcon(Icons.open_in_new), findsOneWidget);

    await tester.tap(find.text('Открыть'));
    await tester.pumpAndSettle();
    expect(opened, [p.join(root, 'notes.dat')]);
  });

  testWidgets('внешнее открытие не удалось — SnackBar с причиной',
      (tester) async {
    await pumpProps(
      tester,
      alias: 'books',
      relPath: 'notes.dat',
      externalExtensions: const ['.dat'],
      opener: (_) async =>
          const ExternalOpenResult.failed(ExternalOpenFailure.noHandler),
    );

    await tester.tap(find.text('Открыть'));
    await tester.pump(); // async-цепочка: сохранение, запуск, ошибка
    await tester.pump(const Duration(milliseconds: 300)); // показ плашки

    expect(find.textContaining('Нет программы'), findsOneWidget);
  });
}
