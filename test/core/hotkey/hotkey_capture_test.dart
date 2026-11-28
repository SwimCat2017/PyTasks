// ─────────────────────────────────────────────────────────────────────────
// hotkey_capture_test.dart — распознавание комбинации из нажатия
//
// Проверяем: готовые комбинации (все модификаторы, «голые» клавиши,
// numpad), все причины отказа (без модификатора / сама клавиша —
// модификатор / Alt+F4), тексты причин и isModifierLogicalKey.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/hotkey/hotkey_binding.dart';
import 'package:py_tasks2/core/hotkey/hotkey_capture.dart';

void main() {
  group('captureHotkey: готовые комбинации', () {
    test('Ctrl+5 → дефолтная комбинация', () {
      final r = captureHotkey(
        LogicalKeyboardKey.digit5,
        ctrl: true,
        alt: false,
        shift: false,
        meta: false,
      );
      expect(r.isOk, isTrue);
      expect(r.binding, HotkeyBinding.defaultBinding);
      expect(r.issue, isNull);
    });

    test('Alt+Shift+F2', () {
      final r = captureHotkey(
        LogicalKeyboardKey.f2,
        ctrl: false,
        alt: true,
        shift: true,
        meta: false,
      );
      expect(
        r.binding,
        const HotkeyBinding(key: LogicalKeyboardKey.f2, alt: true, shift: true),
      );
    });

    test('Win+Q', () {
      final r = captureHotkey(
        LogicalKeyboardKey.keyQ,
        ctrl: false,
        alt: false,
        shift: false,
        meta: true,
      );
      expect(
        r.binding,
        const HotkeyBinding(key: LogicalKeyboardKey.keyQ, meta: true),
      );
    });

    test('Ctrl+numpad5 — «голая» клавиша тоже основная', () {
      final r = captureHotkey(
        LogicalKeyboardKey.numpad5,
        ctrl: true,
        alt: false,
        shift: false,
        meta: false,
      );
      expect(r.isOk, isTrue);
      expect(r.binding?.key, LogicalKeyboardKey.numpad5);
    });
  });

  group('captureHotkey: причины отказа', () {
    test('основная без модификатора → noModifier', () {
      final r = captureHotkey(
        LogicalKeyboardKey.digit5,
        ctrl: false,
        alt: false,
        shift: false,
        meta: false,
      );
      expect(r.isOk, isFalse);
      expect(r.binding, isNull);
      expect(r.issue, HotkeyCaptureIssue.noModifier);
    });

    test('f4 БЕЗ модификатора → noModifier, не reservedAltF4', () {
      // Порядок проверок: без модификатора любая клавиша — «добавьте
      // модификатор», зарезервированность тут ни при чём.
      final r = captureHotkey(
        LogicalKeyboardKey.f4,
        ctrl: false,
        alt: false,
        shift: false,
        meta: false,
      );
      expect(r.issue, HotkeyCaptureIssue.noModifier);
    });

    test('нажатие-модификатор → modifierKey (все 12 клавиш)', () {
      const modifiers = [
        LogicalKeyboardKey.control,
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.controlRight,
        LogicalKeyboardKey.alt,
        LogicalKeyboardKey.altLeft,
        LogicalKeyboardKey.altRight,
        LogicalKeyboardKey.shift,
        LogicalKeyboardKey.shiftLeft,
        LogicalKeyboardKey.shiftRight,
        LogicalKeyboardKey.meta,
        LogicalKeyboardKey.metaLeft,
        LogicalKeyboardKey.metaRight,
      ];
      for (final k in modifiers) {
        final r = captureHotkey(
          k,
          ctrl: true,
          alt: false,
          shift: false,
          meta: false,
        );
        expect(r.isOk, isFalse, reason: '$k должен распознаваться как модификатор');
        expect(r.issue, HotkeyCaptureIssue.modifierKey, reason: '$k');
      }
    });

    test('Alt+F4 → reservedAltF4', () {
      final r = captureHotkey(
        LogicalKeyboardKey.f4,
        ctrl: false,
        alt: true,
        shift: false,
        meta: false,
      );
      expect(r.isOk, isFalse);
      expect(r.issue, HotkeyCaptureIssue.reservedAltF4);
    });

    test('Ctrl+Alt+F4 — можно', () {
      final r = captureHotkey(
        LogicalKeyboardKey.f4,
        ctrl: true,
        alt: true,
        shift: false,
        meta: false,
      );
      expect(r.isOk, isTrue);
    });
  });

  group('hotkeyCaptureIssueText', () {
    test('у каждой причины непустой русский текст', () {
      for (final i in HotkeyCaptureIssue.values) {
        expect(hotkeyCaptureIssueText(i), isNotEmpty, reason: '$i');
      }
      // Тексты не обязаны быть дословно этими — тест держит смысл.
      expect(
        hotkeyCaptureIssueText(HotkeyCaptureIssue.noModifier),
        contains('модификатор'),
      );
    });
  });

  group('isModifierLogicalKey', () {
    test('модификаторы — true; основные клавиши — false', () {
      const modifiers = [
        LogicalKeyboardKey.control,
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.altLeft,
        LogicalKeyboardKey.altRight,
        LogicalKeyboardKey.shift,
        LogicalKeyboardKey.shiftRight,
        LogicalKeyboardKey.meta,
        LogicalKeyboardKey.metaLeft,
      ];
      const mains = [
        LogicalKeyboardKey.digit5,
        LogicalKeyboardKey.f2,
        LogicalKeyboardKey.keyQ,
        LogicalKeyboardKey.space,
        LogicalKeyboardKey.numpad5,
      ];
      for (final k in modifiers) {
        expect(isModifierLogicalKey(k), isTrue, reason: '$k');
      }
      for (final k in mains) {
        expect(isModifierLogicalKey(k), isFalse, reason: '$k');
      }
    });
  });
}