// Проверки экрана настроек: галочки живут, пишутся в ViewStore,
// решатель перезагружается, список реагирует.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/appearance/app_font.dart';
import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/view/view_elements.dart';
import 'package:py_tasks2/state/app_font_settings.dart';
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/ui/settings_screen.dart';

/// Экран настроек после добавления BookSettingsBody стал выше 600 px.
/// В тестовом вьюпорте 800×600 нижние секции («Выполненные задачи»,
/// «Горячие клавиши») не строились ListView-ом — тесты их «не видели».
/// Вьюпорт 800×4000: секции ниже добавили ещё строк (в том числе
/// «Внешнее открытие», «Обзоры», отдельный блок клавиш обзоров и
/// секцию «Шрифт»), и списку нужно больше места. Это стандартный приём:
/// не трогаем сами проверки.
void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('в настройках есть переключатель «Кнопка калькулятора»',
      (tester) async {
    _useTallViewport(tester);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await container.read(appStateProvider.notifier).init();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );

    // Строка называет только калькулятор: обзоры включаются не здесь.
    expect(find.text('Кнопка калькулятора'), findsOneWidget);
    expect(find.text('Кнопка обзора'), findsNothing);
    expect(
      container.read(appStateProvider).globalOn('reviewsButton'),
      isFalse,
    );
    expect(container.read(appStateProvider).reviewsEnabled, isFalse);
  });

  testWidgets('двойной тап по строке не включает обзоры', (tester) async {
    _useTallViewport(tester);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await container.read(appStateProvider.notifier).init();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );

    // Включаем галочку кнопки калькулятора.
    await tester.tap(find.text('Кнопка калькулятора'));
    await tester.pumpAndSettle();
    expect(container.read(appStateProvider).globalOn('reviewsButton'), isTrue);

    // Двойной тап — обычные два нажатия по строке, обзоры не включаются:
    // единственное место их включения — калькулятор.
    await tester.tap(find.text('Кнопка калькулятора'));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.text('Кнопка калькулятора'));
    await tester.pumpAndSettle();

    expect(container.read(appStateProvider).reviewsEnabled, isFalse);
    expect(find.text('Кнопка калькулятора'), findsOneWidget);
    expect(find.text('Кнопка обзора'), findsNothing);
  });

  testWidgets('раздел «Внешние папки» стоит между кнопкой калькулятора и '
      '«Алиасы»', (tester) async {
    _useTallViewport(tester);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await container.read(appStateProvider.notifier).init();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );

    expect(find.text('Внешние папки'), findsOneWidget);

    // Порядок блоков — сверху вниз, как на экране.
    final reviewsY = tester.getTopLeft(find.text('Кнопка калькулятора')).dy;
    final foldersY = tester.getTopLeft(find.text('Внешние папки')).dy;
    final aliasesY = tester.getTopLeft(find.text('Алиасы')).dy;
    expect(foldersY, greaterThan(reviewsY));
    expect(foldersY, lessThan(aliasesY));
  });

  testWidgets('секция «Обзоры»: типы обзоров в заданном порядке',
      (tester) async {
    _useTallViewport(tester);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await container.read(appStateProvider.notifier).init();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Обзоры'), findsOneWidget);
    // Поля секции идут сверху вниз в порядке типов.
    final names = [
      for (final f in tester.widgetList<TextField>(find.byType(TextField)))
        f.controller?.text ?? '',
    ];
    expect(
      names,
      containsAllInOrder(['Прогноз', 'День', 'Неделя', 'Месяц', 'Год']),
    );
  });

  testWidgets('видимость: дефолт «показывать», полей порога нет',
      (tester) async {
    _useTallViewport(tester);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await container.read(appStateProvider.notifier).init();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );

    expect(find.text('Выполненные задачи'), findsOneWidget);
    // Дефолт — «показывать»: порог не показывается.
    expect(find.text('скрыть через'), findsNothing);
  });

  testWidgets('видимость: «скрывать через время» открывает поля порога',
      (tester) async {
    _useTallViewport(tester);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await container.read(appStateProvider.notifier).init();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );

    // Открываем список режимов и выбираем «скрывать через время».
    await tester.tap(find.text('показывать'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('скрывать через время').last);
    await tester.pumpAndSettle();

    // Поля порога появились; дефолт порога — 5 секунд.
    expect(find.text('скрыть через'), findsOneWidget);
    expect(find.text('сек'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
  });

  // ── Секция «Горячие клавиши» ────────────────────────────────────────

  testWidgets('в настройках есть секция «Горячие клавиши» с подсказками',
      (tester) async {
    _useTallViewport(tester);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await container.read(appStateProvider.notifier).init();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );

    expect(find.text('Горячие клавиши'), findsOneWidget);
    expect(find.text('F2'), findsOneWidget);
    // Ctrl+Enter есть и у списка задач, и у редактора обзора.
    expect(find.text('Ctrl+Enter'), findsNWidgets(2));
    expect(find.text('Alt+Shift+→'), findsOneWidget);
    expect(find.text('Alt+Shift+←'), findsOneWidget);
  });

  testWidgets('клавиши обзоров — отдельным блоком', (tester) async {
    _useTallViewport(tester);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await container.read(appStateProvider.notifier).init();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );

    expect(find.text('Горячие клавиши обзоров'), findsOneWidget);
    expect(find.text('F2 / Enter'), findsOneWidget);
    expect(find.text('Ctrl+Z'), findsOneWidget);
    expect(find.text('Ctrl+Y / Ctrl+Shift+Z'), findsOneWidget);
    expect(find.text('Ctrl+Delete'), findsOneWidget);
    expect(find.text('1–5 / 0'), findsOneWidget);

    // Блок обзоров идёт после общего блока клавиш.
    final tasksY = tester.getTopLeft(find.text('Горячие клавиши')).dy;
    final reviewsY = tester.getTopLeft(find.text('Горячие клавиши обзоров')).dy;
    expect(reviewsY, greaterThan(tasksY));
  });

  // ── Секция «Читалка» ────────────────────────────────────────────────

  // Новые настройки читалки живут в общем BookSettingsBody, поэтому
  // обязаны появиться и здесь, в «Настройки → Вид» (согласовано
  // 2026-11-27).
  testWidgets('секция «Читалка»: ориентация и зазор абзацев', (tester) async {
    _useTallViewport(tester);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await container.read(appStateProvider.notifier).init();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );

    expect(find.text('Читалка'), findsOneWidget);
    expect(find.text('Ориентация'), findsOneWidget);
    expect(find.text('Портрет'), findsOneWidget);
    expect(find.text('Ландшафт'), findsOneWidget);
    expect(find.text('Расстояние между абзацами'), findsOneWidget);
  });

  // ── Секция «Шрифт» ──────────────────────────────────────────────────

  testWidgets('секция «Шрифт»: выбор Golos Text сохраняется в настройку',
      (tester) async {
    _useTallViewport(tester);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await container.read(appStateProvider.notifier).init();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );

    // Секция стоит между «Программа» и «Внешние папки».
    expect(find.text('Шрифт'), findsOneWidget);
    expect(find.text('Шрифт программы'), findsOneWidget);
    final fontY = tester.getTopLeft(find.text('Шрифт')).dy;
    final foldersY = tester.getTopLeft(find.text('Внешние папки')).dy;
    expect(fontY, lessThan(foldersY));

    // По умолчанию — TikTok Sans; выбираем Golos Text.
    expect(container.read(appFontSettingsProvider), AppFont.tiktokSans);
    expect(find.text('TikTok Sans'), findsOneWidget);

    await tester.tap(find.text('TikTok Sans'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Golos Text').last);
    await tester.pumpAndSettle();

    expect(container.read(appFontSettingsProvider), AppFont.golosText);
    expect(find.text('Golos Text'), findsOneWidget);
  });
}
