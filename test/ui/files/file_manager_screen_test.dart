// Тесты экрана файлового менеджера (шаг 3).
//
// Покрывают:
//   • адаптив: ширина >= 700 — две панели рядом, иначе — одна;
//   • свайп между левой и правой панелью в однопанельном режиме;
//   • что обе панели независимы: путь левой ≠ путь правой;
//   • «домой» и «вверх» не задевают вторую панель;
//   • звёздочка: onToggleFavorite получает правильную сторону;
//   • смена пути: onPathChanged получает (side, alias, relPath);
//   • «Обновить» в одной панели перечитывает папки обеих (вторая панель
//     обновляется и когда она в другой папке);
//   • смена стартовых путей из хоста (didUpdateWidget) применяется.
//
// Стартовые пути панелей передаются в конструктор (не через AppState),
// поэтому тест не требует ни noteId, ни атрибутов задачи. Всё через
// FakeFolderGateway + NativeDatabase.memory().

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
import 'package:py_tasks2/core/files/favorites.dart' show FavoriteItem;
import 'package:py_tasks2/state/app_state.dart'
    show appDatabaseProvider, externalGatewayProvider;
import 'package:py_tasks2/ui/appearance.dart' show AppAppearance;
import 'package:py_tasks2/ui/files/file_manager_screen.dart'
    show FileManagerScreen, FilePanelSide;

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

  /// Шлюз: два алиаса (books и photos). У каждого — пара папок и файлов.
  FakeFolderGateway buildGateway() {
    final booksRoot = p.join('/books');
    final photosRoot = p.join('/photos');
    return FakeFolderGateway(
      folders: {
        booksRoot: [
          _folder('shelf1'),
          _folder('shelf2'),
          _file('readme.txt'),
        ],
        photosRoot: [
          _folder('2026'),
          _file('cover.jpg'),
        ],
        p.join(booksRoot, 'shelf1'): [
          _file('a.txt'),
          _file('b.txt'),
        ],
        p.join(booksRoot, 'shelf2'): [
          _file('c.txt'),
        ],
        p.join(photosRoot, '2026'): [
          _file('01.jpg'),
        ],
      },
      files: {
        p.join(booksRoot, 'readme.txt'): 'hello'.codeUnits,
        p.join(booksRoot, 'shelf1', 'a.txt'): 'aaa'.codeUnits,
        p.join(booksRoot, 'shelf1', 'b.txt'): 'bbb'.codeUnits,
        p.join(booksRoot, 'shelf2', 'c.txt'): 'ccc'.codeUnits,
        p.join(photosRoot, 'cover.jpg'): [1, 2, 3],
        p.join(photosRoot, '2026', '01.jpg'): [9, 8, 7],
      },
    );
  }

  Future<void> prepareAliases() async {
    await repo.create('books');
    await repo.setPath('books', p.join('/books'));
    await repo.create('photos');
    await repo.setPath('photos', p.join('/photos'));
  }

  /// Обёртка: MaterialApp + Size-controlled Scaffold. Ширину задаём
  /// через MediaQuery — LayoutBuilder у менеджера прочитает её.
  Future<void> pumpManager(
    WidgetTester tester, {
    required FakeFolderGateway gateway,
    required (String, String) left,
    required (String, String) right,
    List<FavoriteItem> favorites = const [],
    String? anchor,
    void Function(FilePanelSide, String, String)? onToggleFavorite,
    void Function(FilePanelSide, String, String)? onPathChanged,
    void Function(String, String)? onToggleAnchor,
    void Function(FilePanelSide)? onActiveSideChanged,
    double width = 1000,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          externalGatewayProvider.overrideWithValue(gateway),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: FileManagerScreen(
              initialLeft: left,
              initialRight: right,
              favorites: favorites,
              anchor: anchor,
              onToggleAnchor: onToggleAnchor,
              onActiveSideChanged: onActiveSideChanged,
              onToggleFavorite: onToggleFavorite ?? (_, __, ___) {},
              onPathChanged: onPathChanged ?? (_, __, ___) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();
  }

  testWidgets('ширина >= 700: две панели рядом', (tester) async {
    await prepareAliases();
    await pumpManager(
      tester,
      gateway: buildGateway(),
      left: ('books', ''),
      right: ('photos', ''),
      width: AppAppearance.adaptiveTwoPanelWidth + 100,
    );

    // В обеих панелях видны их шапки.
    expect(find.text('books'), findsOneWidget);
    expect(find.text('photos'), findsOneWidget);
    // И содержимое обеих.
    expect(find.text('shelf1'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    // Свайпа нет — PageView не построен.
    expect(find.byType(PageView), findsNothing);
  });

  testWidgets('ширина < 700: одна панель + свайп', (tester) async {
    await prepareAliases();
    await pumpManager(
      tester,
      gateway: buildGateway(),
      left: ('books', ''),
      right: ('photos', ''),
      width: 400,
    );

    // В кадре — левая панель.
    expect(find.text('books'), findsOneWidget);
    expect(find.text('shelf1'), findsOneWidget);
    // Правой панели в кадре нет (за краем PageView).
    expect(find.text('photos'), findsNothing);
    expect(find.text('2026'), findsNothing);
    // PageView есть.
    expect(find.byType(PageView), findsOneWidget);
  });

  testWidgets('свайп влево переключает на правую панель', (tester) async {
    await prepareAliases();
    await pumpManager(
      tester,
      gateway: buildGateway(),
      left: ('books', ''),
      right: ('photos', ''),
      width: 400,
    );

    // Свайп влево — на правую панель.
    await tester.fling(
      find.byType(PageView),
      const Offset(-400, 0),
      800,
    );
    await tester.pumpAndSettle();

    expect(find.text('photos'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    // Левая панель «за краем».
    expect(find.text('shelf1'), findsNothing);
  });

  testWidgets('обе панели независимы: путь левой ≠ путь правой',
      (tester) async {
    await prepareAliases();
    final pathLog = <(FilePanelSide, String, String)>[];
    await pumpManager(
      tester,
      gateway: buildGateway(),
      left: ('books', ''),
      right: ('photos', ''),
      width: AppAppearance.adaptiveTwoPanelWidth + 100,
      onPathChanged: (s, a, r) => pathLog.add((s, a, r)),
    );

    // В левой панели — тап по shelf1.
    // Находим shelf1 и тапаем; он есть только в левой (в photos папки
    // «shelf1» нет, а «2026» — только справа).
    await tester.tap(find.text('shelf1'));
    await tester.pumpAndSettle();

    expect(pathLog.last, (FilePanelSide.left, 'books', 'shelf1'));
    // Левая панель теперь внутри shelf1.
    expect(find.text('a'), findsOneWidget);
    // Правая панель не тронута — её 2026 и cover.jpg на месте.
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('cover.jpg'), findsOneWidget);
  });

  testWidgets('«домой» в правой панели не трогает левую', (tester) async {
    await prepareAliases();
    final pathLog = <(FilePanelSide, String, String)>[];
    await pumpManager(
      tester,
      gateway: buildGateway(),
      left: ('books', ''),
      right: ('photos', '2026'),
      width: AppAppearance.adaptiveTwoPanelWidth + 100,
      onPathChanged: (s, a, r) => pathLog.add((s, a, r)),
    );

    // Правая панель в 2026 — виден 01.jpg.
    expect(find.text('01.jpg'), findsOneWidget);

    // В правой жмём «вверх» (единственная видимая «вверх» на правой
    // панели? — нет, их две: у левой и правой). Возьмём последнюю.
    // Кнопки в шапке: [home, up]. В левой up disabled, в правой — активна.
    final ups = find.byIcon(Icons.arrow_upward);
    expect(ups, findsNWidgets(2));
    // Тапаем во вторую (правая панель).
    await tester.tap(ups.last);
    await tester.pumpAndSettle();

    expect(pathLog.last, (FilePanelSide.right, 'photos', ''));
    // Левая панель по-прежнему в корне books.
    expect(find.text('shelf1'), findsOneWidget);
  });

  testWidgets('скрепка: onToggleFavorite получает сторону', (tester) async {
    await prepareAliases();
    final calls = <(FilePanelSide, String, String)>[];
    await pumpManager(
      tester,
      gateway: buildGateway(),
      left: ('books', ''),
      right: ('photos', ''),
      width: AppAppearance.adaptiveTwoPanelWidth + 100,
      onToggleFavorite: (s, a, r) => calls.add((s, a, r)),
    );

    // Скрепки только у файлов: в левой — readme.txt (папки shelf1,
    // shelf2 без скрепки), в правой — cover.jpg (2026 — папка).
    // Порядок: сначала левая панель целиком (в Row), затем правая.
    final pins = find.byTooltip('Закрепить');
    expect(pins, findsNWidgets(2));
    // Свободные скрепки — бледные (pinIdle): закреплённых нет.
    final pinIcons = tester
        .widgetList<Icon>(
          find.descendant(of: pins, matching: find.byIcon(Icons.attach_file)),
        )
        .toList();
    expect(pinIcons.length, 2);
    expect(
      pinIcons.every((i) => i.color == AppAppearance.pinIdle),
      isTrue,
    );

    // Первая скрепка — readme.txt (левая панель).
    await tester.tap(pins.first);
    await tester.pumpAndSettle();
    expect(calls.last, (FilePanelSide.left, 'books', 'readme.txt'));

    // Последняя скрепка — cover.jpg (правая панель).
    await tester.tap(pins.last);
    await tester.pumpAndSettle();
    expect(calls.last, (FilePanelSide.right, 'photos', 'cover.jpg'));
  });

  testWidgets('стартовые пути применяются (в двухпанельном режиме)',
      (tester) async {
    await prepareAliases();
    await pumpManager(
      tester,
      gateway: buildGateway(),
      left: ('books', 'shelf1'),
      right: ('photos', '2026'),
      width: AppAppearance.adaptiveTwoPanelWidth + 100,
    );

    // Содержимое обеих стартовых папок видно сразу.
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsOneWidget);
    expect(find.text('01.jpg'), findsOneWidget);
  });

  testWidgets('закреплённые файлы: акцентные скрепки в панелях',
      (tester) async {
    await prepareAliases();
    await pumpManager(
      tester,
      gateway: buildGateway(),
      left: ('books', ''),
      right: ('photos', ''),
      width: AppAppearance.adaptiveTwoPanelWidth + 100,
      favorites: const [
        FavoriteItem(alias: 'books', relPath: 'readme.txt'),
        FavoriteItem(alias: 'photos', relPath: 'cover.jpg'),
      ],
    );

    // По одной акцентной скрепке в каждой панели (файлы закреплены).
    final pins = tester
        .widgetList<Icon>(
          find.descendant(
            of: find.byTooltip('Открепить'),
            matching: find.byIcon(Icons.attach_file),
          ),
        )
        .toList();
    expect(pins.length, 2);
    expect(
      pins.where((i) => i.color == AppAppearance.accent).length,
      2,
    );
  });

  // ── Активная панель и якорь ────────────────────────────────────────────

  /// Шапка панели с путём [alias] — ближайший Container (у него цвет).
  Container headerOf(WidgetTester tester, String alias) => tester.widget<Container>(
        find
            .ancestor(
              of: find.text(alias),
              matching: find.byType(Container),
            )
            .first,
      );

  testWidgets('активная панель: шапка выделена, тап меняет активную',
      (tester) async {
    await prepareAliases();
    final activeLog = <FilePanelSide>[];
    await pumpManager(
      tester,
      gateway: buildGateway(),
      left: ('books', ''),
      right: ('photos', ''),
      width: AppAppearance.adaptiveTwoPanelWidth + 100,
      onActiveSideChanged: (s) => activeLog.add(s),
    );

    // По умолчанию активна левая.
    expect(headerOf(tester, 'books').color, AppAppearance.selection);
    expect(headerOf(tester, 'photos').color, isNull);

    // Тап по правой панели — активной становится она.
    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();

    expect(headerOf(tester, 'books').color, isNull);
    expect(headerOf(tester, 'photos').color, AppAppearance.selection);
    expect(activeLog.last, FilePanelSide.right);
  });

  testWidgets('якорь: значок у папки-«Галереи» в пути другой панели',
      (tester) async {
    await prepareAliases();
    await pumpManager(
      tester,
      gateway: buildGateway(),
      left: ('books', ''),
      right: ('photos', '2026'),
      width: AppAppearance.adaptiveTwoPanelWidth + 100,
      anchor: 'photos',
    );

    // Якорь «photos» есть только в правой панели (photos / 2026).
    final marks = tester
        .widgetList<Icon>(find.byIcon(Icons.attach_file))
        .where((i) => i.size == AppAppearance.anchorPathIconSize);
    expect(marks.length, 1);
  });

  testWidgets('якорь: кнопка панели отдаёт её папку', (tester) async {
    await prepareAliases();
    final calls = <(String, String)>[];
    await pumpManager(
      tester,
      gateway: buildGateway(),
      left: ('books', ''),
      right: ('photos', ''),
      width: AppAppearance.adaptiveTwoPanelWidth + 100,
      onToggleAnchor: (a, f) => calls.add((a, f)),
    );

    // Обе панели в корне своих алиасов: кнопок «Сделать» две.
    expect(find.byTooltip('Сделать «Галереей»'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Сделать «Галереей»').last);
    await tester.pumpAndSettle();

    expect(calls, [('photos', '')]);
  });

  // ── «Обновить» ─────────────────────────────────────────────────────────

  testWidgets('«Обновить» в левой панели обновляет и правую', (tester) async {
    await prepareAliases();
    final gateway = buildGateway();
    await pumpManager(
      tester,
      gateway: gateway,
      left: ('books', ''),
      right: ('books', ''),
      width: AppAppearance.adaptiveTwoPanelWidth + 100,
    );
    // Обе панели в одной папке — старые имена видны дважды.
    expect(find.text('readme'), findsNWidgets(2));

    gateway.folders[p.join('/books')] = [
      _folder('shelf1'),
      _folder('shelf2'),
      _file('renamed.txt'),
    ];

    await tester.tap(find.byTooltip('Обновить').first);
    await tester.pumpAndSettle();

    expect(find.text('renamed'), findsNWidgets(2));
    expect(find.text('readme'), findsNothing);
  });

  testWidgets('«Обновить» обновляет и вторую панель с другой папкой',
      (tester) async {
    await prepareAliases();
    final gateway = buildGateway();
    await pumpManager(
      tester,
      gateway: gateway,
      left: ('books', 'shelf1'),
      right: ('books', 'shelf2'),
      width: AppAppearance.adaptiveTwoPanelWidth + 100,
    );
    expect(find.text('a'), findsOneWidget);
    expect(find.text('c'), findsOneWidget);

    // Внешняя программа заменила файлы в обеих папках.
    gateway.folders[p.join('/books', 'shelf1')] = [_file('a2.txt')];
    gateway.folders[p.join('/books', 'shelf2')] = [_file('c2.txt')];

    // Кнопка нажата только в левой панели.
    await tester.tap(find.byTooltip('Обновить').first);
    await tester.pumpAndSettle();

    expect(find.text('a2'), findsOneWidget);
    expect(find.text('c2'), findsOneWidget);
    expect(find.text('a'), findsNothing);
    expect(find.text('c'), findsNothing);
  });
}