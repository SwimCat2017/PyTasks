// Тесты одной панели файлового менеджера (шаг 2).
//
// Покрывают:
//   • рендер стартовой папки (папки + файлы, корень алиаса);
//   • корень панели — список алиасов: вход по тапу, «вверх» из корня
//     алиаса обратно к списку;
//   • навигацию: войти в папку / на уровень выше / домой;
//   • открытие читалки по тапу на кольцо txt (ReaderScreen);
//   • выделение файла: подсветка, позиция «папка/файл» в onPathChanged,
//     папка — в onFolderChanged; восстановление выделения по старту;
//   • скрепку «Закрепить» (только у файлов; у папок слота нет) —
//     колбэк получает (alias, relPath), состояние — цвет и поворот
//     иконки (закреплена — чёрная и на 45° по часовой, свободная —
//     бледная вертикальная);
//   • двойной тап по строке файла — FilePropsScreen (свойства файла);
//   • состояния «папка недоступна», «пусто», «загрузка»;
//   • onPathChanged зовётся на каждый шаг навигации;
//   • имена файлов перечитываются с диска при входе в папку (и при
//     восстановлении позиции), кнопка «Обновить» — левее скрепки;
//   • fileKey txt-файла совпадает с normalizeFileKey — контракт
//     с читалкой и files_states (external_row.dart использует ту же
//     функцию, значит ключи совпадут).
//
// Всё через FakeFolderGateway (настоящий диск не трогаем) и
// NativeDatabase.memory() (без файлов на диске). Алиас 'books'
// заводится через FolderAliasRepository.create + setPath

import 'dart:math' as math;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:path/path.dart' as p;

import 'package:py_tasks2/core/db/app_database.dart' show AppDatabase;
import 'package:py_tasks2/core/db/folder_alias_repository.dart'
    show FolderAliasRepository;
import 'package:py_tasks2/core/external/external_gateway.dart'
    show ExternalEntry, FakeFolderGateway;
import 'package:py_tasks2/core/external/file_fingerprint.dart'
    show FileFingerprint;
import 'package:py_tasks2/core/external/files_state_store.dart'
    show FilesStateStore, normalizeFileKey;
import 'package:py_tasks2/core/files/favorites.dart' show FavoriteItem;
import 'package:py_tasks2/state/app_state.dart'
    show appDatabaseProvider, externalGatewayProvider;
import 'package:py_tasks2/ui/appearance.dart' show AppAppearance;
import 'package:py_tasks2/ui/file_props_screen.dart' show FilePropsScreen;
import 'package:py_tasks2/ui/files/file_panel.dart';
import 'package:py_tasks2/ui/reader_screen.dart' show ReaderScreen;

void main() {
  late AppDatabase db;
  late FolderAliasRepository repo;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    repo = FolderAliasRepository(db);
    addTearDown(db.close);
    addTearDown(() =>
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);
  });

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

  /// Фейковый шлюз: алиас books → /books. Внутри — папки и файлы.
  /// Ключи строятся через p.join: `ExternalTree.rootPathOf` использует
  /// `p.joinAll`, и на Windows пути приходят с `\`. Fake хранит ключи
  /// ровно в том виде, в каком их получит шлюз, — платформо-независимо.
  FakeFolderGateway buildGateway() {
    final root = p.join('/books'); // на Windows → \books
    final shelf1 = p.join(root, 'shelf1');
    final shelf2 = p.join(root, 'shelf2');
    return FakeFolderGateway(
      folders: {
        root: [
          _folder('shelf1'),
          _folder('shelf2'),
          _file('readme.txt'),
          _file('cover.jpg'),
        ],
        shelf1: [
          _file('a.txt', size: 100),
          _file('b.txt', size: 200),
        ],
        shelf2: [
          _file('c.txt', size: 300),
        ],
      },
      files: {
        p.join(root, 'readme.txt'): 'hello'.codeUnits,
        p.join(root, 'cover.jpg'): [1, 2, 3],
        p.join(shelf1, 'a.txt'): 'aaa'.codeUnits,
        p.join(shelf1, 'b.txt'): 'bbb'.codeUnits,
        p.join(shelf2, 'c.txt'): 'ccc'.codeUnits,
      },
    );
  }

  /// Завести алиас 'books' с путём /books. Папки /books в реальной ФС
  /// нет, но FakeFolderGateway про неё и так знает: главное — путь
  /// алиаса, а листинг идёт через шлюз.
  Future<void> prepareAlias() async {
    await repo.create('books');
    await repo.setPath('books', p.join('/books'));
  }

  Future<void> pumpPanel(
    WidgetTester tester, {
    required FakeFolderGateway gateway,
    String alias = 'books',
    String relPath = '',
    String folderValue = 'books',
    List<FavoriteItem> favorites = const [],
    String? anchor,
    bool active = false,
    VoidCallback? onActivated,
    void Function(String alias, String relPath)? onToggleFavorite,
    void Function(String alias, String relPath)? onPathChanged,
    void Function(String alias, String folderRel)? onFolderChanged,
    void Function(String alias, String folderRel)? onToggleAnchor,
    VoidCallback? onRefresh,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          externalGatewayProvider.overrideWithValue(gateway),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: FilePanel(
              alias: alias,
              relPath: relPath,
              folderValue: folderValue,
              favorites: favorites,
              anchor: anchor,
              active: active,
              onActivated: onActivated,
              onToggleFavorite: onToggleFavorite ?? (_, __) {},
              onPathChanged: onPathChanged ?? (_, __) {},
              onFolderChanged: onFolderChanged,
              onToggleAnchor: onToggleAnchor,
              onRefresh: onRefresh,
            ),
          ),
        ),
      ),
    );
    // Два кадра: первый — build, второй — листинг после postFrameCallback.
    await tester.pump();
    await tester.pumpAndSettle();
  }

  testWidgets('корень алиаса: папки, файлы, шапка', (tester) async {
    await prepareAlias();
    await pumpPanel(tester, gateway: buildGateway());

    // Шапка показывает значение кода 21.
    expect(find.text('books'), findsOneWidget);
    // Содержимое: две папки и два файла.
    expect(find.text('shelf1'), findsOneWidget);
    expect(find.text('shelf2'), findsOneWidget);
    expect(find.text('readme'), findsOneWidget); // BookRow отрезает .txt
    expect(find.text('cover.jpg'), findsOneWidget);
  });

  testWidgets('войти в папку, вернуться вверх', (tester) async {
    await prepareAlias();
    final pathLog = <(String, String)>[];
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      onPathChanged: (a, r) => pathLog.add((a, r)),
    );

    await tester.tap(find.text('shelf1'));
    await tester.pumpAndSettle();

    // Внутри: два txt-файла.
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsOneWidget);
    // В шапке — сегмент пути текущей папки (строки shelf1 в содержимом нет).
    expect(find.text('shelf1'), findsOneWidget);
    // Путь переехал.
    expect(pathLog.last, ('books', 'shelf1'));

    // Кнопка «вверх».
    await tester.tap(find.byIcon(Icons.arrow_upward));
    await tester.pumpAndSettle();

    expect(find.text('shelf1'), findsOneWidget);
    expect(find.text('shelf2'), findsOneWidget);
    expect(pathLog.last, ('books', ''));
  });

  testWidgets('вход в папку перечитывает имена с диска', (tester) async {
    await prepareAlias();
    final gateway = buildGateway();
    await pumpPanel(tester, gateway: gateway);

    // Заходим в shelf1 и возвращаемся: листинг shelf1 — уже в кэше.
    await tester.tap(find.text('shelf1'));
    await tester.pumpAndSettle();
    expect(find.text('a'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_upward));
    await tester.pumpAndSettle();

    // Внешняя программа переименовала файлы внутри shelf1.
    gateway.folders[p.join(p.join('/books'), 'shelf1')] = [
      _file('renamed.txt', size: 100),
    ];

    await tester.tap(find.text('shelf1'));
    await tester.pumpAndSettle();

    // Панель показала имена с диска, а не кэш сеанса.
    expect(find.text('renamed'), findsOneWidget);
    expect(find.text('a'), findsNothing);
    expect(find.text('b'), findsNothing);
  });

  testWidgets('восстановление позиции перечитывает папку', (tester) async {
    await prepareAlias();
    final gateway = buildGateway();
    await pumpPanel(tester, gateway: gateway);

    // Посетили shelf1 — листинг закэширован, вернулись в корень.
    await tester.tap(find.text('shelf1'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_upward));
    await tester.pumpAndSettle();

    // Внешняя программа заменила файлы в shelf1.
    gateway.folders[p.join(p.join('/books'), 'shelf1')] = [
      _file('fresh.txt', size: 100),
    ];

    // Хозяин вернул панель в shelf1 (как при открытии задачи).
    await pumpPanel(
      tester,
      gateway: gateway,
      relPath: 'shelf1',
      folderValue: 'books/shelf1',
    );

    expect(find.text('fresh'), findsOneWidget);
    expect(find.text('a'), findsNothing);
  });

  testWidgets('«вверх» из корня алиаса — к списку алиасов', (tester) async {
    await prepareAlias();
    final pathLog = <(String, String)>[];
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      onPathChanged: (a, r) => pathLog.add((a, r)),
    );

    // В корне алиаса «вверх» активна: это выход к списку алиасов.
    final upButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.arrow_upward),
    );
    expect(upButton.onPressed, isNotNull);

    await tester.tap(find.byIcon(Icons.arrow_upward));
    await tester.pumpAndSettle();

    // Список алиасов: шапка «алиасы», строка books.
    expect(find.text('алиасы'), findsOneWidget);
    expect(find.text('books'), findsOneWidget);
    expect(pathLog.last, ('', ''));

    // В корне (списке алиасов) «вверх» больше некуда.
    final upAtRoot = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.arrow_upward),
    );
    expect(upAtRoot.onPressed, isNull);
  });

  testWidgets('корень: список алиасов, тап входит в алиас', (tester) async {
    await prepareAlias();
    final pathLog = <(String, String)>[];
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      alias: '',
      relPath: '',
      folderValue: '',
      onPathChanged: (a, r) => pathLog.add((a, r)),
    );

    expect(find.text('алиасы'), findsOneWidget);
    expect(find.text('books'), findsOneWidget);
    // В корне показываются алиасы, а не содержимое папки.
    expect(find.text('shelf1'), findsNothing);
    expect(pathLog, isEmpty);

    await tester.tap(find.text('books'));
    await tester.pumpAndSettle();

    expect(find.text('books'), findsOneWidget); // шапка
    expect(find.text('shelf1'), findsOneWidget);
    expect(pathLog.last, ('books', ''));
  });

  testWidgets('стартовый подпуть: сразу показывается его содержимое',
      (tester) async {
    await prepareAlias();
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      relPath: 'shelf1',
      folderValue: 'books/shelf1',
    );

    // Шапка показывает путь сегментами: «books» / «shelf1», содержимое —
    // из shelf1.
    expect(find.text('books'), findsOneWidget);
    expect(find.text('shelf1'), findsOneWidget);
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsOneWidget);
    expect(find.text('shelf2'), findsNothing);
  });

  testWidgets('«домой» — всегда к списку алиасов', (tester) async {
    await prepareAlias();
    final pathLog = <(String, String)>[];
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      relPath: 'shelf1',
      folderValue: 'books/shelf1',
      onPathChanged: (a, r) => pathLog.add((a, r)),
    );

    // Ушли вверх (к корню алиаса)…
    await tester.tap(find.byIcon(Icons.arrow_upward));
    await tester.pumpAndSettle();
    expect(find.text('shelf2'), findsOneWidget);
    expect(pathLog.last, ('books', ''));

    // …а «домик» ведёт не в стартовую папку, а к списку алиасов.
    await tester.tap(find.byIcon(Icons.home));
    await tester.pumpAndSettle();
    expect(find.text('алиасы'), findsOneWidget);
    expect(find.text('books'), findsOneWidget);
    expect(pathLog.last, ('', ''));
  });

  testWidgets('тап на кольцо txt открывает ReaderScreen', (tester) async {
    await prepareAlias();
    await pumpPanel(tester, gateway: buildGateway());

    // Кольцо книги — иконка menu_book внутри строки readme.
    await tester.tap(find.byIcon(Icons.menu_book).first);
    await tester.pumpAndSettle();

    // ReaderScreen — отдельный маршрут; после открытия он должен быть.
    expect(find.byType(ReaderScreen), findsOneWidget);
  });

  testWidgets('одиночный тап по txt — выделение, не читалка', (tester) async {
    await prepareAlias();
    final pathLog = <(String, String)>[];
    final folderLog = <(String, String)>[];
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      onPathChanged: (a, r) => pathLog.add((a, r)),
      onFolderChanged: (a, f) => folderLog.add((a, f)),
    );

    await tester.tap(find.text('readme'));
    await tester.pumpAndSettle();

    expect(find.byType(ReaderScreen), findsNothing);
    // Позиция — с файлом, папка — без.
    expect(pathLog.last, ('books', 'readme.txt'));
    expect(folderLog.last, ('books', ''));
  });

  testWidgets('выделенный файл подсвечен и восстанавливается по старту',
      (tester) async {
    await prepareAlias();
    final pathLog = <(String, String)>[];
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      relPath: 'shelf1/b.txt',
      folderValue: 'books/shelf1',
      onPathChanged: (a, r) => pathLog.add((a, r)),
    );

    // Стартовый путь оказался файлом: панель открыла папку shelf1.
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsOneWidget);
    // Позицию при восстановлении панель не переписывает.
    expect(pathLog, isEmpty);

    // Строка b — с фоном выделения, строка a — без.
    final selected = tester.widget<Container>(
      find.ancestor(of: find.text('b'), matching: find.byType(Container)).first,
    );
    expect(selected.color, AppAppearance.selection);
    final plain = tester.widget<Container>(
      find.ancestor(of: find.text('a'), matching: find.byType(Container)).first,
    );
    expect(plain.color, isNull);
  });

  testWidgets('тап на нетекстовый файл ничего не открывает', (tester) async {
    await prepareAlias();
    await pumpPanel(tester, gateway: buildGateway());

    await tester.tap(find.text('cover.jpg'));
    await tester.pumpAndSettle();

    expect(find.byType(ReaderScreen), findsNothing);
    // Панель на месте.
    expect(find.text('cover.jpg'), findsOneWidget);
  });

  testWidgets('скрепка: только у файлов — папки не закрепляются',
      (tester) async {
    await prepareAlias();
    await pumpPanel(tester, gateway: buildGateway());

    // Порядок строк: папки shelf1, shelf2, затем файлы cover.jpg,
    // readme.txt. Скрепка — только у двух файлов (кнопка-скрепка
    // «Галереи» в шапке — не в счёте: у неё подсказка другая).
    expect(find.byTooltip('Закрепить'), findsNWidgets(2));
    expect(find.byTooltip('Сделать «Галереей»'), findsOneWidget);
  });

  testWidgets('скрепка: колбэк получает (alias, relPath) файла',
      (tester) async {
    await prepareAlias();
    final calls = <(String, String)>[];
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      onToggleFavorite: (a, r) => calls.add((a, r)),
    );

    // Первая скрепка файла — cover.jpg (файлы по алфавиту после папок).
    await tester.tap(find.byTooltip('Закрепить').first);
    await tester.pumpAndSettle();
    expect(calls, [('books', 'cover.jpg')]);
  });

  testWidgets('закреплённый файл: скрепка чёрная, повёрнутая, хинт «Открепить»',
      (tester) async {
    await prepareAlias();
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      favorites: const [
        FavoriteItem(alias: 'books', relPath: 'readme.txt'),
      ],
    );

    // Скрепки файлов — внутри подсказок «Закрепить»/«Открепить»
    // (кнопка-скрепка «Галереи» в шапке сюда не попадает).
    List<Icon> pinIcons(String tooltip) => tester
        .widgetList<Icon>(
          find.descendant(
            of: find.byTooltip(tooltip),
            matching: find.byIcon(Icons.attach_file),
          ),
        )
        .toList();

    final pinnedIcons = pinIcons('Открепить');
    final idleIcons = pinIcons('Закрепить');
    expect(pinnedIcons.length, 1);
    expect(idleIcons.length, 1);
    // Закреплённая — чёрная (accent), свободная — бледная (pinIdle).
    expect(pinnedIcons.first.color, AppAppearance.accent);
    expect(idleIcons.first.color, AppAppearance.pinIdle);

    // Закреплённая повёрнута на 45° по часовой, свободная — вертикально.
    final pinnedRotation = _rotationOf(tester, pinnedIcons.first);
    expect(
      pinnedRotation,
      closeTo(AppAppearance.pinPinnedAngle, 1e-9),
    );
    expect(_rotationOf(tester, idleIcons.first), 0);

    expect(find.byTooltip('Открепить'), findsOneWidget);
    expect(find.byTooltip('Закрепить'), findsOneWidget);
  });

  testWidgets('двойной тап по строке файла открывает свойства', (tester) async {
    await prepareAlias();
    await pumpPanel(tester, gateway: buildGateway());

    // Первый тап — выделение (сразу, без паузы двойного тапа).
    await tester.tap(find.text('cover.jpg'));
    await tester.pumpAndSettle();
    expect(find.byType(FilePropsScreen), findsNothing);
    // Второй тап подряд по той же строке — свойства файла.
    await tester.tap(find.text('cover.jpg'));
    await tester.pumpAndSettle();
    expect(find.byType(FilePropsScreen), findsOneWidget);
  });

  testWidgets('двойной тап по txt-строке тоже открывает свойства',
      (tester) async {
    await prepareAlias();
    await pumpPanel(tester, gateway: buildGateway());

    await tester.tap(find.text('readme'));
    await tester.pumpAndSettle();
    expect(find.byType(FilePropsScreen), findsNothing);
    await tester.tap(find.text('readme'));
    await tester.pumpAndSettle();
    expect(find.byType(FilePropsScreen), findsOneWidget);
  });

  testWidgets('папка недоступна: сообщение и повтор по тапу', (tester) async {
    await repo.create('books');
    await repo.setPath('books', p.join('/nowhere'));
    final gateway = FakeFolderGateway(folders: const {});

    await pumpPanel(tester, gateway: gateway);

    expect(find.text('Папка недоступна. Тап — повторить.'), findsOneWidget);
    // Повтор не должен падать (папки по-прежнему нет).
    await tester.tap(find.text('Папка недоступна. Тап — повторить.'));
    await tester.pumpAndSettle();
    expect(find.text('Папка недоступна. Тап — повторить.'), findsOneWidget);
  });

  testWidgets('пустая папка: сообщение', (tester) async {
    await repo.create('books');
    final empty = p.join('/empty');
    await repo.setPath('books', empty);
    final gateway = FakeFolderGateway(folders: {empty: const []});

    await pumpPanel(tester, gateway: gateway);

    expect(find.text('Папка пуста.'), findsOneWidget);
  });

  testWidgets('алиас не найден: сообщение', (tester) async {
    // Алиас 'books' не создан: панель должна честно сказать.
    final gateway = buildGateway();
    await pumpPanel(tester, gateway: gateway, alias: 'books');

    expect(
      find.text('Папка недоступна: алиас не найден или путь не выбран.'),
      findsOneWidget,
    );
  });

  testWidgets('fileKey txt совпадает с normalizeFileKey', (tester) async {
    await prepareAlias();
    // Ожидание: панель для /books/shelf1/a.txt внутри shelf1 соберёт
    // ключ normalizeFileKey('books', 'shelf1', 'a.txt') = 'books/shelf1/a.txt'.
    expect(
      normalizeFileKey('books', 'shelf1', 'a.txt'),
      'books/shelf1/a.txt',
    );

    // Проверим, что это тот же ключ, что панель реально отдаст в
    // ReaderScreen. Откроем книгу (кольцо строки a) и посмотрим fileKey.
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      relPath: 'shelf1',
      folderValue: 'books/shelf1',
    );

    await tester.tap(find.byIcon(Icons.menu_book).first);
    await tester.pumpAndSettle();

    final reader = tester.widget<ReaderScreen>(find.byType(ReaderScreen));
    expect(reader.fileKey, 'books/shelf1/a.txt');
    expect(reader.fileName, 'a.txt');
  });

  testWidgets('нетекстовые файлы в подпапке видны (без фильтров)',
      (tester) async {    await prepareAlias();
    final root = p.join('/books');
    final sub = p.join(root, 'sub');
    final gateway = FakeFolderGateway(
      folders: {
        root: [_folder('sub')],
        sub: [
          _file('a.txt'),
          _file('a.jpg'),
          _file('a.bin'),
        ],
      },
      files: {
        p.join(sub, 'a.txt'): 'x'.codeUnits,
        p.join(sub, 'a.jpg'): [1, 2, 3],
        p.join(sub, 'a.bin'): [4, 5, 6],
      },
    );
    await pumpPanel(tester, gateway: gateway);

    await tester.tap(find.text('sub'));
    await tester.pumpAndSettle();

    // Все три файла — в панели.
    expect(find.text('a'), findsOneWidget); // BookRow обрезает .txt
    expect(find.text('a.jpg'), findsOneWidget);
    expect(find.text('a.bin'), findsOneWidget);
  });

  testWidgets('шапка: путь сегментами, каждый кликабелен', (tester) async {
    await prepareAlias();
    final pathLog = <(String, String)>[];
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      relPath: 'shelf1',
      folderValue: 'books/shelf1',
      onPathChanged: (a, r) => pathLog.add((a, r)),
    );

    // Путь — отдельные куски («books» и «shelf1»), а не одна строка.
    expect(find.text('books'), findsOneWidget);
    expect(find.text('shelf1'), findsOneWidget);

    // Тап по «books» — переход в корень алиаса.
    await tester.tap(find.text('books'));
    await tester.pumpAndSettle();

    expect(pathLog.last, ('books', ''));
    expect(find.text('shelf2'), findsOneWidget); // содержимое корня
  });

  testWidgets('шапка: сегмент текущей папки тоже кликабелен (в себя)',
      (tester) async {
    await prepareAlias();
    final pathLog = <(String, String)>[];
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      relPath: 'shelf1',
      folderValue: 'books/shelf1',
      onPathChanged: (a, r) => pathLog.add((a, r)),
    );

    // Переход в себя — не действие: записи позиции нет, панель на месте.
    await tester.tap(find.text('shelf1'));
    await tester.pumpAndSettle();

    expect(pathLog, isEmpty);
    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('активная панель: шапка затенена, путь чёрный', (tester) async {
    await prepareAlias();
    await pumpPanel(tester, gateway: buildGateway(), active: true);

    final header = tester.widget<Container>(
      find
          .ancestor(
            of: find.text('books'),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(header.color, AppAppearance.selection);
    expect(
      tester.widget<Text>(find.text('books')).style?.color,
      AppAppearance.accent,
    );
  });

  testWidgets('неактивная панель: шапка без затенения, путь серый',
      (tester) async {
    await prepareAlias();
    await pumpPanel(tester, gateway: buildGateway());

    final header = tester.widget<Container>(
      find
          .ancestor(
            of: find.text('books'),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(header.color, isNull);
    expect(
      tester.widget<Text>(find.text('books')).style?.color,
      AppAppearance.textSecondary,
    );
  });

  testWidgets('тап по панели сообщает об активации', (tester) async {
    await prepareAlias();
    var activated = 0;
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      onActivated: () => activated++,
    );

    await tester.tap(find.text('shelf1'));
    await tester.pumpAndSettle();

    expect(activated, greaterThan(0));
  });

  testWidgets('якорь: кнопка в шапке отдаёт текущую папку', (tester) async {
    await prepareAlias();
    final calls = <(String, String)>[];
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      relPath: 'shelf1',
      folderValue: 'books/shelf1',
      onToggleAnchor: (a, f) => calls.add((a, f)),
    );

    await tester.tap(find.byTooltip('Сделать «Галереей»'));
    await tester.pumpAndSettle();

    // Папка без выделенного файла — якорь ставится на папку.
    expect(calls, [('books', 'shelf1')]);
  });

  testWidgets('якорь: в пути значок у папки-«Галереи»', (tester) async {
    await prepareAlias();
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      relPath: 'shelf1',
      folderValue: 'books/shelf1',
      anchor: 'books/shelf1',
    );

    final marks = tester
        .widgetList<Icon>(find.byIcon(Icons.attach_file))
        .where((i) => i.size == AppAppearance.anchorPathIconSize)
        .toList();
    expect(marks.length, 1);
    // Закреплённая папка — скрепка под 45° по часовой.
    expect(
      _rotationOf(tester, marks.first),
      closeTo(AppAppearance.pinPinnedAngle, 1e-9),
    );
    expect(find.byTooltip('Снять «Галерею»'), findsOneWidget);
  });

  testWidgets('якорь: значок и у папки-предка в пути', (tester) async {
    await prepareAlias();
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      relPath: 'shelf1',
      folderValue: 'books/shelf1',
      anchor: 'books',
    );

    final marks = tester
        .widgetList<Icon>(find.byIcon(Icons.attach_file))
        .where((i) => i.size == AppAppearance.anchorPathIconSize);
    expect(marks.length, 1); // у сегмента «books»
    // Текущая папка — не «Галерея»: кнопка ставит признак.
    expect(find.byTooltip('Сделать «Галереей»'), findsOneWidget);
  });

  testWidgets('корень: кнопка якоря недоступна', (tester) async {
    await prepareAlias();
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      alias: '',
      relPath: '',
      folderValue: '',
    );

    final anchorButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.attach_file),
    );
    expect(anchorButton.onPressed, isNull);
  });

  // ── Кнопка «Обновить» ──────────────────────────────────────────────────

  testWidgets('«Обновить» перечитывает текущую папку', (tester) async {
    await prepareAlias();
    final gateway = buildGateway();
    await pumpPanel(
      tester,
      gateway: gateway,
      relPath: 'shelf1',
      folderValue: 'books/shelf1',
    );
    expect(find.text('a'), findsOneWidget);

    gateway.folders[p.join(p.join('/books'), 'shelf1')] = [
      _file('fresh.txt'),
    ];

    await tester.tap(find.byTooltip('Обновить'));
    await tester.pumpAndSettle();

    expect(find.text('fresh'), findsOneWidget);
    expect(find.text('a'), findsNothing);
  });

  testWidgets('«Обновить» левее скрепки и отдаётся хозяину', (tester) async {
    await prepareAlias();
    var refreshes = 0;
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      onRefresh: () => refreshes++,
    );

    // Иконка стоит левее скрепки-«Галереи» в шапке панели.
    final refresh = find.byTooltip('Обновить');
    final anchorButton = find.byTooltip('Сделать «Галереей»');
    expect(refresh, findsOneWidget);
    expect(
      tester.getCenter(refresh).dx,
      lessThan(tester.getCenter(anchorButton).dx),
    );

    // С хозяином панель сама листинг не перечитывает — это его работа
    // (он обновляет обе панели).
    await tester.tap(refresh);
    await tester.pumpAndSettle();
    expect(refreshes, 1);
  });

  testWidgets('корень: «Обновить» перечитывает имена алиасов',
      (tester) async {
    await prepareAlias();
    await pumpPanel(
      tester,
      gateway: buildGateway(),
      alias: '',
      relPath: '',
      folderValue: '',
    );
    expect(find.text('books'), findsOneWidget);
    expect(find.text('photos'), findsNothing);

    await repo.create('photos');
    await tester.tap(find.byTooltip('Обновить'));
    await tester.pumpAndSettle();

    expect(find.text('photos'), findsOneWidget);
  });

  // ── Звёзды в панели (фаза 6) ────────────────────────────────────────────

  testWidgets('звёзды видны у ЛЮБОГО файла: книга и картинка одинаково',
      (tester) async {
    await prepareAlias();
    final store = FilesStateStore(db);
    await store.openFile(fileKey: 'books/readme.txt', fileHash: 'fp-readme');
    await store.setRating('books/readme.txt', 3);
    await store.openFile(fileKey: 'books/cover.jpg', fileHash: 'fp-cover');
    await store.setRating('books/cover.jpg', 2);

    await pumpPanel(tester, gateway: buildGateway());

    // Один и тот же виджет звёзд и никаких исключений по типу: 3 + 2
    // залитых звезды — у книги и у картинки (только показ).
    expect(find.byIcon(Icons.star), findsNWidgets(5));
  });

  testWidgets('панель не читает головы файлов: только строки files_states',
      (tester) async {
    await prepareAlias();
    final gateway = _CountingGateway(
      folders: buildGateway().folders,
      files: buildGateway().files,
    );
    await pumpPanel(tester, gateway: gateway);

    expect(gateway.fingerprints, 0);
  });

  testWidgets('правка звёзд в свойствах видна в панели (картинка)',
      (tester) async {
    await prepareAlias();
    await pumpPanel(tester, gateway: buildGateway());
    expect(find.byIcon(Icons.star), findsNothing);

    // Двойной тап по строке — свойства файла (как в тестах выше).
    await tester.tap(find.text('cover.jpg'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('cover.jpg'));
    await tester.pumpAndSettle();
    expect(find.byType(FilePropsScreen), findsOneWidget);

    // Четыре звезды (пустые — контурные) и назад: сохранение + bump.
    await tester.tap(find.byIcon(Icons.star_border).at(3));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.byType(FilePropsScreen), findsNothing);
    expect(find.byIcon(Icons.star), findsNWidgets(4));
  });
}

/// Шлюз-счётчик: считает чтения отпечатков. Панель звёзд головы файлов
/// не читает — счётчик должен остаться нулевым.
class _CountingGateway extends FakeFolderGateway {
  _CountingGateway({super.folders, super.files});

  int fingerprints = 0;

  @override
  Future<FileFingerprint?> fingerprintOf(String path) {
    fingerprints++;
    return super.fingerprintOf(path);
  }
}

/// Угол поворота иконки в радианах: ближайший Transform-предок (скрепка
/// панели заворачивается в Transform.rotate, матрица — поворот вокруг Z).
double _rotationOf(WidgetTester tester, Icon icon) {
  final transform = tester.widget<Transform>(
    find
        .ancestor(
          of: find.byWidget(icon),
          matching: find.byType(Transform),
        )
        .first,
  );
  final m = transform.transform.storage;
  return math.atan2(m[1], m[0]);
}