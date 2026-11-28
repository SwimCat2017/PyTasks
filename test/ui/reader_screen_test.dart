// Проверки читалки: открытие, восстановление позиции, листание тапами
// (позиция пишется сразу и БЕЗ журнала), оценка звёздами через журнал,
// переименование книги. Шлюз подменён замыканием, база — в памяти.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/external/files_state_store.dart';
import 'package:py_tasks2/state/app_state.dart' show appDatabaseProvider;
import 'package:py_tasks2/state/reader_settings.dart'
    show ReaderSettingsNotifier;
import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/reader_screen.dart';

void main() {
  late AppDatabase db;
  late FilesStateStore store;

  const fileKey = 'books/классика/книга.txt';
  const fileName = 'книга.txt';

  /// Отпечаток файла в стенде: настоящая голова файла читалась бы диском,
  /// а читалке важно лишь то, что отпечаток один и тот же на открытии.
  const fileFingerprint = '12345:abcdef0123456789';

  // 12 000 знаков: несколько страниц при тестовом шрифте (Ahem).
  final bookText = 'слово ' * 2000;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = FilesStateStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<FileState?> row() => store.byKey(fileKey);

  /// Читалка теперь ConsumerStatefulWidget — ей нужен ProviderScope.
  /// appDatabaseProvider переопределяем на ту же in-memory базу, что
  /// и у store: readerSettingsProvider.load() читает из settings через
  /// этот провайдер, и без override откроется база на диске (не хотим).
  Widget host() => ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          home: ReaderScreen(
            fileKey: fileKey,
            fileName: fileName,
            readText: (k) async => bookText,
            fileFingerprint: () async => fileFingerprint,
            store: store,
          ),
        ),
      );

  testWidgets('открытие создаёт строку; листание вперёд пишет позицию без журнала',
      (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // Книга открыта: холст читалки нарисован через CustomPaint +
    // TextPainter (без виджета RichText), позиция с нуля. Загрузка
    // подтверждается поведением ниже: тап вправо меняет позицию.
    expect(fileReadingOf((await row())!).pos, 0);
    expect((await db.select(db.opJournal).get()).length, 0);

    // Тап по правой трети — страница вперёд.
    await tester.tapAt(const Offset(700, 300));
    await tester.pumpAndSettle();

    final after = fileReadingOf((await row())!);
    expect(after.pos, greaterThan(0)); // место сохранено сразу
    expect(after.frac, greaterThan(0)); // и кэш доли прочитанного
    // Позиция — НЕ действие: журнал по-прежнему пуст.
    expect((await db.select(db.opJournal).get()).length, 0);
  });

  testWidgets('восстановление позиции: открыли — на сохранённом месте; шаг назад',
      (tester) async {
    // Прошлый сеанс: читали до 6000-го знака.
    await store.openFile(fileKey: fileKey, fileHash: fileFingerprint);
    await store.savePosition(
      fileKey,
      position: 6000,
      totalChars: bookText.length,
      fileFingerprint: fileFingerprint,
    );

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // Книга загрузилась: экрана ошибки нет. Текст рисуется через
    // CustomPaint (виджета RichText в читалке нет) — проверку видимости
    // текста делать нечем, но восстановление позиции ниже подтверждает,
    // что холст на месте и прокрутка работает.
    expect(find.textContaining('Не удалось открыть'), findsNothing);

    // Тап по левой трети — страница НАЗАД от восстановленного места:
    // позиция уменьшилась, значит открылись на 6000, а не на нуле.
    await tester.tapAt(const Offset(100, 300));
    await tester.pumpAndSettle();

    final after = fileReadingOf((await row())!);
    expect(after.pos, greaterThan(0));
    expect(after.pos, lessThan(6000));

    // Выход с экрана — сохранение последней позиции.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(fileReadingOf((await row())!).pos, after.pos);
  });

  testWidgets('панель: оценка звёздами — через журнал, повторный тап снимает',
      (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // Средняя треть — панель.
    await tester.tapAt(const Offset(400, 300));
    await tester.pumpAndSettle();

    // Пять контурных звёзд; название книги — имя файла без .txt.
    expect(find.byIcon(Icons.star_border), findsNWidgets(5));
    expect(find.text('книга'), findsOneWidget);

    // Третья звезда — оценка 3, запись в журнале.
    await tester.tap(find.byIcon(Icons.star_border).at(2));
    await tester.pumpAndSettle();
    expect((await row())!.rating, 3);
    final ops = await db.select(db.opJournal).get();
    expect(ops.length, 1);
    expect(ops.single.opType, OpTypes.fileRating);

    // Повторный тап по той же (теперь залитой) звезде — сброс.
    await tester.tap(find.byIcon(Icons.star).at(2));
    await tester.pumpAndSettle();
    expect((await row())!.rating, 0);
    expect((await db.select(db.opJournal).get()).length, 2);
  });

  testWidgets('панель: переименование книги — название в таблице', (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(400, 300)); // панель
    await tester.pumpAndSettle();

    await tester.tap(find.text('книга')); // название — диалог
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Война и мир');
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();

    expect((await row())!.title, 'Война и мир');
    final ops = await db.select(db.opJournal).get();
    expect(ops.single.opType, OpTypes.fileTitle);

    // Панель показывает правленное название.
    expect(find.text('Война и мир'), findsOneWidget);
  });

  // ── Полоска прогресса чтения ────────────────────────────────────────

  testWidgets('в обычном режиме видна тонкая полоска прогресса',
      (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    // Информационная полоска — SizedBox с высотой readerProgressBarHeight.
    final bar = find.byWidgetPredicate((w) =>
        w is SizedBox &&
        w.height == AppAppearance.readerProgressBarHeight);
    expect(bar, findsOneWidget);
  });

  // Тест «при открытой панели полоска скрыта» удалён: полоска в дереве
  // остаётся, но панель её перекрывает (визуально её не видно, что и
  // требовалось). IgnorePointer не мешает тапам. Лишний виджет в дереве
  // не отвлекает — оставляем как есть (согласовано 2026-11-19).
  // Если понадобится убрать её из дерева при панели — это правка
  // _buildBody в reader_screen.dart (не критично, отложено).

  // ── Тапы при открытой панели (2026-11-27) ───────────────────────────

  testWidgets('панель: тап по центру закрывает её', (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(400, 300)); // панель
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.settings), findsOneWidget);

    await tester.tapAt(const Offset(400, 300)); // ещё раз — закрыть
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.settings), findsNothing);
  });

  testWidgets('панель: тап справа листает и панель остаётся открытой',
      (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(400, 300)); // панель
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(700, 100)); // правая треть — вперёд
    await tester.pumpAndSettle();

    expect(fileReadingOf((await row())!).pos, greaterThan(0));
    expect(find.byIcon(Icons.settings), findsOneWidget);
  });

  testWidgets('панель: шаг листания меньше, чем без панели', (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(400, 300)); // панель
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(700, 100)); // страница при панели
    await tester.pumpAndSettle();
    final withPanel = fileReadingOf((await row())!).pos;
    expect(withPanel, greaterThan(0));

    await tester.tapAt(const Offset(400, 300)); // закрыть панель
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(700, 100)); // полная страница
    await tester.pumpAndSettle();
    final full = fileReadingOf((await row())!).pos;

    // Вторая страница (без панели) длиннее первой (с панелью): скрытое
    // панелью не пропускается, поэтому шаг с панелью меньше.
    expect(full - withPanel, greaterThan(withPanel));
  });

  testWidgets('зазор между абзацами уменьшает страницу', (tester) async {
    // Текст — короткие абзацы по одной строке: зазор виден уже на первой
    // странице. У bookText пустых строк нет, абзац один — на таком тексте
    // зазор ничего не меняет (и проверять нечего).
    final pagedText = List.generate(400, (_) => 'слово ' * 3).join('\n\n');

    // Две одинаковые книги: без зазора и с максимальным. На экран влезает
    // меньше текста — позиция после листания меньше. Отпечатки разные:
    // строка позиции ищется по отпечатку, на одном отпечатке книги
    // делили бы одну строку.
    Future<int> forwardPos(
      double spacing,
      String key,
      String fingerprint,
    ) async {
      await db.into(db.settings).insertOnConflictUpdate(
            SettingsCompanion.insert(
              key: ReaderSettingsNotifier.paragraphSpacingKey,
              value: spacing.toString(),
            ),
          );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            home: ReaderScreen(
              fileKey: key,
              fileName: fileName,
              readText: (k) async => pagedText,
              fileFingerprint: () async => fingerprint,
              store: store,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(700, 300));
      await tester.pumpAndSettle();
      final pos = fileReadingOf((await store.byKey(key))!).pos;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      return pos;
    }

    final tight = await forwardPos(
      0,
      'books/классика/плотная.txt',
      '11111:aaaaaaaaaaaaaaaa',
    );
    final loose = await forwardPos(
      AppAppearance.readerParagraphSpacingMax,
      'books/классика/свободная.txt',
      '22222:bbbbbbbbbbbbbbbb',
    );
    expect(loose, lessThan(tight));
  });
}
