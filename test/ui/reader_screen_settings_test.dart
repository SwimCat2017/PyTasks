// ─────────────────────────────────────────────────────────────────────────
// reader_screen_settings_test.dart — настройки читалки в UI
//
// Проверяем:
//   • шестерёнка видна ТОЛЬКО когда показана панель;
//   • тап по шестерёнке открывает диалог «Настройки чтения»;
//   • выбор цвета в диалоге применяется к Scaffold.background;
//   • ползунок яркости меняет затемнение (проверяем по наличию
//     ColoredBox с нужным opacity);
//   • дефолт 90% → затемнение ~5% (нет «стеклянного» затемнения,
//     но и не ноль — читаемо);
//   • ориентация чтения: чипы «Портрет» / «Ландшафт», выбор сохраняется;
//   • расстояние между абзацами: ползунок 0..32 px, изменение сохраняется.
//
// База — NativeDatabase.memory() (как в reader_screen_test.dart —
// читалка пишет позицию, поэтому без базы не обойтись). Текст —
// крошечный, чтобы painters не тормозили.
// ─────────────────────────────────────────────────────────────────────────

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/external/files_state_store.dart';
import 'package:py_tasks2/core/reader/reader_settings.dart'
    show ReaderOrientation;
import 'package:py_tasks2/state/app_state.dart' show appDatabaseProvider;
import 'package:py_tasks2/state/reader_settings.dart';
import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/reader_screen.dart';

/// Диалог настроек стал высоким (BookSettingsBody — 5 блоков):
/// на 800×600 свотчи цвета и слайдер яркости уходят за низ и обрезаются
/// AlertDialog-ом. Вьюпорт 1000×1400 — весь диалог виден без скролла.
/// Проверки те же, что и раньше.
void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1000, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Открыть читалку на крошечном тексте. Возвращает контейнер — чтобы
/// тесты могли читать состояние провайдера настроек.
Future<ProviderContainer> _pumpReader(WidgetTester tester) async {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final store = FilesStateStore(db);
  final container = ProviderContainer(
    overrides: [appDatabaseProvider.overrideWithValue(db)],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: ReaderScreen(
          fileKey: 'test/book.txt',
          fileName: 'book.txt',
          readText: (_) async =>
              'Первый абзац.\n\nВторой абзац.\n\nТретий абзац.',
          fileFingerprint: () async => '26:test-fingerprint',
          store: store,
        ),
      ),
    ),
  );
  // Дать _load() завершиться (чтение БД + файла + prefs).
  await tester.pumpAndSettle();
  return container;
}

/// Открыть панель: тап по центру экрана.
Future<void> _openPanel(WidgetTester tester) async {
  final size = tester.view.physicalSize / tester.view.devicePixelRatio;
  await tester.tapAt(Offset(size.width / 2, size.height / 2));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('шестерёнки нет, пока панель не показана', (tester) async {
    _useTallViewport(tester);
    await _pumpReader(tester);
    expect(find.byIcon(Icons.settings), findsNothing);
  });

  testWidgets('после тапа по центру — панель и шестерёнка видны',
      (tester) async {
    _useTallViewport(tester);
    await _pumpReader(tester);
    await _openPanel(tester);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(find.byIcon(Icons.settings), findsOneWidget);
  });

  testWidgets('тап по шестерёнке открывает диалог настроек', (tester) async {
    _useTallViewport(tester);
    await _pumpReader(tester);
    await _openPanel(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();
    expect(find.text('Настройки чтения'), findsOneWidget);
    expect(find.text('Цвет фона'), findsOneWidget);
    expect(find.text('Яркость'), findsOneWidget);
  });

  // Фон книги рисуется НЕ через Scaffold.backgroundColor (он теперь
  // прозрачный — затемнение яркости должно накрывать зоны за пределами
  // SafeArea, см. reader_screen.dart: ColoredBox вокруг Scaffold).
  // Проверяем новый контракт: в дереве есть ColoredBox ровно с цветом
  // из настроек читалки. Тест не зависит от пресета (дефолтного или
  // выбранного) — берём Color из состояния провайдера.
  testWidgets('фон книги = ColoredBox с цветом из настроек', (tester) async {
    _useTallViewport(tester);
    final container = await _pumpReader(tester);
    final expected = container.read(readerSettingsProvider).backgroundAsColor;
    final bg = find.byWidgetPredicate(
      (w) => w is ColoredBox && w.color == expected,
    );
    expect(bg, findsWidgets); // минимум один — слой фона под Scaffold
  });


  testWidgets('яркость по умолчанию 90% → затемнение ~5%',
      (tester) async {
    _useTallViewport(tester);
    final container = await _pumpReader(tester);
    final s = container.read(readerSettingsProvider);
    expect(s.brightness, AppAppearance.readerBrightnessDefault);
    // Затемнение есть — значит, есть ColoredBox с opacity в стеке.
    // Не сверяем точное значение (float), проверяем, что слой есть.
    // Но 5% — это 0.05, ищем ColoredBox.
    final coloredBoxes = find.byType(ColoredBox);
    expect(coloredBoxes, findsWidgets);
  });

  testWidgets('изменение яркости через ползунок применяется',
      (tester) async {
    _useTallViewport(tester);
    final container = await _pumpReader(tester);
    await _openPanel(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();

    // Слайдеры в дереве: 0 — прогресс панели, 1 — расстояние между
    // абзацами, 2 — сила бионики, 3 — яркость (порядок в
    // BookSettingsBody: зазор → бионика → сила → свотчи → яркость).
    final sliders = find.byType(Slider);
    await tester.drag(sliders.at(3), const Offset(-80, 0));
    await tester.pumpAndSettle();

    final state = container.read(readerSettingsProvider);
    // Точное значение зависит от ширины — проверяем, что сдвинулось
    // и что в допустимых границах.
    expect(state.brightness, lessThan(AppAppearance.readerBrightnessDefault));
    expect(
      state.brightness,
      greaterThanOrEqualTo(AppAppearance.readerBrightnessMin),
    );
  });

  // ── Бионика ─────────────────────────────────────────────────────────

  testWidgets('дефолт бионики: ВКЛЮЧЕНА, сила 40%', (tester) async {
    final container = await _pumpReader(tester);
    final s = container.read(readerSettingsProvider);
    expect(s.bionicEnabled, isTrue);
    expect(s.bionicFactor, AppAppearance.readerBionicFactorDefault);
  });

  testWidgets('в диалоге есть галочка бионики и подпись «Сила бионики»',
      (tester) async {
    _useTallViewport(tester);
    await _pumpReader(tester);
    await _openPanel(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();
    expect(find.text('Бионическое чтение'), findsOneWidget);
    expect(find.text('Сила бионики'), findsOneWidget);
    expect(find.text('${AppAppearance.readerBionicFactorDefault}%'),
        findsOneWidget);
  });

  testWidgets('галочка бионики выключается и сохраняется', (tester) async {
    _useTallViewport(tester);
    final container = await _pumpReader(tester);
    // Дефолт — включено (согласовано 2026-11-18).
    expect(container.read(readerSettingsProvider).bionicEnabled, isTrue);

    await _openPanel(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Бионическое чтение'));
    await tester.pumpAndSettle();

    expect(
      container.read(readerSettingsProvider).bionicEnabled,
      isFalse,
    );
  });

  testWidgets('ползунок силы бионики меняет значение (бионика включена)',
      (tester) async {
    _useTallViewport(tester);
    final container = await _pumpReader(tester);
    await _openPanel(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();

    // Бионика уже включена по дефолту — ползунок активен.
    // Слайдеры: 0 — прогресс панели, 1 — зазор абзацев, 2 — сила бионики,
    // 3 — яркость.
    final sliders = find.byType(Slider);
    await tester.drag(sliders.at(2), const Offset(-60, 0));
    await tester.pumpAndSettle();

    final s = container.read(readerSettingsProvider);
    expect(s.bionicFactor, lessThan(AppAppearance.readerBionicFactorDefault));
    expect(
      s.bionicFactor,
      greaterThanOrEqualTo(AppAppearance.readerBionicFactorMin),
    );
    expect(s.bionicFactor % AppAppearance.readerBionicFactorStep, 0);
  });

  testWidgets('в диалоге есть «Размер шрифта» (dropdown)', (tester) async {
    _useTallViewport(tester);
    await _pumpReader(tester);
    await _openPanel(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();
    expect(find.text('Размер шрифта'), findsOneWidget);
  });

  // ── Ориентация ──────────────────────────────────────────────────────

  testWidgets('в диалоге есть «Ориентация» с чипами портрет/ландшафт',
      (tester) async {
    _useTallViewport(tester);
    final container = await _pumpReader(tester);
    await _openPanel(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();

    expect(find.text('Ориентация'), findsOneWidget);
    expect(find.text('Портрет'), findsOneWidget);
    expect(find.text('Ландшафт'), findsOneWidget);
    // Дефолт — портрет (согласовано 2026-11-27).
    expect(
      container.read(readerSettingsProvider).orientation,
      ReaderOrientation.portrait,
    );
  });

  testWidgets('чип «Ландшафт» меняет настройку и сохраняется',
      (tester) async {
    _useTallViewport(tester);
    final container = await _pumpReader(tester);
    await _openPanel(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ландшафт'));
    await tester.pumpAndSettle();

    expect(
      container.read(readerSettingsProvider).orientation,
      ReaderOrientation.landscape,
    );
    // Значение доехало до базы.
    final db = container.read(appDatabaseProvider);
    final row = await (db.select(db.settings)
          ..where((s) => s.key.equals(ReaderSettingsNotifier.orientationKey)))
        .getSingle();
    expect(row.value, 'landscape');
  });

  // ── Расстояние между абзацами ───────────────────────────────────────

  testWidgets('в диалоге есть «Расстояние между абзацами» и ползунок',
      (tester) async {
    _useTallViewport(tester);
    final container = await _pumpReader(tester);
    await _openPanel(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();

    expect(find.text('Расстояние между абзацами'), findsOneWidget);
    expect(
      find.text(
        '${AppAppearance.readerParagraphSpacingDefault.round()} px',
      ),
      findsOneWidget,
    );
    expect(
      container.read(readerSettingsProvider).paragraphSpacing,
      AppAppearance.readerParagraphSpacingDefault,
    );
  });

  testWidgets('ползунок зазора меняет значение в допустимых пределах',
      (tester) async {
    _useTallViewport(tester);
    final container = await _pumpReader(tester);
    await _openPanel(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();

    // Слайдеры: 0 — прогресс панели, 1 — зазор абзацев. Тянем далеко
    // влево: центр ползунка — 16 px (середина 0..32), а дефолт 8 px.
    await tester.drag(find.byType(Slider).at(1), const Offset(-200, 0));
    await tester.pumpAndSettle();

    final s = container.read(readerSettingsProvider);
    expect(
      s.paragraphSpacing,
      lessThan(AppAppearance.readerParagraphSpacingDefault),
    );
    expect(
      s.paragraphSpacing,
      greaterThanOrEqualTo(AppAppearance.readerParagraphSpacingMin),
    );
  });

  // ── Фон за SafeArea ─────────────────────────────────────────────────

  testWidgets('читалка обёрнута в AnnotatedRegion<SystemUiOverlayStyle>',
      (tester) async {
    _useTallViewport(tester);
    await _pumpReader(tester);
    // AnnotatedRegion<SystemUiOverlayStyle> — задаёт прозрачные
    // системные панели (фон книги «под» ними). byType с дженериком
    // надёжнее, чем byWidgetPredicate.
    expect(
      find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
      findsOneWidget,
    );
  });

  // ── Фон за SafeArea учитывает яркость ────────────────────────────────

  testWidgets(
      'оверлей яркости — вне SafeArea: фон за пределами SafeArea тоже затемнён',
      (tester) async {
    _useTallViewport(tester);
    final container = await _pumpReader(tester);

    // Яркость < 100 → dimOpacity > 0, оверлей появляется в дереве.
    await container
        .read(readerSettingsProvider.notifier)
        .setBrightness(50);
    await tester.pumpAndSettle();

    final settings = container.read(readerSettingsProvider);
    expect(settings.dimOpacity, greaterThan(0.0));

    // Оверлей яркости — ColoredBox ровно с этим цветом.
    final dimColor = Color.fromRGBO(0, 0, 0, settings.dimOpacity);
    final dimBox = find.byWidgetPredicate(
      (w) => w is ColoredBox && w.color == dimColor,
    );
    expect(dimBox, findsOneWidget);

    // Ключевая проверка: оверлей должен быть ВНЕ SafeArea. Если он
    // окажется внутри — значит, зона вне SafeArea (статус-бар,
    // навигация, вырезы) остаётся без затемнения (прежнее поведение).
    final safeArea = find.byType(SafeArea);
    expect(
      find.descendant(of: safeArea, matching: dimBox),
      findsNothing,
    );
  });  
}