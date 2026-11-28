// Проверки секции «Обзоры» в настройках: переименование пишется в базу,
// стрелки меняют порядок типов.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/ui/review_types_section.dart';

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

  Future<void> pumpSection(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: ReviewTypesSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('стрелка «Ниже» меняет порядок в базе', (tester) async {
    await pumpSection(tester);
    final repo = container.read(reviewRepositoryProvider);
    expect(
      (await repo.reviewTypes()).map((t) => t.name).toList(),
      ['Прогноз', 'День', 'Неделя', 'Месяц', 'Год'],
    );

    // Первая строка — «Прогноз»; опускаем её на одну позицию.
    await tester.tap(find.byTooltip('Ниже').first);
    await tester.pumpAndSettle();

    expect(
      (await repo.reviewTypes()).map((t) => t.name).toList(),
      ['День', 'Прогноз', 'Неделя', 'Месяц', 'Год'],
    );
  });

  testWidgets('переименование сохраняется в базу', (tester) async {
    await pumpSection(tester);
    final repo = container.read(reviewRepositoryProvider);

    // Второе поле сверху — «День».
    await tester.enterText(find.byType(TextField).at(1), 'Дневной');
    // Ждём задержку записи (400 мс).
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(
      (await repo.reviewTypes()).map((t) => t.name).toList(),
      ['Прогноз', 'Дневной', 'Неделя', 'Месяц', 'Год'],
    );
  });
}
