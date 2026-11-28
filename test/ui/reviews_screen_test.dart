// Проверки экрана «Обзор»: порядок строк (дата сверху, тип по настройке),
// вид подписи строки, выделение, видимость удаления и переход в редактор.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/review_repository.dart'
    show ReviewBlockInput, ReviewBlockKinds;
import 'package:py_tasks2/core/id/id_codec.dart' show bytesToUuid;
import 'package:py_tasks2/core/review/review_filter.dart';
import 'package:py_tasks2/core/review/review_forecast.dart' show ReviewForecast;
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/common_controls.dart' show ToggleIconButton;
import 'package:py_tasks2/ui/reviews_screen.dart';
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

  group('подпись строки', () {
    test('дата, пробел, тип', () {
      expect(reviewRowLabel('2026-11-27', 'День'), '27.11.2026 День');
    });

    test('без типа остаётся только дата', () {
      expect(reviewRowLabel('2026-11-27', ''), '27.11.2026');
      expect(reviewRowLabel('2026-11-27', '   '), '27.11.2026');
    });

    test('тип обрезается по краям', () {
      expect(reviewRowLabel('2026-11-27', '  Год '), '27.11.2026 Год');
    });
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ReviewsScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('свежие даты сверху, внутри даты — порядок типов', (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final types = await repo.reviewTypes();
    ReviewType byName(String name) => types.firstWhere((t) => t.name == name);

    await repo.createReview(
      typeUuid: byName('Год').uuid,
      date: DateTime(2026, 11, 27),
    );
    await repo.createReview(
      typeUuid: byName('День').uuid,
      date: DateTime(2026, 11, 27),
    );
    await repo.createReview(
      typeUuid: byName('Неделя').uuid,
      date: DateTime(2026, 11, 26),
    );

    await pumpScreen(tester);

    expect(find.text('27.11.2026 Год'), findsOneWidget);
    expect(find.text('27.11.2026 День'), findsOneWidget);
    expect(find.text('26.11.2026 Неделя'), findsOneWidget);

    final dayY = tester.getTopLeft(find.text('27.11.2026 День')).dy;
    final yearY = tester.getTopLeft(find.text('27.11.2026 Год')).dy;
    final weekY = tester.getTopLeft(find.text('26.11.2026 Неделя')).dy;
    expect(dayY, lessThan(yearY)); // День выше Года — как в настройках
    expect(weekY, greaterThan(yearY)); // дата 26-го — ниже даты 27-го
  });

  testWidgets('пустой список подсказывает «+»', (tester) async {
    await pumpScreen(tester);
    expect(find.textContaining('Обзоров нет'), findsOneWidget);
    expect(find.byTooltip('Добавить обзор'), findsOneWidget);
  });

  testWidgets('удаление и правка видны только у выделенного', (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final type = (await repo.reviewTypes()).first;
    await repo.createReview(typeUuid: type.uuid, date: DateTime(2026, 11, 27));

    await pumpScreen(tester);
    expect(find.byTooltip('Удалить обзор'), findsNothing);
    expect(find.byTooltip('Изменить обзор'), findsNothing);

    await tester.tap(find.text('27.11.2026 ${type.name}'));
    await tester.pump();

    expect(find.byTooltip('Удалить обзор'), findsOneWidget);
    expect(find.byTooltip('Изменить обзор'), findsOneWidget);
  });

  testWidgets('«Добавить» открывает редактор', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.byTooltip('Добавить обзор'));
    await tester.pumpAndSettle();

    // Заголовка-слова «Обзор» больше нет — в шапке кнопки блоков.
    expect(find.text('Обзор'), findsNothing);
    expect(find.byTooltip('Добавить текст'), findsOneWidget);
    expect(find.byTooltip('Добавить оценку'), findsOneWidget);
    expect(find.byTooltip('Добавить прогноз'), findsOneWidget);
    expect(find.byTooltip('Назад (сохранить)'), findsOneWidget);
  });

  testWidgets('обзор — карточка: дата и тип как заголовок, но полужирные',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final type = (await repo.reviewTypes()).first;
    await repo.createReview(typeUuid: type.uuid, date: DateTime(2026, 11, 27));

    await pumpScreen(tester);

    expect(find.byType(Card), findsOneWidget);
    final title = tester.widget<Text>(
      find.text('27.11.2026 ${type.name}'),
    );
    // Размер как у заголовка раздела, но начертание полужирное (ТЗ).
    expect(title.style?.fontSize, AppAppearance.reviewHeadingFontSize);
    expect(title.style?.fontWeight, AppAppearance.reviewCardTitleFontWeight);
    expect(AppAppearance.reviewCardTitleFontWeight, FontWeight.w500);
  });

  testWidgets('под датой — только выделенные блоки и заголовок раздела',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final heading = await repo.createReviewHeading('Введение');
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 27),
      blocks: [
        ReviewBlockInput(
          kind: ReviewBlockKinds.heading,
          value: bytesToUuid(heading.uuid),
        ),
        const ReviewBlockInput(
          kind: ReviewBlockKinds.text,
          value: 'выделенный',
          selected: true,
        ),
        const ReviewBlockInput(
          kind: ReviewBlockKinds.text,
          value: 'обычный',
        ),
        const ReviewBlockInput(
          kind: ReviewBlockKinds.rating,
          value: '4',
          selected: true,
        ),
        const ReviewBlockInput(
          kind: ReviewBlockKinds.rating,
          value: '2',
        ),
      ],
    );

    await pumpScreen(tester);

    // Заголовок раздела — один на группу, выделенный текст и звёзды
    // нарисованы, остальные блоки скрыты.
    expect(find.text('Введение'), findsOneWidget);
    expect(find.text('выделенный'), findsOneWidget);
    expect(find.text('обычный'), findsNothing);
    expect(find.byIcon(Icons.star), findsNWidgets(4));
    // Кружков «выделен» в карточке нет.
    expect(find.byIcon(Icons.circle_outlined), findsNothing);
    expect(find.byIcon(Icons.circle), findsNothing);
  });

  testWidgets('карточка показывает выделенный «Прогноз» с коралловым сроком',
      (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final day = (await repo.reviewTypes()).firstWhere((t) => t.name == 'День');
    await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 27),
      blocks: [
        ReviewBlockInput(
          kind: ReviewBlockKinds.forecast,
          value: const ReviewForecast(
            topText: 'Снизить вес',
            bottomText: 'План',
            dueKey: '2000-01-01',
          ).toValue(),
          selected: true,
        ),
      ],
    );

    await pumpScreen(tester);

    expect(find.text('Снизить вес'), findsOneWidget);
    expect(find.text('План'), findsOneWidget);
    expect(find.text('Срок'), findsOneWidget);
    expect(find.text('Сделано, %.'), findsOneWidget);
    final dueText = tester.widget<Text>(find.text('01.01.2000.'));
    expect(dueText.style?.color, AppAppearance.reviewForecastOverdue);
  });

  testWidgets('обзоры наследуют основной шрифт темы', (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final type = (await repo.reviewTypes()).first;
    await repo.createReview(typeUuid: type.uuid, date: DateTime(2026, 11, 27));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData(fontFamily: AppAppearance.appFontFamily),
          home: const ReviewsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final cardTexts = tester
        .widgetList<RichText>(
          find.descendant(
            of: find.byType(Card),
            matching: find.byType(RichText),
          ),
        )
        .toList();
    expect(cardTexts, isNotEmpty);
    for (final rich in cardTexts) {
      expect(rich.text.style?.fontFamily, AppAppearance.appFontFamily);
    }
  });

  group('Фильтр обзоров', () {
    testWidgets('кнопка в шапке открывает диалог', (tester) async {
      await pumpScreen(tester);

      await tester.tap(find.byTooltip('Фильтр обзоров'));
      await tester.pumpAndSettle();

      expect(find.text('Типы обзоров'), findsOneWidget);
      expect(find.text('Фильтр включен'), findsOneWidget);
      expect(find.text('По сроку «Прогноз»'), findsOneWidget);
      expect(find.text('дней до'), findsOneWidget);
      expect(find.text('дней после'), findsOneWidget);
      expect(find.text('Сохранить'), findsOneWidget);
    });

    testWidgets('включённый фильтр выделяет кнопку как нажатую', (tester) async {
      final repo = container.read(reviewRepositoryProvider);
      final types = await repo.reviewTypes();
      await repo.saveReviewFilter(
        ReviewFilter(
          enabled: true,
          typeUuids: {for (final t in types) bytesToUuid(t.uuid)},
        ),
      );

      await pumpScreen(tester);

      final button = tester.widget<ToggleIconButton>(
        find.widgetWithIcon(ToggleIconButton, Icons.filter_list),
      );
      expect(button.active, isTrue);
    });

    testWidgets('выключенный фильтр кнопку не выделяет', (tester) async {
      await pumpScreen(tester);

      final button = tester.widget<ToggleIconButton>(
        find.widgetWithIcon(ToggleIconButton, Icons.filter_list),
      );
      expect(button.active, isFalse);
    });

    testWidgets('фильтр скрывает обзоры невыбранных типов', (tester) async {
      final repo = container.read(reviewRepositoryProvider);
      final types = await repo.reviewTypes();
      final day = types.firstWhere((t) => t.name == 'День');
      final year = types.firstWhere((t) => t.name == 'Год');
      await repo.createReview(typeUuid: day.uuid, date: DateTime(2026, 11, 21));
      await repo.createReview(typeUuid: year.uuid, date: DateTime(2026, 11, 21));
      await repo.saveReviewFilter(
        ReviewFilter(enabled: true, typeUuids: {bytesToUuid(day.uuid)}),
      );

      await pumpScreen(tester);

      expect(find.text('21.11.2026 День'), findsOneWidget);
      expect(find.text('21.11.2026 Год'), findsNothing);
    });

    testWidgets('диалог сохраняет настройки и применяет фильтр сразу',
        (tester) async {
      await pumpScreen(tester);

      await tester.tap(find.byTooltip('Фильтр обзоров'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Фильтр включен'));
      await tester.pump();
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();

      final saved = await container
          .read(reviewRepositoryProvider)
          .reviewFilter();
      expect(saved.enabled, isTrue);
      // Галочка «По сроку «Прогноз»» по умолчанию включена и сохраняется.
      expect(saved.forecast, isTrue);

      final button = tester.widget<ToggleIconButton>(
        find.widgetWithIcon(ToggleIconButton, Icons.filter_list),
      );
      expect(button.active, isTrue);
    });

    testWidgets('пустой результат фильтра подсказывает про фильтр',
        (tester) async {
      final repo = container.read(reviewRepositoryProvider);
      final types = await repo.reviewTypes();
      await repo.saveReviewFilter(
        ReviewFilter(
          enabled: true,
          typeUuids: {bytesToUuid(types.first.uuid)},
        ),
      );

      await pumpScreen(tester);

      expect(find.textContaining('Под фильтр ничего не подходит'), findsOneWidget);
      expect(find.textContaining('Обзоров нет'), findsNothing);
    });
  });

  testWidgets('удержание 1 с в нижней панели прячет обзоры и ведёт к задачам',
      (tester) async {
    await container.read(appStateProvider.notifier).setReviewsMode(true);

    // Экран-«пуск»: обзоры открываются поверх, как в программе.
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
                      builder: (_) => const ReviewsScreen(),
                    ),
                  ),
                  child: const Text('к задачам'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('к задачам'));
    await tester.pumpAndSettle();
    expect(find.byType(ReviewsScreen), findsOneWidget);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ScreenBottomBarHoldArea)),
    );
    await tester.pump(const Duration(milliseconds: 1100));
    await gesture.up();
    await tester.pumpAndSettle();

    // Обзоры спрятаны, экран обзоров закрыт; калькулятор не трогается.
    expect(container.read(appStateProvider).reviewsEnabled, isFalse);
    expect(find.byType(ReviewsScreen), findsNothing);
    expect(find.text('к задачам'), findsOneWidget);
  });
}
