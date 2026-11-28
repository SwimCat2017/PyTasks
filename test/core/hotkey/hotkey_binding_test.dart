// ─────────────────────────────────────────────────────────────────────────
// hotkey_binding_test.dart — модель глобальной горячей клавиши
//
// Проверяем: кодек JSON (round-trip), мусор → null, правила валидации
// (≥1 модификатор, ключ не модификатор, Alt+F4 запрещён), метку и
// сравнение. Никакой регистрации ОС здесь нет — это чистый Dart.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/hotkey/hotkey_binding.dart';

void main() {
  group('HotkeyBinding.defaultBinding', () {
    test('Ctrl+5 и валидна', () {
      expect(HotkeyBinding.defaultBinding.key, LogicalKeyboardKey.digit5);
      expect(HotkeyBinding.defaultBinding.ctrl, isTrue);
      expect(HotkeyBinding.defaultBinding.isValid, isTrue);
      expect(HotkeyBinding.defaultBinding.label, 'Ctrl + 5');
    });
  });

  group('HotkeyBinding: JSON round-trip', () {
    test('Ctrl+5', () {
      final b = HotkeyBinding.defaultBinding;
      expect(HotkeyBinding.fromJsonString(b.toJsonString()), b);
    });

    test('Alt+Shift+F2', () {
      const b = HotkeyBinding(
        key: LogicalKeyboardKey.f2,
        alt: true,
        shift: true,
      );
      expect(HotkeyBinding.fromJsonString(b.toJsonString()), b);
    });

    test('все модификаторы + Q', () {
      const b = HotkeyBinding(
        key: LogicalKeyboardKey.keyQ,
        ctrl: true,
        alt: true,
        shift: true,
        meta: true,
      );
      expect(HotkeyBinding.fromJsonString(b.toJsonString()), b);
      expect(b.label, 'Ctrl + Alt + Shift + Win + Q');
    });
  });

  group('HotkeyBinding: мусор → null', () {
    test('null / пусто / мусор / не-Map', () {
      expect(HotkeyBinding.fromJsonString(null), isNull);
      expect(HotkeyBinding.fromJsonString(''), isNull);
      expect(HotkeyBinding.fromJsonString('not-json'), isNull);
      expect(HotkeyBinding.fromJsonString('[]'), isNull);
      expect(HotkeyBinding.fromJsonString('{}'), isNull);
    });

    test('нет key / key не int', () {
      expect(HotkeyBinding.fromJson({'ctrl': true}), isNull);
      expect(HotkeyBinding.fromJson({'ctrl': true, 'key': 'x'}), isNull);
    });

    test('неизвестный keyId', () {
      expect(
        HotkeyBinding.fromJson({'ctrl': true, 'key': 0x7fffffff}),
        isNull,
      );
    });
  });

  group('HotkeyBinding: валидация', () {
    test('нет модификатора → невалидно', () {
      const b = HotkeyBinding(key: LogicalKeyboardKey.f2);
      expect(b.isValid, isFalse);
      expect(HotkeyBinding.fromJsonString(b.toJsonString()), isNull);
    });

    test('клавиша-модификатор → невалидно', () {
      const b = HotkeyBinding(
        key: LogicalKeyboardKey.controlLeft,
        ctrl: true,
      );
      expect(b.isValid, isFalse);
    });

    test('Alt+F4 запрещён', () {
      const b = HotkeyBinding(key: LogicalKeyboardKey.f4, alt: true);
      expect(b.isValid, isFalse);
    });

    test('Ctrl+Alt+F4 — можно', () {
      const b = HotkeyBinding(
        key: LogicalKeyboardKey.f4,
        ctrl: true,
        alt: true,
      );
      expect(b.isValid, isTrue);
    });
  });

  group('HotkeyBinding: == и hashCode', () {
    test('равные', () {
      const a = HotkeyBinding(key: LogicalKeyboardKey.digit5, ctrl: true);
      const b = HotkeyBinding(key: LogicalKeyboardKey.digit5, ctrl: true);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('разные', () {
      const a = HotkeyBinding(key: LogicalKeyboardKey.digit5, ctrl: true);
      const b = HotkeyBinding(key: LogicalKeyboardKey.digit5, alt: true);
      expect(a, isNot(b));
    });
  });
}