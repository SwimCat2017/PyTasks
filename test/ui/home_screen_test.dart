// Дымовые проверки домашнего экрана: пустой список, «+» открывает
// правку, «✓» сохраняет заголовок, «как ребёнка» появляется только
// при выделенной задаче и создаёт вложенную. Проверяют связку
// нижняя панель → AppState → репозиторий → перерисовку целиком.

import 'dart:io' show Directory;
import 'dart:typed_data' show Uint8List;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // LogicalKeyboardKey — клавиши для тестов навигации
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/media/media_cache.dart';
import 'package:py_tasks2/core/media/media_types.dart' show MediaKind;
import 'package:py_tasks2/state/media_providers.dart' show mediaCacheProvider;
import 'package:py_tasks2/core/view/view_elements.dart'
    show ViewFieldCodes, viewOn;
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/core/media/media_attachments.dart'
    show MediaAttachment;
import 'package:py_tasks2/core/timer/task_timer.dart' show TaskTimerSettings;
import 'package:py_tasks2/core/view/task_default_action.dart';
import 'package:py_tasks2/state/task_timers.dart' show taskTimerAutoTickProvider;
import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/calculator_dialog.dart';
import 'package:py_tasks2/ui/editor_screen.dart';
import 'package:py_tasks2/ui/home_screen.dart';
import 'package:py_tasks2/ui/timer/task_timer_row.dart' show TaskTimerRow;
import 'package:py_tasks2/core/habit/habit_config.dart';

/// Кэш-заглушка: диск не трогаем (медиа-превью в строке задачи).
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

Future<ProviderContainer> pumpHome(WidgetTester tester, AppDatabase db) async {
  final container = ProviderContainer(
    overrides: [appDatabaseProvider.overrideWithValue(db)],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: HomeScreen()),
    ),
  );
  return container;
}

void main() {
  testWidgets('пустой экран подсказывает нажать «+»', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpHome(tester, db);
    expect(find.textContaining('Заметок нет'), findsOneWidget);
  });

  testWidgets('кнопка «Калькулятор» открывает окно калькулятора',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = await pumpHome(tester, db);

    // По умолчанию кнопки калькулятора нет.
    expect(find.byTooltip('Калькулятор'), findsNothing);

    // Включаем показ кнопки калькулятора.
    await container
        .read(viewStoreProvider)
        .setOverride('reviewsButton', viewOn);
    await container.read(appStateProvider.notifier).reloadView();
    await tester.pumpAndSettle();

    expect(find.byTooltip('Калькулятор'), findsOneWidget);
    await tester.tap(find.byTooltip('Калькулятор'));
    await tester.pumpAndSettle();
    expect(find.byType(CalculatorDialog), findsOneWidget);
  });

  testWidgets('калькулятор и обзор видны в шапке рядом', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = await pumpHome(tester, db);

    await container
        .read(viewStoreProvider)
        .setOverride('reviewsButton', viewOn);
    await container.read(appStateProvider.notifier).reloadView();
    await container.read(appStateProvider.notifier).setReviewsMode(true);
    await tester.pumpAndSettle();

    // Две независимые кнопки: включение обзоров калькулятор не убирает.
    expect(find.byTooltip('Обзор'), findsOneWidget);
    expect(find.byTooltip('Калькулятор'), findsOneWidget);
  });

  testWidgets('«+» создаёт задачу и сразу открывает правку', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpHome(tester, db);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget); // инлайн-правка открыта
    expect(find.byIcon(Icons.check), findsOneWidget); // FAB «✓» появился
  });

  testWidgets('напечатанный текст сохраняется по «✓»', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpHome(tester, db);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Первая');
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    expect(find.text('Первая'), findsOneWidget); // заголовок на экране
    expect(find.byType(TextField), findsNothing); // правка закрылась
  });

  testWidgets('Enter завершает правку и сохраняет текст', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpHome(tester, db);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'По Enter');
    // Нажимаем Enter: тестовый ввод шлёт событие «submit» в поле.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.text('По Enter'), findsOneWidget); // заголовок на экране
    expect(find.byType(TextField), findsNothing); // правка закрылась
  });

  // ── Кнопка «как ребёнка» в нижней панели ─────────────────────────────
  // Без выделения её нет. При выделенной задаче без правки — есть.
  // В режиме правки вместо неё «✓».

  testWidgets('без выделения кнопки «как ребёнка» нет', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpHome(tester, db);

    expect(find.byIcon(Icons.subdirectory_arrow_right), findsNothing);
  });

  testWidgets('кнопка «как ребёнка» появляется при выделении и создаёт '
      'вложенную задачу', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpHome(tester, db);

    // Создаём родителя через «+» и сохраняем.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Родитель');
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    // Правка закрыта, родитель выделен — видна «как ребёнка».
    expect(find.byIcon(Icons.subdirectory_arrow_right), findsOneWidget);

    // Тап по «как ребёнка»: создаётся вложенная задача, сразу в правку.
    await tester.tap(find.byIcon(Icons.subdirectory_arrow_right));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget); // правка ребёнка

    await tester.enterText(find.byType(TextField), 'Ребёнок');
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    // Оба заголовка видны — родитель и его ребёнок.
    expect(find.text('Родитель'), findsOneWidget);
    expect(find.text('Ребёнок'), findsOneWidget);
  });
  // ── Клавиатурная навигация по списку (Windows) ─────────────────────
  // Проверяем связку: Shortcuts → Actions → AppState.moveSelection
  // → перерисовка. Enter вне правки = tapRow (вход в правку).
  // В правке стрелки НЕ двигают выделение (фокус у TextField).

  /// Готовит три задачи A, B, C, снимает выделение и правку.
  /// Возвращает id в порядке отображения.
  Future<List<int>> pumpABC(WidgetTester tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpHome(tester, db);

    for (final t in ['A', 'B', 'C']) {
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), t);
      await tester.tap(find.byIcon(Icons.check));
      await tester.pumpAndSettle();
    }
    // Снять выделение (тап по фону).
    await tester.tapAt(const Offset(5, 200));
    await tester.pumpAndSettle();

    // Достаём id из контейнера, который поднял pumpHome: перечитываем
    // через провайдер (UncontrolledProviderScope даёт доступ через
    // ProviderScope.containerOf).
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);
    return container.read(appStateProvider).rows.map((r) => r.note.id).toList();
  }

  /// Нажать клавишу «как Windows»: down+up.
  Future<void> pressKey(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('↓ с пустого выделения выделяет первую', (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.arrowDown);

    expect(container.read(appStateProvider).selectedId, ids.first);
    expect(container.read(appStateProvider).editingId, isNull);
  });

  testWidgets('↓↓ ведёт ко второй видимой', (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.arrowDown);
    await pressKey(tester, LogicalKeyboardKey.arrowDown);

    expect(container.read(appStateProvider).selectedId, ids[1]);
  });

  testWidgets('↑ с пустого выделения выделяет последнюю', (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.arrowUp);

    expect(container.read(appStateProvider).selectedId, ids.last);
  });

  testWidgets('Home выделяет первую, End — последнюю', (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.end);
    expect(container.read(appStateProvider).selectedId, ids.last);

    await pressKey(tester, LogicalKeyboardKey.home);
    expect(container.read(appStateProvider).selectedId, ids.first);
  });

  testWidgets('Enter на выделенной (не в правке) входит в правку', (
    tester,
  ) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    // Выделяем A стрелкой вниз.
    await pressKey(tester, LogicalKeyboardKey.arrowDown);
    expect(container.read(appStateProvider).selectedId, ids.first);
    expect(container.read(appStateProvider).editingId, isNull);

    // Enter — вход в правку.
    await pressKey(tester, LogicalKeyboardKey.enter);

    expect(container.read(appStateProvider).editingId, ids.first);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('↓ в правке не двигает выделение (курсор в TextField)', (
    tester,
  ) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    // Входим в правку A (стрелка вниз + Enter).
    await pressKey(tester, LogicalKeyboardKey.arrowDown);
    await pressKey(tester, LogicalKeyboardKey.enter);
    expect(container.read(appStateProvider).editingId, ids.first);

    // Стрелка вниз в правке — не навигация.
    await pressKey(tester, LogicalKeyboardKey.arrowDown);

    expect(container.read(appStateProvider).editingId, ids.first);
    expect(container.read(appStateProvider).selectedId, ids.first);
  });

  // ── Шапка: непрозрачный фон + нижний разделитель ────────────────────
  // При прокрутке строки не должны «просвечивать» за кнопками шапки.
  // Лечится как снизу: фон background + тонкая полоска textSecondary.
  // Тест сторожит регрессию: если фон/разделитель уберут — упадёт.

  testWidgets('шапка имеет непрозрачный фон и нижний разделитель',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpHome(tester, db);

    // Фон шапки: Container с color == background, внутри которого
    // SizedBox высотой appHeaderHeight (высота шапки — из AppAppearance).
    final headerBox = find.byWidgetPredicate(
      (w) =>
          w is SizedBox && w.height == AppAppearance.appHeaderHeight,
    );
    expect(headerBox, findsOneWidget);

    // Предок-Container с непрозрачным фоном.
    final headerContainer = find.ancestor(
      of: headerBox,
      matching: find.byWidgetPredicate(
        (w) => w is Container && w.color == AppAppearance.background,
      ),
    );
    expect(headerContainer, findsWidgets);

    // Разделитель под шапкой: тонкий Container 0.5 textSecondary.
    // Их в экране ДВА (верхний и нижний) — симметрия, ради которой всё
    // и затевалось. Если снизу уберут — тест это тоже заметит.
    final dividers = find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.color == AppAppearance.textSecondary &&
          w.constraints?.maxHeight == 0.5,
    );
    expect(dividers, findsNWidgets(2));
  });  

  // ── PgUp/PgDown и Esc в правке (Windows) ────────────────────────────
  // Страничная навигация идёт через тот же слой Shortcuts → Actions,
  // но Action зовёт AppState.moveSelectionByPage. Esc в правке —
  // отдельный слой editing_shortcuts (CancelEditingIntent).

  testWidgets('PgDown с пустого выделения выделяет первую', (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.pageDown);

    expect(container.read(appStateProvider).selectedId, ids.first);
  });

  testWidgets('PgUp с пустого выделения выделяет последнюю', (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.pageUp);

    expect(container.read(appStateProvider).selectedId, ids.last);
  });

  testWidgets('PgDown в правке не двигает выделение', (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.arrowDown);
    await pressKey(tester, LogicalKeyboardKey.enter); // в правку A
    expect(container.read(appStateProvider).editingId, ids.first);

    await pressKey(tester, LogicalKeyboardKey.pageDown);

    expect(container.read(appStateProvider).selectedId, ids.first);
    expect(container.read(appStateProvider).editingId, ids.first);
  });

  testWidgets('Esc в правке отменяет её и оставляет прежний заголовок',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpHome(tester, db);

    // Создаём «Исходный» и сохраняем (Enter).
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Исходный');
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);
    final id = container.read(appStateProvider).rows.first.note.id;

    // Входим в правку (тап по строке — второй тап).
    await tester.tap(find.text('Исходный'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Исходный'));
    await tester.pumpAndSettle();
    expect(container.read(appStateProvider).editingId, id);

    // Печатаем другое и жмём Esc.
    await tester.enterText(find.byType(TextField), 'Изменённый');
    await pressKey(tester, LogicalKeyboardKey.escape);

    expect(container.read(appStateProvider).editingId, isNull);
    expect(find.text('Исходный'), findsOneWidget);
    expect(find.text('Изменённый'), findsNothing);
  });

  // Регрессия: в правке клавиши навигации списка не должны «съедаться»
  // слоем Shortcuts — они обязаны доходить до TextField и двигать
  // курсор. Проверяем это по position TextEditingController, а не по
  // selectedId (тот в правке и так не двигается — это не докажет, что
  // клавиша дошла до поля).
  testWidgets('в правке Home/End/←/→ двигают курсор в TextField',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpHome(tester, db);

    // Создаём A, входим в правку.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'abcdef');
    await tester.pumpAndSettle();

    // enterText ставит курсор в конец — шесть символов.
    TextField field() => tester.widget<TextField>(find.byType(TextField));
    expect(field().controller!.selection.baseOffset, 6);

    // Home — курсор в начало.
    await pressKey(tester, LogicalKeyboardKey.home);
    expect(field().controller!.selection.baseOffset, 0);

    // End — курсор в конец.
    await pressKey(tester, LogicalKeyboardKey.end);
    expect(field().controller!.selection.baseOffset, 6);

    // ← сдвигает курсор на символ влево.
    await pressKey(tester, LogicalKeyboardKey.arrowLeft);
    expect(field().controller!.selection.baseOffset, 5);

    // → возвращает на символ вправо.
    await pressKey(tester, LogicalKeyboardKey.arrowRight);
    expect(field().controller!.selection.baseOffset, 6);

    // Правка продолжается, поле живо — «слой списка» клавиши не съел.
    expect(find.byType(TextField), findsOneWidget);
  });

  // ── Команды над выделенной строкой (F2, Alt+Shift+↑/↓, ←/→) ─────────

  // (Тест «F2 открывает редактор задачи» удалён: F2 теперь входит в
  // инлайн-правку — см. «F2 начинает инлайн-правку (как Enter)» ниже.
  // Редактор открывает Ctrl+Enter — см. «Ctrl+Enter открывает редактор».)

  testWidgets('Alt+Shift+↓ сдвигает выделенную вниз среди братьев',
      (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.arrowDown); // A
    expect(container.read(appStateProvider).selectedId, ids.first);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();

    final titles = container
        .read(appStateProvider)
        .rows
        .map((r) => r.note.title)
        .toList();
    expect(titles, ['B', 'A', 'C']);
    expect(container.read(appStateProvider).selectedId, ids.first);
  });

  testWidgets('Alt+Shift+↑ на первой — не двигает', (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.arrowDown); // A
    expect(container.read(appStateProvider).selectedId, ids.first);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();

    final titles = container
        .read(appStateProvider)
        .rows
        .map((r) => r.note.title)
        .toList();
    expect(titles, ['A', 'B', 'C']);
  });

  testWidgets('← сворачивает, → разворачивает задачу с детьми',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpHome(tester, db);

    // Родитель + ребёнок.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Родитель');
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.subdirectory_arrow_right));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Ребёнок');
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    // Выделяем родителя (стрелка вверх от ребёнка).
    await pressKey(tester, LogicalKeyboardKey.arrowUp);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);
    final parentId =
        container.read(appStateProvider).rows.first.note.id;

    // ← сворачивает.
    await pressKey(tester, LogicalKeyboardKey.arrowLeft);
    expect(container.read(appStateProvider).rows.length, 1);
    // → разворачивает.
    await pressKey(tester, LogicalKeyboardKey.arrowRight);
    expect(container.read(appStateProvider).rows.length, 2);
    expect(container.read(appStateProvider).selectedId, parentId);
  });

  testWidgets('←/→ на задаче без детей — ничего не делает', (tester) async {
    await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.arrowDown); // A
    final depthBefore = container.read(appStateProvider).undoDepth;

    await pressKey(tester, LogicalKeyboardKey.arrowLeft);
    await pressKey(tester, LogicalKeyboardKey.arrowRight);

    expect(container.read(appStateProvider).undoDepth, depthBefore);
  });

  // ── F2 / Ctrl+Enter / Alt+Shift+←→ ──────────────────────────────────

  testWidgets('F2 начинает инлайн-правку (как Enter)', (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.arrowDown); // A
    expect(container.read(appStateProvider).selectedId, ids.first);

    await pressKey(tester, LogicalKeyboardKey.f2);

    expect(container.read(appStateProvider).editingId, ids.first);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('Ctrl+Enter открывает редактор задачи', (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.arrowDown); // A
    expect(container.read(appStateProvider).selectedId, ids.first);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(find.byType(EditorScreen), findsOneWidget);
    expect(container.read(appStateProvider).editorNoteId, ids.first);
  });

  testWidgets('Alt+Shift+→ повышает уровень (последним ребёнком брата)',
      (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.arrowDown); // A
    await pressKey(tester, LogicalKeyboardKey.arrowDown); // B
    expect(container.read(appStateProvider).selectedId, ids[1]);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();

    final bRow = container
        .read(appStateProvider)
        .rows
        .firstWhere((r) => r.note.id == ids[1]);
    expect(bRow.note.parentId, ids[0]); // B стал ребёнком A
  });

  testWidgets('Alt+Shift+← понижает уровень (следующим братом родителя)',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpHome(tester, db);

    // Родитель + ребёнок.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'P');
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.subdirectory_arrow_right));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'X');
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);
    final pId = container.read(appStateProvider).rows[0].note.id;
    final xId = container.read(appStateProvider).rows[1].note.id;
    // Выйти из правки X (после создания он в правке). После Escape X
    // остаётся ВЫДЕЛЕННЫМ (Escape снимает только правку, не выделение),
    // поэтому повторный tap по X не нужен — он бы снова вошёл в правку,
    // а outdentSelected при editingId != null бездействует.
    await pressKey(tester, LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();

    final xRow = container
        .read(appStateProvider)
        .rows
        .firstWhere((r) => r.note.id == xId);
    expect(xRow.note.parentId, isNull); // X вышел в корень
    expect(
      container.read(appStateProvider).rows.map((r) => r.note.title).toList(),
      ['P', 'X'],
    );
    expect(pId, isNot(xId));
  });

  // ── Delete — удалить выделенную (как кнопка «Удалить» в шапке) ──────
  // Delete вне правки при выделении зовёт _confirmAndDelete — тот же
  // путь, что у кнопки-корзины. В правке Delete — обычная клавиша
  // TextField (удалить символ вперёд): биндинга там нет (условное
  // включение в CallbackShortcuts), задача не удаляется.

  testWidgets('Delete удаляет выделенную задачу (как кнопка «Удалить»)',
      (tester) async {
    await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    // Выделяем A (первую).
    await pressKey(tester, LogicalKeyboardKey.arrowDown);
    expect(find.text('A'), findsOneWidget);

    await pressKey(tester, LogicalKeyboardKey.delete);

    // deleteConfirm может быть включён (тогда сначала диалог) или
    // выключен (удаление сразу). Обрабатываем оба варианта — тест
    // не зависит от дефолта настройки.
    final confirm = find.byType(AlertDialog);
    if (confirm.evaluate().isNotEmpty) {
      await tester.tap(
        find.descendant(of: confirm, matching: find.text('Удалить')),
      );
      await tester.pumpAndSettle();
    }

    // A удалена; остались B и C — как после кнопки «Удалить».
    expect(
      container.read(appStateProvider).rows.map((r) => r.note.title).toList(),
      ['B', 'C'],
    );
  });

  // ── Пробел — «нажать на галочку» (Windows) ──────────────────────────
  // Согласовано 2026-11-18: пробел на выделенной строке вне правки =
  // тап по чекбоксу. Привычка и скрытый чекбокс — бездействие.
  // В правке пробел — обычный символ в TextField (биндинга нет).

  testWidgets('пробел на выделенной задаче переключает выполнение',
      (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.arrowDown); // A
    expect(container.read(appStateProvider).selectedId, ids.first);

    await pressKey(tester, LogicalKeyboardKey.space);
    expect(
      container.read(appStateProvider).rows.first.note.doneAt,
      isNotNull,
    );

    // Повторный пробел — снимает галочку (цикл).
    await pressKey(tester, LogicalKeyboardKey.space);
    expect(
      container.read(appStateProvider).rows.first.note.doneAt,
      isNull,
    );
  });

  testWidgets('пробел без выделения — не действие', (tester) async {
    await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    final depthBefore = container.read(appStateProvider).undoDepth;

    await pressKey(tester, LogicalKeyboardKey.space);

    expect(container.read(appStateProvider).undoDepth, depthBefore);
    expect(container.read(appStateProvider).selectedId, isNull);
  });

  testWidgets('пробел на привычке — бездействие', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpHome(tester, db);

    // Задача с конфигом привычки: setHabit пишет attrs[habitConfig].
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);
    final notifier = container.read(appStateProvider.notifier);

    await notifier.createNote();
    notifier.updateDraft('Привычка');
    await notifier.commitEditing();
    final id = container.read(appStateProvider).rows.first.note.id;
    await notifier.setHabit(
      id,
      const HabitConfig(
        type: HabitType.boolean,
        freqNum: 1,
        freqDen: 1,
      ),
    );
    await pressKey(tester, LogicalKeyboardKey.escape); // выйти из правки (после setHabit правки нет)

    final depthBefore = container.read(appStateProvider).undoDepth;
    await pressKey(tester, LogicalKeyboardKey.arrowDown); // выделить
    expect(container.read(appStateProvider).selectedId, id);
    final depthAfterSelect =
        container.read(appStateProvider).undoDepth;

    await pressKey(tester, LogicalKeyboardKey.space);

    // Ни галочки, ни новой записи в дневнике.
    expect(container.read(appStateProvider).undoDepth, depthAfterSelect);
    expect(depthAfterSelect, depthBefore); // выделение — не действие
    expect(
      container.read(appStateProvider).rows.first.note.doneAt,
      isNull,
    );
  });

  testWidgets('пробел при скрытом чекбоксе — бездействие', (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    // Спрятать чекбокс у задачи A настройкой вида (третий параметр
    // «скрыт» у поля checkbox: false = не рисовать).
    final notifier = container.read(appStateProvider.notifier);
    await notifier.setViewOverride(
      ids.first,
      ViewFieldCodes.showCheckbox,
      false,
    );
    await pressKey(tester, LogicalKeyboardKey.arrowDown); // A
    expect(container.read(appStateProvider).selectedId, ids.first);

    final depthBefore = container.read(appStateProvider).undoDepth;
    await pressKey(tester, LogicalKeyboardKey.space);

    expect(container.read(appStateProvider).undoDepth, depthBefore);
    expect(
      container.read(appStateProvider).rows.first.note.doneAt,
      isNull,
    );
  });

  testWidgets('пробел в правке — обычный символ в TextField', (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    await pressKey(tester, LogicalKeyboardKey.arrowDown); // A
    await pressKey(tester, LogicalKeyboardKey.enter); // в правку A
    expect(container.read(appStateProvider).editingId, ids.first);

    final depthBefore = container.read(appStateProvider).undoDepth;
    await pressKey(tester, LogicalKeyboardKey.space);

    // Галочка не переключилась: пробел ушёл в TextField.
    expect(container.read(appStateProvider).undoDepth, depthBefore);
    expect(
      container.read(appStateProvider).rows.first.note.doneAt,
      isNull,
    );
    // Правка продолжается.
    expect(container.read(appStateProvider).editingId, ids.first);
  });

  testWidgets('Delete в правке не удаляет задачу (клавиша TextField)',
      (tester) async {
    final ids = await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    // Входим в правку A (стрелка вниз + Enter).
    await pressKey(tester, LogicalKeyboardKey.arrowDown);
    await pressKey(tester, LogicalKeyboardKey.enter);
    expect(container.read(appStateProvider).editingId, ids.first);

    // Delete в правке — не удаляет задачу: это Delete-символ в поле.
    // Если бы биндинг стоял всегда, Shortcuts съел бы клавишу и
    // TextField не удалил бы символ (регрессия текстовой правки).
    await pressKey(tester, LogicalKeyboardKey.delete);

    expect(container.read(appStateProvider).rows.length, 3);
    expect(container.read(appStateProvider).editingId, ids.first);
  });

  // ── Перетаскивание пальцем (Android) ────────────────────────────────
  // Вход в драг перестраивает список: вместо обычных строк рисуется
  // превью плана. Элемент тащимой строки при этом обязан уцелеть —
  // иначе вместе с ним умирает распознаватель долгого нажатия, и
  // onLongPressMoveUpdate/End уже не приходят (превью есть, палец
  // ничего не тащит). Тест ловит именно это: касание, удержание,
  // движение и отпускание должны реально переставить задачу.

  testWidgets('палец: долгое нажатие и движение переставляет строку',
      (tester) async {
    await pumpABC(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final container = ProviderScope.containerOf(ctx);

    final aCenter = tester.getCenter(find.text('A'));
    final gesture = await tester.startGesture(aCenter);
    // Держим дольше long-press (500 мс) — драг взят, превью построено.
    await tester.pump(const Duration(milliseconds: 600));
    expect(container.read(appStateProvider).dragPlan, isNotNull);

    // Ведём палец под последнюю строку: A встаёт в конец.
    final belowC = tester.getBottomLeft(find.text('C')).dy + 10;
    await gesture.moveTo(Offset(aCenter.dx, belowC));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      container.read(appStateProvider).rows.map((r) => r.note.title).toList(),
      ['B', 'C', 'A'],
    );
  });

  // ── Кнопка быстрого действия ─────────────────────────────────────────
  // Слева в нижней панели: что делает — решает «Действие по умолчанию»
  // выделенной задачи (код 36). «Ничего», нет файлов, таймер выключен —
  // кнопки нет.

  group('Кнопка быстрого действия', () {
    /// Домашний экран на своей базе; тикер таймера выключен — тест не
    /// ждёт секунд, время двигает только нажатие.
    Future<ProviderContainer> pumpOwnHome(WidgetTester tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          taskTimerAutoTickProvider.overrideWithValue(false),
          // Превью строки задачи не трогает диск: кэш-заглушка.
          mediaCacheProvider.overrideWith((ref) async => _NoopCache()),
        ],
      );
      addTearDown(container.dispose);
      await container.read(appStateProvider.notifier).init();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pumpAndSettle();
      return container;
    }

    /// Создать задачу и выделить её (первый тап по строке).
    Future<int> makeSelected(ProviderContainer container, String title) async {
      final repo = container.read(noteRepositoryProvider);
      final note = await repo.createNote(title: title);
      final app = container.read(appStateProvider.notifier);
      await app.refresh();
      await app.tapRow(note.id);
      return note.id;
    }

    testWidgets('«ничего» — кнопки нет', (tester) async {
      final container = await pumpOwnHome(tester);
      await makeSelected(container, 'X');
      await tester.pumpAndSettle();

      expect(find.byTooltip('Быстрый старт'), findsNothing);
      expect(find.byTooltip('Открыть первый закреплённый'), findsNothing);
    });

    testWidgets('«открыть первый» без файлов — кнопки нет', (tester) async {
      final container = await pumpOwnHome(tester);
      final id = await makeSelected(container, 'X');
      await container
          .read(appStateProvider.notifier)
          .setDefaultAction(id, TaskDefaultAction.openPinned);
      await tester.pumpAndSettle();

      expect(find.byTooltip('Открыть первый закреплённый'), findsNothing);
    });

    testWidgets('«открыть первый» с закреплённым файлом — кнопка есть',
        (tester) async {
      final container = await pumpOwnHome(tester);
      final id = await makeSelected(container, 'X');
      final app = container.read(appStateProvider.notifier);
      await app.setMediaAttachments(id, const [
        MediaAttachment(alias: 'photos', relPath: 'a.jpg'),
      ]);
      await app.setDefaultAction(id, TaskDefaultAction.openPinned);
      await tester.pumpAndSettle();

      expect(find.byTooltip('Открыть первый закреплённый'), findsOneWidget);
    });

    testWidgets('таймер: старт/пауза; скрытый раздел показывается и '
        'прячется по сбросу', (tester) async {
      final container = await pumpOwnHome(tester);
      final id = await makeSelected(container, 'X');
      final app = container.read(appStateProvider.notifier);
      await app.setTaskTimer(id, const TaskTimerSettings(enabled: true));
      // Раздел «Таймер» скрыт в «Вид» — кнопка быстрого действия должна
      // показать его в дереве на время отсчёта.
      await app.setViewOverride(id, ViewFieldCodes.showTimer, false);
      await app.setDefaultAction(id, TaskDefaultAction.timer);
      await tester.pumpAndSettle();

      expect(find.byType(TaskTimerRow), findsNothing);
      expect(find.byTooltip('Быстрый старт'), findsOneWidget);

      await tester.tap(find.byTooltip('Быстрый старт'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Быстрая пауза'), findsOneWidget);
      expect(find.byType(TaskTimerRow), findsOneWidget);

      await tester.tap(find.byTooltip('Быстрая пауза'));
      await tester.pumpAndSettle();

      // Пауза видимость сохраняет.
      expect(find.byTooltip('Быстрый старт'), findsOneWidget);
      expect(find.byType(TaskTimerRow), findsOneWidget);

      // Сброс возвращает скрытость.
      await tester.tap(find.byTooltip('Сброс'));
      await tester.pumpAndSettle();
      expect(find.byType(TaskTimerRow), findsNothing);
    });

    testWidgets('таймер выключен — кнопки нет', (tester) async {
      final container = await pumpOwnHome(tester);
      final id = await makeSelected(container, 'X');
      await container
          .read(appStateProvider.notifier)
          .setDefaultAction(id, TaskDefaultAction.timer);
      await tester.pumpAndSettle();

      expect(find.byTooltip('Быстрый старт'), findsNothing);
    });
  });
}