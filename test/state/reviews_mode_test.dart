// Обзоры: по умолчанию спрятаны, включаются только в калькуляторе
// (удержание 2 с), переключение сохраняется в settings и переживает
// перезапуск. Галочка «Кнопка калькулятора» обзоры не выключает:
// калькулятор и обзор живут независимо.

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/view/view_elements.dart' show viewOff;
import 'package:py_tasks2/state/app_state.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    await container.read(appStateProvider.notifier).init();
  });

  tearDown(() async {
    container.dispose();
    await db.close();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = false;
  });

  test('по умолчанию обзоры спрятаны', () {
    expect(container.read(appStateProvider).reviewsEnabled, isFalse);
  });

  test('включение обзоров сохраняется и переживает перезапуск', () async {
    await container.read(appStateProvider.notifier).setReviewsMode(true);
    expect(container.read(appStateProvider).reviewsEnabled, isTrue);

    // «Перезапуск»: новый контейнер поверх той же базы.
    final restarted = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(restarted.dispose);
    await restarted.read(appStateProvider.notifier).init();
    expect(restarted.read(appStateProvider).reviewsEnabled, isTrue);
  });

  test('выключение прячет обзоры', () async {
    await container.read(appStateProvider.notifier).setReviewsMode(true);
    await container.read(appStateProvider.notifier).setReviewsMode(false);
    expect(container.read(appStateProvider).reviewsEnabled, isFalse);
  });

  test('галочка «Кнопка калькулятора» обзоры не выключает', () async {
    await container.read(appStateProvider.notifier).setReviewsMode(true);

    // Прячем кнопку калькулятора настройкой вида — обзор остаётся.
    await container
        .read(viewStoreProvider)
        .setOverride('reviewsButton', viewOff);
    await container.read(appStateProvider.notifier).reloadView();

    expect(container.read(appStateProvider).reviewsEnabled, isTrue);
  });

  test('старое значение «reviews» читается как включённые обзоры', () async {
    // До этой правки в settings лежал «режим»: 'reviews' или 'calculator'.
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(key: 'review.mode', value: 'reviews'),
        );

    final restarted = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(restarted.dispose);
    await restarted.read(appStateProvider.notifier).init();

    expect(restarted.read(appStateProvider).reviewsEnabled, isTrue);
  });
}
