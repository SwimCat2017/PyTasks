// ─────────────────────────────────────────────────────────────────────────
// hotkey_binding.dart — модель глобальной горячей клавиши
//
// Одна комбинация: набор модификаторов (Ctrl/Alt/Shift/Win) + основная
// клавиша. Основная клавиша хранится как Flutter `LogicalKeyboardKey`:
// это стабильный идентификатор (keyId), не зависящий от раскладки.
//
// JSON-формат (settings «hotkey.batchCreate»):
//   {"ctrl": bool, "alt": bool, "shift": bool, "meta": bool,
//    "key": <int keyId LogicalKeyboardKey>}
//
// Отсутствие значения в settings = «дефолт» (Ctrl+5). Битое значение
// трактуется как «не сохранено» (мусор не роняет чтение — тот же
// принцип, что у habitConfig и rulesFromJson).
//
// Валидация (согласовано с пользователем):
//  1) должен быть хотя бы один модификатор;
//  2) сама клавиша — не модификатор (иначе «Ctrl+Shift» без клавиши);
//  3) не зарезервирована системой (Alt+F4 закрывает окно).
// Одиночные клавиши не регистрируем: ОС-хоткей перехватывает глобально,
// случайное нажатие одной клавиши — слишком опасное поведение.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert';

import 'package:flutter/services.dart';

/// Комбинация модификаторов + одна клавиша.
class HotkeyBinding {
  const HotkeyBinding({
    required this.key,
    this.ctrl = false,
    this.alt = false,
    this.shift = false,
    this.meta = false,
  });

  /// Основная клавиша. Храним `LogicalKeyboardKey` (в JSON — keyId):
  /// стабильный идентификатор Flutter, не зависящий от раскладки.
  final LogicalKeyboardKey key;

  final bool ctrl;
  final bool alt;
  final bool shift;
  final bool meta;

  /// Дефолт — Ctrl+5 (согласовано).
  static const HotkeyBinding defaultBinding = HotkeyBinding(
    key: LogicalKeyboardKey.digit5,
    ctrl: true,
  );

  /// Есть ли хоть один модификатор.
  bool get hasModifier => ctrl || alt || shift || meta;

  /// Валидна ли комбинация — см. правила в шапке файла.
  bool get isValid {
    if (!hasModifier) return false;
    if (_isModifierKey(key)) return false;
    // Alt+F4 — системное закрытие окна Windows; перехватывать нельзя.
    if (alt && !ctrl && !shift && !meta && key == LogicalKeyboardKey.f4) {
      return false;
    }
    return true;
  }

  /// Человекочитаемая метка для UI: «Ctrl + 5», «Alt + Shift + F2».
  String get label {
    final parts = <String>[];
    if (ctrl) parts.add('Ctrl');
    if (alt) parts.add('Alt');
    if (shift) parts.add('Shift');
    if (meta) parts.add('Win');
    parts.add(key.keyLabel ?? '?');
    return parts.join(' + ');
  }

  /// Кодек в JSON-совместимую Map.
  Map<String, Object?> toJson() => {
        'ctrl': ctrl,
        'alt': alt,
        'shift': shift,
        'meta': meta,
        'key': key.keyId,
      };

  /// JSON-строка — для записи в settings.
  String toJsonString() => jsonEncode(toJson());

  /// Разбор из Map. Мусор и невалидная комбинация → null.
  static HotkeyBinding? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final keyId = raw['key'];
    if (keyId is! int) return null;
    final key = LogicalKeyboardKey.findKeyByKeyId(keyId);
    if (key == null) return null;
    final b = HotkeyBinding(
      key: key,
      ctrl: raw['ctrl'] == true,
      alt: raw['alt'] == true,
      shift: raw['shift'] == true,
      meta: raw['meta'] == true,
    );
    return b.isValid ? b : null;
  }

  /// Разбор из JSON-строки (settings). null/пусто/мусор → null.
  static HotkeyBinding? fromJsonString(String? source) {
    if (source == null || source.isEmpty) return null;
    try {
      return fromJson(jsonDecode(source));
    } on FormatException {
      return null;
    }
  }

  /// Клавиша — сам модификатор (Ctrl/Alt/Shift/Win)?
  static bool _isModifierKey(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.controlLeft ||
      k == LogicalKeyboardKey.controlRight ||
      k == LogicalKeyboardKey.altLeft ||
      k == LogicalKeyboardKey.altRight ||
      k == LogicalKeyboardKey.shiftLeft ||
      k == LogicalKeyboardKey.shiftRight ||
      k == LogicalKeyboardKey.metaLeft ||
      k == LogicalKeyboardKey.metaRight;

  @override
  bool operator ==(Object other) =>
      other is HotkeyBinding &&
      other.key == key &&
      other.ctrl == ctrl &&
      other.alt == alt &&
      other.shift == shift &&
      other.meta == meta;

  @override
  int get hashCode => Object.hash(key, ctrl, alt, shift, meta);

  @override
  String toString() => 'HotkeyBinding($label)';
}