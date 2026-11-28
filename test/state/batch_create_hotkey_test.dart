// ─────────────────────────────────────────────────────────────────────────
// batch_create_hotkey_test.dart — настройка глобальной клавиши диалога
//
// Проверяем batchCreateHotkeyProvider (app_state.dart):
//  • дефолт Ctrl+5 (до load, без строки в settings, с мусором — не
//    бросает);
//  • set: состояние + база, переживает «перезапуск» (load в новом
//    контейнере над той же базой), будит слушателя (основа проводки
//    main.dart), та же комбинация — не действие, невалидная —
//    ArgumentError без записи;
//  • reset: дефолт и в состоянии, и в базе.
//
// Контейнеры — над in-memory базой (как в state-тестах проекта);
// значение настройки читаем и напрямую из базы — мимо Notifier.
// ─────────────────────────────────────────────────────────────────────────

import 'package:drift/native.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/hotkey/hotkey_binding.dart';
import 'package:py_tasks2/state/app_state.dart';

/// Контейнер над отдельной in-memory базой.
ProviderContainer _container(AppDatabase db) {
  final c = ProviderContainer(
    overrides: [appDatabaseProvider.overrideWithValue(db)],
  );
  addTearDown(c.dispose);
  return c;
}

/// Значение настройки прямо из базы (мимо Notifier): что реально легло
/// в settings. null — строки нет.
Future<String?> _rawSetting(AppDatabase db) async {
  final query = db.select(db.settings)
    ..where((s) => s.key.equals('hotkey.batchCreate'));
  return (await query.getSingleOrNull())?.value;
}

/// Вторая валидная комбинация для смен (дефолт — Ctrl+5).
const _altF2 = HotkeyBinding(key: LogicalKeyboardKey.f2, alt: true);

void main() {
  group('batchCreateHotkeyProvider: дефолт', () {
    test('до load — Ctrl+5', () {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final c = _container(db);
      expect(c.read(batchCreateHotkeyProvider), HotkeyBinding.defaultBinding);
    });

    test('load без строки в settings — дефолт Ctrl+5', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final c = _container(db);
      await c.read(batchCreateHotkeyProvider.notifier).load();
      expect(c.read(batchCreateHotkeyProvider), HotkeyBinding.defaultBinding);
    });

    test('load с мусором в settings — дефолт, не бросает', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      // Мусор кладём мимо Notifier — прямо в таблицу.
      await db.into(db.settings).insert(
            SettingsCompanion.insert(
              key: 'hotkey.batchCreate',
              value: 'не-json',
            ),
          );
      final c = _container(db);
      await c.read(batchCreateHotkeyProvider.notifier).load();
      expect(c.read(batchCreateHotkeyProvider), HotkeyBinding.defaultBinding);
    });
  });

  group('batchCreateHotkeyProvider: set', () {
    test('сохраняет состояние и базу; load в новом контейнере видит то же',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final c = _container(db);

      await c.read(batchCreateHotkeyProvider.notifier).set(_altF2);
      expect(c.read(batchCreateHotkeyProvider), _altF2);
      expect(HotkeyBinding.fromJsonString(await _rawSetting(db)), _altF2);

      // «Перезапуск»: свежий контейнер над той же базой — load видит.
      final c2 = _container(db);
      await c2.read(batchCreateHotkeyProvider.notifier).load();
      expect(c2.read(batchCreateHotkeyProvider), _altF2);
    });

    test('смена состояния будит слушателя (основа проводки main.dart)',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final c = _container(db);
      final seen = <HotkeyBinding>[];
      c.listen(batchCreateHotkeyProvider, (_, next) => seen.add(next));

      await c.read(batchCreateHotkeyProvider.notifier).set(_altF2);

      expect(seen, [_altF2]); // слушатель (rebind в main.dart) проснулся
    });

    test('та же комбинация — не действие: слушатель молчит', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final c = _container(db);
      await c.read(batchCreateHotkeyProvider.notifier).set(_altF2);
      final seen = <HotkeyBinding>[];
      c.listen(batchCreateHotkeyProvider, (_, next) => seen.add(next));

      await c.read(batchCreateHotkeyProvider.notifier).set(_altF2);

      expect(seen, isEmpty); // ни уведомления…
      // …ни записи в базу не было — там по-прежнему altF2.
      expect(HotkeyBinding.fromJsonString(await _rawSetting(db)), _altF2);
    });

    test('невалидная — ArgumentError, состояние и база не тронуты',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final c = _container(db);
      const bad = HotkeyBinding(key: LogicalKeyboardKey.f2); // без модификатора

      await expectLater(
        c.read(batchCreateHotkeyProvider.notifier).set(bad),
        throwsArgumentError,
      );

      expect(c.read(batchCreateHotkeyProvider), HotkeyBinding.defaultBinding);
      expect(await _rawSetting(db), isNull);
    });
  });

  group('batchCreateHotkeyProvider: reset', () {
    test('возвращает дефолт в состояние и базу', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final c = _container(db);
      await c.read(batchCreateHotkeyProvider.notifier).set(_altF2);

      await c.read(batchCreateHotkeyProvider.notifier).reset();

      expect(c.read(batchCreateHotkeyProvider), HotkeyBinding.defaultBinding);
      expect(
        HotkeyBinding.fromJsonString(await _rawSetting(db)),
        HotkeyBinding.defaultBinding,
      );
    });
  });
}