// ─────────────────────────────────────────────────────────────────────────
// hotkey_registrar_test.dart — регистратор глобальной горячей клавиши
//
// Проверяем:
//  1. hotKeyFromBinding — мост в модель пакета: логическая клавиша (как в
//     HotkeyBinding), список модификаторов, системный scope; невалидная
//     комбинация → ArgumentError;
//  2. FakeHotkeyRegistrar — контракт интерфейса: bind/unbind, замена,
//     имитация сбоя (failNextBinds).
//
// IoHotkeyRegistrar тестами НЕ покрыт: за ним настоящие каналы плагина
// hotkey_manager (в тестовой среде их нет) — он проверяется запуском на
// Windows. Логика контракта продублирована фейком.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:py_tasks2/core/hotkey/hotkey_binding.dart';
import 'package:py_tasks2/core/hotkey/hotkey_registrar.dart';

void main() {
  group('hotKeyFromBinding', () {
    test('Ctrl+5 → логическая 5, MOD control, системный scope', () {
      final hotKey = hotKeyFromBinding(HotkeyBinding.defaultBinding);
      expect(hotKey.key, LogicalKeyboardKey.digit5);
      expect(hotKey.modifiers, [HotKeyModifier.control]);
      expect(hotKey.scope, HotKeyScope.system);
      expect(hotKey.identifier, isNotEmpty); // uuid — свежий на каждый bind
    });

    test('все четыре модификатора — в фиксированном порядке', () {
      const b = HotkeyBinding(
        key: LogicalKeyboardKey.f2,
        ctrl: true,
        alt: true,
        shift: true,
        meta: true,
      );
      final hotKey = hotKeyFromBinding(b);
      expect(hotKey.key, LogicalKeyboardKey.f2);
      expect(hotKey.modifiers, [
        HotKeyModifier.control,
        HotKeyModifier.alt,
        HotKeyModifier.shift,
        HotKeyModifier.meta,
      ]);
    });

    test('невалидная комбинация → ArgumentError', () {
      const b = HotkeyBinding(key: LogicalKeyboardKey.f2); // без модификатора
      expect(() => hotKeyFromBinding(b), throwsArgumentError);
    });

  });

  group('FakeHotkeyRegistrar', () {
    test('по умолчанию ничего не привязано', () {
      final r = FakeHotkeyRegistrar();
      expect(r.current, isNull);
      expect(r.isBound, isFalse);
    });

    test('bind запоминает комбинацию; нажатие зовёт колбэк', () async {
      final r = FakeHotkeyRegistrar();
      var pressed = 0;
      await r.bind(HotkeyBinding.defaultBinding, () => pressed++);
      expect(r.current, HotkeyBinding.defaultBinding);
      expect(r.isBound, isTrue);
      r.simulatePress();
      expect(pressed, 1);
    });

    test('нажатие без привязки — безопасный no-op', () {
      final r = FakeHotkeyRegistrar();
      r.simulatePress(); // должен просто не бросить
    });

    test('unbind освобождает: нажатие больше не зовёт', () async {
      final r = FakeHotkeyRegistrar();
      var pressed = 0;
      await r.bind(HotkeyBinding.defaultBinding, () => pressed++);
      await r.unbind();
      expect(r.current, isNull);
      expect(r.isBound, isFalse);
      r.simulatePress();
      expect(pressed, 0);
    });

    test('unbind без привязки — no-op', () async {
      final r = FakeHotkeyRegistrar();
      await r.unbind(); // должен просто не бросить
      expect(r.current, isNull);
    });

    test('bind заменяет прежнюю комбинацию', () async {
      final r = FakeHotkeyRegistrar();
      var oldPressed = 0;
      var newPressed = 0;
      await r.bind(HotkeyBinding.defaultBinding, () => oldPressed++);
      const altF2 = HotkeyBinding(key: LogicalKeyboardKey.f2, alt: true);
      await r.bind(altF2, () => newPressed++);
      expect(r.current, altF2);
      r.simulatePress();
      expect(newPressed, 1); // зовётся новая
      expect(oldPressed, 0); // не старая
    });

    test('невалидная комбинация → ArgumentError, текущая НЕ тронута',
        () async {
      final r = FakeHotkeyRegistrar();
      await r.bind(HotkeyBinding.defaultBinding, () {});
      const bad = HotkeyBinding(key: LogicalKeyboardKey.f2); // без модификатора
      await expectLater(r.bind(bad, () {}), throwsArgumentError);
      expect(r.current, HotkeyBinding.defaultBinding); // прежняя на месте
    });

    test('failNextBinds: bind бросает, регистрация пропадает', () async {
      final r = FakeHotkeyRegistrar();
      await r.bind(HotkeyBinding.defaultBinding, () {});
      r.failNextBinds = 1;
      const altF2 = HotkeyBinding(key: LogicalKeyboardKey.f2, alt: true);
      await expectLater(r.bind(altF2, () {}), throwsStateError);
      // Контракт: прежняя уже снята, новая не встала — «без регистрации».
      // Откат — дело вызывателя (контроллер, шаг 4).
      expect(r.current, isNull);
      expect(r.failNextBinds, 0); // очередь сбоев пуста
    });

    test('после сбоя можно привязать заново', () async {
      final r = FakeHotkeyRegistrar();
      await r.bind(HotkeyBinding.defaultBinding, () {});
      r.failNextBinds = 1;
      const altF2 = HotkeyBinding(key: LogicalKeyboardKey.f2, alt: true);
      await expectLater(r.bind(altF2, () {}), throwsStateError);
      await r.bind(HotkeyBinding.defaultBinding, () {});
      expect(r.isBound, isTrue);
    });
  });
}