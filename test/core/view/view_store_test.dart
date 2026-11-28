// Проверки хранилища настроек вида: отклонения пишутся, читаются,
// удаляются; чужие ключи (device_id) в отклонения не попадают.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/view/view_elements.dart';
import 'package:py_tasks2/core/view/view_store.dart';

void main() {
  late AppDatabase db;
  late ViewStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = ViewStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('свежая база — отклонений нет, всё по дефолту', () async {
    // device_id в settings уже лежит (его пишет beforeOpen), но без
    // префикса 'view.' — в отклонения вида не попадает.
    expect(await store.loadOverrides(), isEmpty);
  });

  test('сохранили отклонение — читается обратно', () async {
    await store.setOverride('reviewsButton', viewOff);
    final overrides = await store.loadOverrides();
    expect(overrides['view.reviewsButton'], viewOff);
  });

  test('убрали отклонение — снова пусто', () async {
    await store.setOverride('checkbox', viewOff);
    await store.clearOverride('checkbox');
    expect(await store.loadOverrides(), isEmpty);
  });
}