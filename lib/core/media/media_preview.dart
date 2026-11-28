// ─────────────────────────────────────────────────────────────────────────
// media_preview.dart — переопределения превью в списке (код 25)
//
// В обычном случае превью строки задаётся глобальными настройками
// (media.listPreviewCols/Rows/Height). Задача может переопределить
// любое поле у себя — тогда она смотрит «по-своему» и не зависит от
// смены глобальных настроек.
//
// Все поля nullable: null — «наследовать». Так merge(effective) работает
// простым «где не null — перекрываем».
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert' show jsonDecode, jsonEncode;

/// Переопределения превью для одной задачи. Любое поле может быть null
/// (тогда берётся глобальное значение).
class MediaPreviewOverride {
  const MediaPreviewOverride({
    this.cols,
    this.rows,
    this.height,
    this.showInList,
  });

  /// Колонок в сетке превью (1..6).
  final int? cols;

  /// Строк в сетке превью (1..4).
  final int? rows;

  /// Высота одной строки сетки, px (30..200).
  final int? height;

  /// Показывать ли превью в списке (глобально + per-task).
  /// false — не растим строку, даже если медиа есть.
  final bool? showInList;

  /// Слить с глобальными: не-null поля перекрывают. Приведение
  /// диапазонов делает здесь же — чтобы мусорные значения из базы не
  /// доехали до виджета (например, cols: 0 или height: 99999).
  MediaPreviewOverride merge(MediaPreviewOverride global) {
    return MediaPreviewOverride(
      cols: _clampInt(cols ?? global.cols, 1, 6),
      rows: _clampInt(rows ?? global.rows, 1, 4),
      height: _clampInt(height ?? global.height, 30, 200),
      showInList: showInList ?? global.showInList,
    );
  }

  bool get isEmpty =>
      cols == null && rows == null && height == null && showInList == null;

  Map<String, dynamic> toJson() => {
    if (cols != null) 'cols': cols,
    if (rows != null) 'rows': rows,
    if (height != null) 'height': height,
    if (showInList != null) 'showInList': showInList,
  };

  /// Терпимый разбор. null/мусор — пустое переопределение (все поля
  /// null = «всё глобальное»). Отдельные битые поля просто игнорируются.
  static MediaPreviewOverride fromJson(Object? raw) {
    if (raw is! Map) return const MediaPreviewOverride();
    return MediaPreviewOverride(
      cols: _asInt(raw['cols']),
      rows: _asInt(raw['rows']),
      height: _asInt(raw['height']),
      showInList: _asBool(raw['showInList']),
    );
  }

  static int? _asInt(Object? v) => v is int ? v : null;
  static bool? _asBool(Object? v) => v is bool ? v : null;

  static int? _clampInt(int? v, int lo, int hi) {
    if (v == null) return null;
    if (v < lo) return lo;
    if (v > hi) return hi;
    return v;
  }
}

/// Разобрать JSON-строку атрибута 25. null/пусто/мусор — пустое
/// переопределение.
MediaPreviewOverride parsePreviewOverride(String? raw) {
  if (raw == null || raw.isEmpty) return const MediaPreviewOverride();
  try {
    return MediaPreviewOverride.fromJson(jsonDecode(raw));
  } catch (_) {
    return const MediaPreviewOverride();
  }
}

/// Сериализовать. Пустое переопределение — '{}' (строка есть, но
/// ничего не перекрыто; так проще отличать «задача явно сбросила»
/// от «поля нет»). В коде проекта пустые override не пишем — но
/// функция должна работать честно.
String encodePreviewOverride(MediaPreviewOverride o) => jsonEncode(o.toJson());