// Проверки редактора обзора: шапка с добавлением блоков и своей
// отменой/повтором, порядок «дата → тип», правка текста на месте,
// мгновенная оценка (тап и цифры 1–5/0), перенос блоков, клавиатурная
// навигация и тень поднятого блока при перетаскивании.

import 'dart:typed_data' show Uint8List;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/calendar/date_key.dart'
    show dateKeyOf, dateTextRu;
import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/review_repository.dart'
    show ReviewBlockInput, ReviewBlockKinds;
import 'package:py_tasks2/core/id/id_codec.dart' show bytesToUuid;
import 'package:py_tasks2/core/review/review_forecast.dart' show ReviewForecast;
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/review_editor_screen.dart';
import 'package:py_tasks2/ui/screen_chrome.dart' show ScreenBottomBarHoldArea;

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    await container.read(appStateProvider.notifier).init();
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  group('перестановка блоков', () {
    test('индексы выделения едут за перемещаемым блоком', () {
      expect(remapIndexAfterMove(1, 1, 0), 0);
      expect(remapIndexAfterMove(0, 1, 0), 1);
      expect(remapIndexAfterMove(2, 0, 2), 1);
      expect(remapIndexAfterMove(3, 1, 2), 3);
      expect(remapIndexAfterMove(null, 0, 1), isNull);
    });
  });

  Future<void> pumpEditor(WidgetTester tester, {Uint8List? uuid}) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: ReviewEditorScreen(reviewUuid: uuid)),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Экран-«пуск» с кнопкой: редактор открывается поверх, как в программе.
  Future<void> pumpLauncher(WidgetTester tester, {Uint8List? uuid}) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ReviewEditorScreen(reviewUuid: uuid),
                    ),
                  ),
                  child: const Text('открыть'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> ctrlKey(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  /// Открыть календарь кнопкой [opener] и подтвердить сегодняшнюю дату.
  Future<void> pickToday(WidgetTester tester, Finder opener) async {
    await tester.tap(opener);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  testWidgets('шапка: отмена/повтор перед «Добавить заголовок», «×» убран',
      (tester) async {
    await pumpEditor(tester);

    expect(find.byTooltip('Отменить (0)'), findsOneWidget);
    expect(find.byTooltip('Повторить (0)'), findsOneWidget);
    expect(find.byTooltip('Добавить заголовок'), findsOneWidget);
    expect(find.byTooltip('Добавить текст'), findsOneWidget);
    expect(find.byTooltip('Добавить оценку'), findsOneWidget);
    expect(find.byTooltip('Добавить прогноз'), findsOneWidget);
    expect(find.byTooltip('Саммари'), findsOneWidget);
    // Выход без сохранения — только нижняя кнопка.
    expect(find.byTooltip('Отменить создание'), findsNothing);
    expect(find.byTooltip('Отмена (не сохранять)'), findsOneWidget);

    // «Назад» и отмена правок разделены пустым местом на кнопку.
    final back = tester.getRect(find.byTooltip('Назад (сохранить)'));
    final undo = tester.getRect(find.byTooltip('Отменить (0)'));
    final redo = tester.getRect(find.byTooltip('Повторить (0)'));
    final addHeading = tester.getRect(find.byTooltip('Добавить заголовок'));
    final addText = tester.getRect(find.byTooltip('Добавить текст'));
    final addRating = tester.getRect(find.byTooltip('Добавить оценку'));
    final addForecast = tester.getRect(find.byTooltip('Добавить прогноз'));
    final summary = tester.getRect(find.byTooltip('Саммари'));
    expect(
      undo.left - back.right,
      moreOrLessEquals(AppAppearance.iconButtonSize),
    );
    expect(undo.right, lessThan(redo.left));
    expect(redo.right, lessThan(addHeading.left));
    // Порядок кнопок блоков: заголовок → текст → оценка → прогноз →
    // саммари (ТЗ).
    expect(addHeading.right, lessThan(addText.left));
    expect(addText.right, lessThan(addRating.left));
    expect(addRating.right, lessThan(addForecast.left));
    expect(addForecast.right, lessThan(summary.left));
  });

  testWidgets('дата перед типом, обязательность не подписана', (tester) async {
    await pumpEditor(tester);

    expect(find.textContaining('обязательны'), findsNothing);

    final date = find.text(dateTextRu(DateTime.now()));
    expect(date, findsOneWidget);
    final type = find.text('День');
    expect(type, findsOneWidget);
    expect(tester.getTopLeft(date).dx, lessThan(tester.getTopLeft(type).dx));
  });

  testWidgets('занятая пара сразу подсказывает и не сохраняется',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    await repo.createReview(typeUuid: day.uuid, date: DateTime.now());

    await pumpLauncher(tester);
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();

    // Дата по умолчанию — сегодня, тип — «День»: комбинация занята.
    expect(
      find.text('Такой обзор уже есть: этот тип на эту дату'),
      findsOneWidget,
    );

    // «Назад» пытается сохранить, но повтор запрещён — экран остаётся.
    await tester.tap(find.byTooltip('Назад (сохранить)'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Назад (сохранить)'), findsOneWidget);
    expect(await repo.countReviews(), 1);

    // Нижняя «Отмена (не сохранять)» — выйти без сохранения. Подсказку
    // сначала отпускаем: плашка снизу перекрыла бы кнопку панели.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Отмена (не сохранять)'));
    await tester.pumpAndSettle();
    expect(find.text('открыть'), findsOneWidget);
    expect(await repo.countReviews(), 1);
  });

  testWidgets('первый тап — выделение, второй — правка; Esc отменяет её',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
      blocks: const [
        ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'запись'),
      ],
    );

    await pumpEditor(tester, uuid: review.uuid);

    expect(find.text('запись'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    // Первый тап — только выделение: поле ввода не появилось.
    await tester.tap(find.text('запись'));
    await tester.pump();
    expect(find.byType(TextField), findsNothing);
    expect(find.byTooltip('Удалить блок'), findsOneWidget);

    // Второй тап — правка на месте. Поле сразу получает фокус (как в
    // списке задач): курсор есть, тыкать в него второй раз не нужно.
    await tester.tap(find.text('запись'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).focusNode?.hasFocus,
      isTrue,
    );

    await tester.enterText(find.byType(TextField), 'исправлено');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // Esc — выход из правки с откатом: текст снова прежний, шага нет.
    expect(find.byType(TextField), findsNothing);
    expect(find.text('запись'), findsOneWidget);
    expect(find.text('исправлено'), findsNothing);
    expect(find.byTooltip('Отменить (0)'), findsOneWidget);
  });

  testWidgets('Ctrl+Enter сохраняет правку, её можно отменить и повторить',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
      blocks: const [
        ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'запись'),
      ],
    );

    await pumpEditor(tester, uuid: review.uuid);

    await tester.tap(find.text('запись'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('запись'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'исправлено');
    await ctrlKey(tester, LogicalKeyboardKey.enter);

    expect(find.byType(TextField), findsNothing);
    expect(find.text('исправлено'), findsOneWidget);
    expect(find.byTooltip('Отменить (1)'), findsOneWidget);

    // Отмена — прежний текст (черновик, база не тронута).
    await tester.tap(find.byTooltip('Отменить (1)'));
    await tester.pumpAndSettle();
    expect(find.text('запись'), findsOneWidget);
    expect(find.text('исправлено'), findsNothing);
    expect(find.byTooltip('Повторить (1)'), findsOneWidget);

    // Повтор — исправленный текст.
    await tester.tap(find.byTooltip('Повторить (1)'));
    await tester.pumpAndSettle();
    expect(find.text('исправлено'), findsOneWidget);
  });

  testWidgets('звезда меняется сразу, выделять строку не нужно',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
      blocks: const [
        ReviewBlockInput(kind: ReviewBlockKinds.rating, value: '3'),
      ],
    );

    await pumpEditor(tester, uuid: review.uuid);
    expect(find.byIcon(Icons.star), findsNWidgets(3));

    // Пятая звезда: значение ставится сразу, строка не выделяется.
    await tester.tap(find.byIcon(Icons.star_border).last);
    await tester.pump();

    expect(find.byIcon(Icons.star), findsNWidgets(5));
    expect(find.byTooltip('Удалить блок'), findsNothing);
  });

  testWidgets('новый блок оценки — пустые звёзды (0)', (tester) async {
    await pumpEditor(tester);

    await tester.tap(find.byTooltip('Добавить оценку'));
    await tester.pumpAndSettle();

    // Ни одной залитой звезды: блок создан со значением 0.
    expect(find.byIcon(Icons.star), findsNothing);
    // И это уже шаг истории.
    expect(find.byTooltip('Отменить (1)'), findsOneWidget);
  });

  testWidgets('цифры 1–5 и 0 — звёзды выделенного блока', (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
      blocks: const [
        ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'запись'),
        ReviewBlockInput(kind: ReviewBlockKinds.rating, value: '3'),
      ],
    );

    await pumpEditor(tester, uuid: review.uuid);

    // Выделяем текст, ↓ — блок оценки.
    await tester.tap(find.text('запись'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.digit5);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star), findsNWidgets(5));

    await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star), findsNothing);

    // Оба изменения — шаги своей истории; отмена возвращает 5 звёзд.
    await tester.tap(find.byTooltip('Отменить (2)'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star), findsNWidgets(5));
  });

  testWidgets('↑/↓ выделяют блок, F2 и Enter входят в правку', (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
      blocks: const [
        ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'первый'),
        ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'второй'),
      ],
    );

    await pumpEditor(tester, uuid: review.uuid);

    await tester.tap(find.text('первый'));
    await tester.pumpAndSettle();

    // ↓ — выделен «второй», Enter — правка.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'второй',
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);

    // ↑ — снова «первый», F2 — правка.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.f2);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'первый',
    );
  });

  testWidgets('Ctrl+Delete удаляет выделенный блок, отмена возвращает',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
      blocks: const [
        ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'первый'),
        ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'второй'),
      ],
    );

    await pumpEditor(tester, uuid: review.uuid);

    await tester.tap(find.text('первый'));
    await tester.pumpAndSettle();
    await ctrlKey(tester, LogicalKeyboardKey.delete);

    expect(find.text('первый'), findsNothing);
    expect(find.text('второй'), findsOneWidget);
    expect(find.byTooltip('Отменить (1)'), findsOneWidget);

    await tester.tap(find.byTooltip('Отменить (1)'));
    await tester.pumpAndSettle();
    expect(find.text('первый'), findsOneWidget);
  });

  testWidgets('долгое нажатие поднимает блок с тенью (без сдвига пальца)',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
      blocks: const [
        ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'первый'),
        ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'второй'),
      ],
    );

    await pumpEditor(tester, uuid: review.uuid);

    // Палец только лежит на блоке: долгое нажатие без движения.
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('первый')),
    );
    await tester.pump(const Duration(milliseconds: 600)); // сработал таймер
    await tester.pump(const Duration(milliseconds: 300)); // анимация подъёма

    final lifted = find.byWidgetPredicate(
      (w) =>
          w is DecoratedBox &&
          w.decoration is BoxDecoration &&
          (((w.decoration) as BoxDecoration).boxShadow?.isNotEmpty ?? false),
    );
    expect(lifted, findsOneWidget);

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('Alt+Shift+↑ переносит выделенный блок', (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
      blocks: const [
        ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'первый'),
        ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'второй'),
      ],
    );

    await pumpEditor(tester, uuid: review.uuid);

    await tester.tap(find.text('второй'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Удалить блок'), findsOneWidget);

    final before = tester.getTopLeft(find.text('второй')).dy;

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('второй')).dy,
      lessThan(before),
    );
  });

  testWidgets('новый текстовый блок сразу получает фокус', (tester) async {
    await pumpEditor(tester);

    await tester.tap(find.byTooltip('Добавить текст'));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode?.hasFocus, isTrue);
  });

  testWidgets('кружки: по умолчанию не выделены, клик и пробел переключают',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
      blocks: const [
        ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'первый'),
        ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'второй'),
      ],
    );

    await pumpEditor(tester, uuid: review.uuid);
    expect(find.byIcon(Icons.circle), findsNothing);
    expect(find.byIcon(Icons.circle_outlined), findsNWidgets(2));

    // Клик по кружку — сразу признак, без входа в правку текста.
    await tester.tap(find.byIcon(Icons.circle_outlined).first);
    await tester.pump();
    expect(find.byIcon(Icons.circle), findsOneWidget);
    expect(find.byIcon(Icons.circle_outlined), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    // Повторный клик снимает признак.
    await tester.tap(find.byIcon(Icons.circle).first);
    await tester.pump();
    expect(find.byIcon(Icons.circle), findsNothing);

    // Пробел переключает признак у выделенного блока.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.circle), findsOneWidget);
  });

  testWidgets('кружок мелкий, а зона нажатия вокруг него крупная',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
      blocks: const [
        ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'запись'),
      ],
    );

    await pumpEditor(tester, uuid: review.uuid);

    final icon = find.byIcon(Icons.circle_outlined);
    expect(icon, findsOneWidget);
    // Кружок примерно вдвое мельче прежнего (6 против 12).
    expect(
      tester.getSize(icon),
      const Size(
        AppAppearance.reviewMarkerSize,
        AppAppearance.reviewMarkerSize,
      ),
    );
    expect(
      AppAppearance.reviewMarkerSize,
      lessThan(AppAppearance.reviewMarkerColumnWidth / 2),
    );

    // Клик рядом с кружком (внутри колонки 20×20, но мимо иконки) всё
    // равно переключает признак: зона нажатия больше картинки.
    await tester.tapAt(tester.getTopLeft(icon) + const Offset(-4, 0));
    await tester.pump();
    expect(find.byIcon(Icons.circle), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('заголовок: выбор из списка, крупный шрифт, без повтора',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    await repo.createReviewHeading('Введение');
    await repo.createReviewHeading('Итоги');
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
    );

    await pumpEditor(tester, uuid: review.uuid);
    await tester.tap(find.byTooltip('Добавить заголовок'));
    await tester.pumpAndSettle();

    // Внизу списка — настройка заголовков, выше — сами заголовки.
    expect(find.text('Настроить заголовки'), findsOneWidget);
    expect(find.text('Введение'), findsOneWidget);
    expect(find.text('Итоги'), findsOneWidget);

    await tester.tap(find.text('Введение'));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNothing);
    final heading = tester.widget<Text>(find.text('Введение'));
    expect(heading.style?.fontSize, AppAppearance.reviewHeadingFontSize);
    expect(heading.style?.fontWeight, AppAppearance.reviewHeadingFontWeight);
    expect(heading.style?.fontSize, greaterThan(AppAppearance.titleFontSize));
    // Жирность убрана (ТЗ): обычное начертание, а размер чуть больше.
    expect(AppAppearance.reviewHeadingFontWeight, FontWeight.w400);
    expect(AppAppearance.reviewHeadingFontSize, 18);

    // У заголовка признака «выделен» нет: ни кружка, ни реакции на пробел.
    expect(find.byIcon(Icons.circle_outlined), findsNothing);
    expect(find.byIcon(Icons.circle), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.circle), findsNothing);
    expect(find.byTooltip('Отменить (1)'), findsOneWidget);

    // Занятый в обзоре заголовок повторно не предлагается.
    await tester.tap(find.byTooltip('Добавить заголовок'));
    await tester.pumpAndSettle();
    expect(find.text('Введение'), findsOneWidget); // только текст блока
    expect(find.text('Итоги'), findsOneWidget); // пункт меню
  });

  testWidgets('признак «выделен» у заголовка не сохраняется', (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final heading = await repo.createReviewHeading('Введение');
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
      // Старый обзор: признак у заголовка когда-то можно было поставить.
      blocks: [
        ReviewBlockInput(
          kind: ReviewBlockKinds.heading,
          value: bytesToUuid(heading.uuid),
          selected: true,
        ),
        const ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'текст'),
      ],
    );

    await pumpLauncher(tester, uuid: review.uuid);
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();

    // Кружка у заголовка нет: кружок есть только у текстового блока.
    expect(find.byIcon(Icons.circle_outlined), findsOneWidget);
    expect(find.byIcon(Icons.circle), findsNothing);

    await tester.tap(find.byTooltip('Назад (сохранить)'));
    await tester.pumpAndSettle();

    // Экран закрылся, а в базе у заголовка признака нет.
    expect(find.text('открыть'), findsOneWidget);
    final state = (await repo.stateOf(review.uuid))!;
    expect(state.blocks.first.kind, ReviewBlockKinds.heading);
    expect(state.blocks.first.selected, isFalse);
  });

  testWidgets('пункт «Настроить заголовки» открывает отдельный экран',
      (tester) async {
    await pumpEditor(tester);

    await tester.tap(find.byTooltip('Добавить заголовок'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Настроить заголовки'));
    await tester.pumpAndSettle();

    expect(find.text('Заголовки'), findsOneWidget);
    expect(find.byTooltip('Добавить заголовок'), findsOneWidget);
  });

  testWidgets('переименованный заголовок показывается новым именем',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final heading = await repo.createReviewHeading('Старое имя');
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
      blocks: [
        ReviewBlockInput(
          kind: ReviewBlockKinds.heading,
          value: bytesToUuid(heading.uuid),
        ),
      ],
    );

    // Название живёт в таблице заголовков, блок хранит только uuid.
    await repo.renameReviewHeading(heading.uuid, 'Новое имя');

    await pumpEditor(tester, uuid: review.uuid);
    expect(find.text('Новое имя'), findsOneWidget);
    expect(find.text('Старое имя'), findsNothing);
  });

  testWidgets('тап по заголовку меняет его; занятые другими не предлагаются',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    await repo.createReviewHeading('Первый');
    await repo.createReviewHeading('Второй');
    await repo.createReviewHeading('Третий');
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
    );

    await pumpEditor(tester, uuid: review.uuid);

    Future<void> addHeading(String name) async {
      await tester.tap(find.byTooltip('Добавить заголовок'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    await addHeading('Первый');
    await addHeading('Второй');
    expect(find.text('Первый'), findsOneWidget);
    expect(find.text('Второй'), findsOneWidget);

    // Тап по заголовку открывает выбор. «Второй» занят другим блоком —
    // его в меню нет; «Первый» (текущий) и «Третий» есть.
    await tester.tap(find.text('Первый'));
    await tester.pumpAndSettle();
    expect(find.text('Первый'), findsNWidgets(2)); // блок + пункт меню
    expect(find.text('Второй'), findsOneWidget); // только блок
    expect(find.text('Третий'), findsOneWidget); // пункт меню

    await tester.tap(find.text('Третий'));
    await tester.pumpAndSettle();
    expect(find.text('Первый'), findsNothing);
    expect(find.text('Третий'), findsOneWidget);
    expect(find.text('Второй'), findsOneWidget);
  });

  testWidgets('«Саммари»: диалог без значений, проверки и сбор с датой',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final heading = await repo.createReviewHeading('Введение');
    final forecast =
        (await repo.reviewTypes()).firstWhere((t) => t.name == 'Прогноз');
    await repo.createReview(
      typeUuid: forecast.uuid,
      date: DateTime.now(),
      blocks: [
        ReviewBlockInput(
          kind: ReviewBlockKinds.heading,
          value: bytesToUuid(heading.uuid),
        ),
        const ReviewBlockInput(
          kind: ReviewBlockKinds.text,
          value: 'запись',
          selected: true,
        ),
        const ReviewBlockInput(
          kind: ReviewBlockKinds.text,
          value: 'не отмечен',
        ),
      ],
    );

    await pumpEditor(tester);

    await tester.tap(find.byTooltip('Саммари'));
    await tester.pumpAndSettle();

    // Диалог открылся пустым: обе даты «—», ни один тип не отмечен.
    expect(find.text('Саммари'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(2));
    expect(find.byType(Checkbox), findsNWidgets(5));

    // Без дат сборка не идёт, диалог остаётся.
    await tester.tap(find.text('Собрать'));
    await tester.pumpAndSettle();
    expect(find.text('Укажите дату «с»'), findsOneWidget);
    expect(find.text('Собрать'), findsOneWidget);

    await pickToday(tester, find.text('—').first);
    await pickToday(tester, find.text('—'));
    expect(find.text(dateTextRu(DateTime.now())), findsNWidgets(2));

    // Без отмеченных типов — подсказка.
    await tester.tap(find.text('Собрать'));
    await tester.pumpAndSettle();
    expect(find.text('Выберите хотя бы один тип обзора'), findsOneWidget);

    await tester.tap(find.text('Прогноз'));
    await tester.pump();
    await tester.tap(find.text('Собрать'));
    await tester.pumpAndSettle();

    // Диалог закрылся; в черновике заголовок и текст с датой. Импорт —
    // один шаг своей истории; невыделенный блок не перенесён.
    expect(find.text('Собрать'), findsNothing);
    expect(find.text('Введение'), findsOneWidget);
    expect(
      find.text('${dateTextRu(DateTime.now())} запись'),
      findsOneWidget,
    );
    expect(find.text('не отмечен'), findsNothing);
    expect(find.byTooltip('Отменить (1)'), findsOneWidget);
  });

  testWidgets('«Саммари»: ничего не найдено — подсказка, диалог открыт',
      (tester) async {
    await pumpEditor(tester);

    await tester.tap(find.byTooltip('Саммари'));
    await tester.pumpAndSettle();

    await pickToday(tester, find.text('—').first);
    await pickToday(tester, find.text('—'));
    await tester.tap(find.text('Год'));
    await tester.pump();
    await tester.tap(find.text('Собрать'));
    await tester.pumpAndSettle();

    // Обзоров этого типа нет: подсказка снизу, фильтр можно поправить.
    expect(find.text('Ничего не найдено'), findsOneWidget);
    expect(find.text('Собрать'), findsOneWidget);
    expect(find.byTooltip('Отменить (0)'), findsOneWidget);
  });

  testWidgets('«Прогноз»: добавление открывает все поля, срок и процент '
      'сохраняются', (tester) async {
    await pumpLauncher(tester);
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Добавить прогноз'));
    await tester.pumpAndSettle();

    // Сразу в правке все поля: оба текста и процент.
    expect(find.byType(TextField), findsNWidgets(3));
    expect(find.text('Срок'), findsOneWidget);
    expect(find.text('Указать'), findsOneWidget);

    // Порядок полей в дереве: верхний текст, процент, нижний текст
    // («Сделано, N %» теперь слева от нижнего текста).
    await tester.enterText(find.byType(TextField).at(0), 'верхний');
    await tester.enterText(find.byType(TextField).at(2), 'нижний');
    final percent = find.byType(TextField).at(1);
    // Больше 100 поле не принимает.
    await tester.enterText(percent, '150');
    await tester.pump();
    expect(tester.widget<TextField>(percent).controller!.text, isEmpty);
    await tester.enterText(percent, '40');
    await tester.pump();

    // Срок — из календаря (по умолчанию сегодня).
    await pickToday(tester, find.text('Указать'));
    expect(find.text('Указать'), findsNothing);

    await tester.tap(find.byTooltip('Назад (сохранить)'));
    await tester.pumpAndSettle();

    final entries = await container
        .read(reviewRepositoryProvider)
        .listReviews();
    final forecast = ReviewForecast.fromValue(
      entries.single.blocks.single.value,
    );
    expect(forecast.topText, 'верхний');
    expect(forecast.bottomText, 'нижний');
    expect(forecast.percent, 40);
    expect(forecast.dueKey, dateKeyOf(DateTime.now()));
  });

  testWidgets('«Прогноз» без срока не сохраняется', (tester) async {
    await pumpEditor(tester);

    await tester.tap(find.byTooltip('Добавить прогноз'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'без срока');

    await tester.tap(find.byTooltip('Назад (сохранить)'));
    await tester.pumpAndSettle();

    expect(find.text('Укажите срок в блоке «Прогноз»'), findsOneWidget);
    expect(find.byTooltip('Назад (сохранить)'), findsOneWidget);
    expect(await container.read(reviewRepositoryProvider).countReviews(), 0);
  });

  testWidgets('«Прогноз» вне правки: срок коралловый только без процента',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');

    final overdue = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
      blocks: [
        ReviewBlockInput(
          kind: ReviewBlockKinds.forecast,
          value: const ReviewForecast(
            topText: 'верх',
            bottomText: 'низ',
            dueKey: '2000-01-01',
          ).toValue(),
          selected: true,
        ),
      ],
    );

    await pumpEditor(tester, uuid: overdue.uuid);
    expect(find.text('Сделано, %.'), findsOneWidget);
    var dueText = tester.widget<Text>(find.text('01.01.2000.'));
    expect(dueText.style?.color, AppAppearance.reviewForecastOverdue);
    expect(find.text('верх'), findsOneWidget);
    expect(find.text('низ'), findsOneWidget);

    // Процент заполнен — срок обычного цвета (даже при 0).
    final filled = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 21),
      blocks: [
        ReviewBlockInput(
          kind: ReviewBlockKinds.forecast,
          value: const ReviewForecast(
            topText: 'верх2',
            bottomText: 'низ2',
            dueKey: '2000-01-01',
            percent: 0,
          ).toValue(),
          selected: true,
        ),
      ],
    );

    await pumpEditor(tester, uuid: filled.uuid);
    expect(find.text('Сделано, 0 %.'), findsOneWidget);
    dueText = tester.widget<Text>(find.text('01.01.2000.'));
    expect(dueText.style?.color, AppAppearance.textPrimary);
  });

  testWidgets('правка «Прогноза» — один шаг истории, отмена возвращает '
      'все поля', (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    final review = await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 20),
      blocks: [
        ReviewBlockInput(
          kind: ReviewBlockKinds.forecast,
          value: const ReviewForecast(
            topText: 'старый',
            bottomText: 'низ',
            dueKey: '2026-12-31',
          ).toValue(),
          selected: true,
        ),
      ],
    );

    await pumpEditor(tester, uuid: review.uuid);

    await tester.tap(find.text('старый'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('старый'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(3));

    await tester.enterText(find.byType(TextField).at(0), 'новый');
    await tester.enterText(find.byType(TextField).at(1), '10');
    await ctrlKey(tester, LogicalKeyboardKey.enter);

    expect(find.text('новый'), findsOneWidget);
    expect(find.text('Сделано, 10 %.'), findsOneWidget);
    expect(find.byTooltip('Отменить (1)'), findsOneWidget);

    await tester.tap(find.byTooltip('Отменить (1)'));
    await tester.pumpAndSettle();
    expect(find.text('старый'), findsOneWidget);
    expect(find.text('Сделано, %.'), findsOneWidget);
  });

  testWidgets('удержание 1 с в нижней панели сохраняет обзор и прячет обзоры',
      (tester) async {
    await container.read(appStateProvider.notifier).setReviewsMode(true);

    // Редактор открывается поверх экрана-«пуска», как в программе.
    await pumpLauncher(tester);
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();
    expect(find.byType(ReviewEditorScreen), findsOneWidget);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ScreenBottomBarHoldArea)),
    );
    await tester.pump(const Duration(milliseconds: 1100));
    await gesture.up();
    await tester.pumpAndSettle();

    // Обзор сохранён, обзоры спрятаны, редактор закрыт.
    final repo = container.read(reviewRepositoryProvider);
    expect(await repo.countReviews(), 1);
    expect(container.read(appStateProvider).reviewsEnabled, isFalse);
    expect(find.byType(ReviewEditorScreen), findsNothing);
    expect(find.text('открыть'), findsOneWidget);
  });
}
