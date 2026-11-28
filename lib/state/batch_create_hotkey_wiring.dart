// ─────────────────────────────────────────────────────────────────────────
// batch_create_hotkey_wiring.dart — соединение настройки и регистрации
// глобальной горячей клавиши (вызывается из main.dart)
//
// main.dart держит только «скелет» (окно, тема, runApp): связка
// «настройка batchCreateHotkeyProvider → BatchCreateHotkeyController.rebind»
// вынесена сюда, чтобы её можно было тестировать без окна и плагинов —
// с FakeHotkeyRegistrar и обычным контейнером.
//
// Обязанности:
//  1) первичная регистрация: зарегистрировать в ОС ТЕКУЩЕЕ значение
//     настройки (main.dart уже позвал load() — в контейнере значение
//     из базы, а не дефолт);
//  2) слушатель контейнера: каждое изменение настройки → rebind.
//     Согласовано (2026-11-17): при неудачном rebind (false) настройка
//     НЕ откатывается — сохраняется новая, слушатель false молча
//     пропускает; клавиша мёртва до следующей смены/перезапуска.
//
// Сам файл платформу не проверяет: Windows-only — решение main.dart
// (фича согласована только для Windows); тестам платформа не нужна.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:py_tasks2/core/hotkey/hotkey_binding.dart';
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/state/batch_create_hotkey_controller.dart';

/// Включить глобальную клавишу «Добавить список задач»:
/// зарегистрировать текущую настройку и следить за её изменениями.
///
/// Вызывается ОДИН раз при старте (main.dart, только Windows), после
/// того как настройка прочитана из базы (BatchCreateHotkey.load).
/// Возвращает true, если первичная регистрация удалась; false —
/// клавиша не действует (сбой каналов плагина), но слушатель стоит:
/// следующая смена настройки попробует снова.
Future<bool> wireBatchCreateHotkey({
  required ProviderContainer container,
  required BatchCreateHotkeyController controller,
}) async {
  // Подписка ДО первого значения: перемена настройки, случись она
  // во время регистрации, не потеряется (стандарт против гонок; на
  // старте UI ещё нет и гонки быть не может, но порядок дешёвый и
  // правильный).
  container.listen<HotkeyBinding>(
    batchCreateHotkeyProvider,
    (_, next) => unawaited(controller.rebind(next)),
  );
  // Первичная регистрация: что в настройке сейчас (после load() —
  // значение из базы; без load() — дефолт Ctrl+5). Валидность здесь
  // не проверяем: провайдер и fromJson, и set() не пускают невалидное
  // в состояние — rebind его не увидит.
  return controller.rebind(container.read(batchCreateHotkeyProvider));
}