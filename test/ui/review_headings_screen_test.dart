// Проверки экрана настройки заголовков обзоров: добавление,
// переименование, порядок и запрет удаления используемого заголовка.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/review_repository.dart'
    show ReviewBlockInput, ReviewBlockKinds;
import 'package:py_tasks2/core/id/id_codec.dart' show bytesToUuid;
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/ui/review_headings_screen.dart';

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

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ReviewHeadingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('«+» добавляет заголовок в конец списка', (tester) async {
    await pumpScreen(tester);
    final repo = container.read(reviewRepositoryProvider);

    await tester.tap(find.byTooltip('Добавить заголовок'));
    await tester.pumpAndSettle();

    final headings = await repo.reviewHeadings();
    expect(headings.single.name, 'Новый заголовок');
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('переименование сохраняется в базу', (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    await repo.createReviewHeading('Старое имя');
    await pumpScreen(tester);

    await tester.enterText(find.byType(TextField), 'Новое имя');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect((await repo.reviewHeadings()).single.name, 'Новое имя');
  });

  testWidgets('стрелка «Ниже» меняет порядок в базе', (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    await repo.createReviewHeading('Первый');
    await repo.createReviewHeading('Второй');
    await pumpScreen(tester);

    expect(
      (await repo.reviewHeadings()).map((h) => h.name).toList(),
      ['Первый', 'Второй'],
    );

    await tester.tap(find.byTooltip('Ниже').first);
    await tester.pumpAndSettle();

    expect(
      (await repo.reviewHeadings()).map((h) => h.name).toList(),
      ['Второй', 'Первый'],
    );
  });

  testWidgets('свободный заголовок удаляется', (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    await repo.createReviewHeading('Свободный');
    await pumpScreen(tester);

    await tester.tap(find.byTooltip('Удалить заголовок'));
    await tester.pumpAndSettle();

    expect(await repo.reviewHeadings(), isEmpty);
  });

  testWidgets('используемый заголовок не удаляется', (tester) async {
    final repo = container.read(reviewRepositoryProvider);
    final heading = await repo.createReviewHeading('В обзоре');
    final types = await repo.reviewTypes();
    final day = types.firstWhere((t) => t.name == 'День');
    await repo.createReview(
      typeUuid: day.uuid,
      date: DateTime(2026, 11, 27),
      blocks: [
        ReviewBlockInput(
          kind: ReviewBlockKinds.heading,
          value: bytesToUuid(heading.uuid),
        ),
      ],
    );

    await pumpScreen(tester);
    await tester.tap(find.byTooltip('Удалить заголовок'));
    await tester.pumpAndSettle();

    expect(
      find.text('Заголовок используется в обзорах — удаление запрещено'),
      findsOneWidget,
    );
    expect((await repo.reviewHeadings()).single.name, 'В обзоре');
  });
}
