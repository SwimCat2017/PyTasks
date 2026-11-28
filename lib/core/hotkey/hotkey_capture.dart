// ─────────────────────────────────────────────────────────────────────────
// hotkey_capture.dart — распознавание комбинации из нажатия клавиатуры
//
// «Мозг» capture-диалога переназначения хоткея (Настройки → Горячие
// клавиши → «Изменить»): диалог ловит KeyDownEvent, снимает нажатые
// модификаторы с HardwareKeyboard и зовёт captureHotkey. Результат —
// либо готовая комбинация (диалог её возвращает), либо причина отказа
// русским текстом для строки статуса («добавьте модификатор» и т.п.).
//
// Чистая логика: ни виджетов, ни каналов — покрыта тестами целиком.
// Сам диалог (ui/hotkey_capture_dialog.dart, шаг 8) останется тонкой
// оболочкой над этим файлом.
//
// Правила те же, что в HotkeyBinding.isValid (источник правил — он):
//  1) нажатая сама клавиша — модификатор → ждём основную;
//  2) основная без модификатора → «добавьте модификатор»;
//  3) единственный невалидный случай «с модификатором» — Alt+F4
//     (зарезервировано системой).
// Клавиша БЕЗ физического counterparts (раскладко-зависимая: кириллица)
// здесь НЕ распознаётся: комбинация валидна, но упадёт при регистрации
// в ОС — это ловит контроллер (см. hotkey_registrar.dart).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/services.dart';

import 'hotkey_binding.dart';

/// Почему комбинация пока не готова (для строки статуса capture-диалога).
enum HotkeyCaptureIssue {
  /// Основная клавиша нажата БЕЗ модификаторов.
  noModifier,

  /// Само нажатие — клавиша-модификатор (Ctrl/Alt/Shift/Win).
  modifierKey,

  /// Alt+F4 — системное закрытие окна, не регистрируем.
  reservedAltF4,
}

/// Русский текст причины для строки статуса.
/// Прецедент «core даёт UI текст» — rule_text.dart / habit_text.dart.
String hotkeyCaptureIssueText(HotkeyCaptureIssue issue) => switch (issue) {
      HotkeyCaptureIssue.noModifier => 'Добавьте модификатор: Ctrl, Alt, Shift или Win',
      HotkeyCaptureIssue.modifierKey =>
        'Это модификатор — нажмите основную клавишу вместе с ним',
      HotkeyCaptureIssue.reservedAltF4 => 'Alt+F4 зарезервирован системой',
    };

/// Итог попытки: либо готова [binding] (тогда issue null), либо
/// причина [issue] (тогда binding null). Приватный конструктор держит
/// ровно одно из двух ненулевым.
class HotkeyCaptureOutcome {
  const HotkeyCaptureOutcome._(this.binding, this.issue);

  /// Комбинация распознана и валидна.
  const HotkeyCaptureOutcome.ok(HotkeyBinding binding) : this._(binding, null);

  /// Комбинация не готова — причина для статуса.
  const HotkeyCaptureOutcome.problem(HotkeyCaptureIssue issue)
      : this._(null, issue);

  final HotkeyBinding? binding;
  final HotkeyCaptureIssue? issue;

  /// Готова ли комбинация (можно сохранять).
  bool get isOk => binding != null;
}

/// Логическая клавиша — модификатор (левые/правые варианты и общие
/// control/alt/shift/meta)? Такое нажатие не может быть основной клавишей.
bool isModifierLogicalKey(LogicalKeyboardKey key) =>
    key == LogicalKeyboardKey.control ||
    key == LogicalKeyboardKey.controlLeft ||
    key == LogicalKeyboardKey.controlRight ||
    key == LogicalKeyboardKey.alt ||
    key == LogicalKeyboardKey.altLeft ||
    key == LogicalKeyboardKey.altRight ||
    key == LogicalKeyboardKey.shift ||
    key == LogicalKeyboardKey.shiftLeft ||
    key == LogicalKeyboardKey.shiftRight ||
    key == LogicalKeyboardKey.meta ||
    key == LogicalKeyboardKey.metaLeft ||
    key == LogicalKeyboardKey.metaRight;

/// Распознать комбинацию.
///
/// [key] — логическая клавиша нажатия (KeyDownEvent.logicalKey);
/// ctrl/alt/shift/meta — модификаторы, нажатые В МОМЕНТ нажатия
/// (HardwareKeyboard.instance.isControlPressed и т.п.).
HotkeyCaptureOutcome captureHotkey(
  LogicalKeyboardKey key, {
  required bool ctrl,
  required bool alt,
  required bool shift,
  required bool meta,
}) {
  // 1) Само нажатие — модификатор: основной клавиши ещё нет.
  if (isModifierLogicalKey(key)) {
    return const HotkeyCaptureOutcome.problem(HotkeyCaptureIssue.modifierKey);
  }
  final binding = HotkeyBinding(
    key: key,
    ctrl: ctrl,
    alt: alt,
    shift: shift,
    meta: meta,
  );
  // 2–3) Различаем две причины невалидности (правило — в isValid;
  // если там появятся новые — добавить причину и сюда).
  if (!binding.isValid) {
    return binding.hasModifier
        ? const HotkeyCaptureOutcome.problem(
            HotkeyCaptureIssue.reservedAltF4)
        : const HotkeyCaptureOutcome.problem(HotkeyCaptureIssue.noModifier);
  }
  return HotkeyCaptureOutcome.ok(binding);
}