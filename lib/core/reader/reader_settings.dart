// ─────────────────────────────────────────────────────────────────────────
// reader_settings.dart — ЧИСТЫЕ ДАННЫЕ настроек читалки
//
// Модель ReaderSettings, ориентация чтения (ReaderOrientation) и парсинг
// hex. Никаких зависимостей от БД и Riverpod: это позволяет тестировать
// модель без Drift и без контейнера провайдеров (unit-тесты в
// test/core/reader/).
//
// Notifier и провайдер живут в state/reader_settings.dart — там есть
// доступ к appDatabaseProvider (тот же приём, что у BatchCreateHotkey).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../../ui/appearance.dart' show AppAppearance;

/// Ориентация экрана при чтении (настройка reader.orientation).
///
/// Фиксируется только на время, пока открыт экран читалки: вышел из
/// книги — ориентация снова свободная (согласовано 2026-11-27).
/// Действует на Android; на Windows код и подпись просто хранятся.
enum ReaderOrientation {
  /// Портрет — дефолт: привычное чтение с телефона.
  portrait('portrait', 'Портрет'),

  /// Ландшафт — экран повёрнут горизонтально.
  landscape('landscape', 'Ландшафт');

  const ReaderOrientation(this.code, this.label);

  /// Код в settings (reader.orientation).
  final String code;

  /// Подпись для настроек (чипы «Портрет» / «Ландшафт»).
  final String label;
}

/// Ориентация по сохранённому коду: пусто/мусор/неизвестный код —
/// портрет (защита от порчи базы).
ReaderOrientation readerOrientationFromCode(String? code) {
  for (final o in ReaderOrientation.values) {
    if (o.code == code) return o;
  }
  return ReaderOrientation.portrait;
}

/// Immutable-снимок настроек читалки. Меняется только целиком — как
/// AppStateData. Поля не-null: дефолты всегда валидны.
@immutable
class ReaderSettings {
  const ReaderSettings({
    required this.backgroundColor,
    required this.brightness,
    this.bionicEnabled = true,
    this.bionicFactor = AppAppearance.readerBionicFactorDefault,
    this.fontSize = AppAppearance.readerFontSizeDefault,
    this.orientation = ReaderOrientation.portrait,
    this.paragraphSpacing = AppAppearance.readerParagraphSpacingDefault,
  });

  /// Дефолты (совпадают с AppAppearance.*). Первый запуск — эти
  /// значения. Бионика ВКЛЮЧЕНА по умолчанию (согласовано 2026-11-18):
  /// она была включена и в старой версии — не «теряем» привычку.
  /// Ориентация — портрет, расстояние между абзацами — 8 px
  /// (согласовано 2026-11-27).
  static const ReaderSettings defaults = ReaderSettings(
    backgroundColor: AppAppearance.readerBackgroundDefault,
    brightness: AppAppearance.readerBrightnessDefault,
    bionicEnabled: true,
    bionicFactor: AppAppearance.readerBionicFactorDefault,
    fontSize: AppAppearance.readerFontSizeDefault,
    orientation: ReaderOrientation.portrait,
    paragraphSpacing: AppAppearance.readerParagraphSpacingDefault,
  );

  /// Hex-строка '#RRGGBB' (каноническая форма: с решёткой, заглавные).
  /// Сравнение через == идёт по канонической форме toUpperCase().
  final String backgroundColor;

  /// 5..100 (проценты). Проверка в Notifier.setBrightness.
  final int brightness;

  /// Главный рубильник бионики (свитч в настройках). false — жирных
  /// префиксов нет при любой силе.
  final bool bionicEnabled;

  /// Сила бионики в процентах, 0..90, шаг 5. 0 — первый символ
  /// жирным (поведение _boldPrefixLen не меняем: n<1 → 1). Свитч
  /// bionicEnabled — отдельный рубильник; ползунок бионику не
  /// отключает.
  final int bionicFactor;

  /// Размер шрифта книги, 8..48. Дефолт 16 (как в старой версии).
  final double fontSize;

  /// Ориентация экрана при чтении (Android). Портрет — дефолт.
  final ReaderOrientation orientation;

  /// Пустое расстояние между абзацами в пикселях, 0..32, шаг 1.
  /// Дефолт 8 — абзацы дышат, но страница не «рассыпается».
  final double paragraphSpacing;

  ReaderSettings copyWith({
    String? backgroundColor,
    int? brightness,
    bool? bionicEnabled,
    int? bionicFactor,
    double? fontSize,
    ReaderOrientation? orientation,
    double? paragraphSpacing,
  }) {
    return ReaderSettings(
      backgroundColor: backgroundColor ?? this.backgroundColor,
      brightness: brightness ?? this.brightness,
      bionicEnabled: bionicEnabled ?? this.bionicEnabled,
      bionicFactor: bionicFactor ?? this.bionicFactor,
      fontSize: fontSize ?? this.fontSize,
      orientation: orientation ?? this.orientation,
      paragraphSpacing: paragraphSpacing ?? this.paragraphSpacing,
    );
  }

  /// Color для Scaffold.background. Невалидный hex — дефолт (защита
  /// от порчи базы вручную; см. parseHexOrNull).
  Color get backgroundAsColor =>
      parseHexOrNull(backgroundColor) ??
      parseHexOrNull(AppAppearance.readerBackgroundDefault)!;

  /// Затемнение поверх текста: 0.0 (яркость 100) .. 0.475 (яркость 5).
  /// Максимум 0.5 — при 5% текст ещё читается; 0.475 — 2.5% запаса
  /// на случай, если поверх окажутся тонкие линии. Формула:
  /// (100 - b) / 100 * 0.5.
  double get dimOpacity =>
      ((AppAppearance.readerBrightnessMax - brightness) /
              AppAppearance.readerBrightnessMax) *
          0.5;

  /// '#RRGGBB' → Color. null — не hex-формат. Не бросаем: одно битое
  /// значение не должно ронять читалку — принцип «мусор в базе =
  /// дефолт в UI». Публичный: Notifier тоже использует для проверки.
  static Color? parseHexOrNull(String hex) {
    final h = hex.startsWith('#') ? hex.substring(1) : hex;
    if (h.length != 6) return null;
    final v = int.tryParse(h, radix: 16);
    if (v == null) return null;
    return Color(0xFF000000 | v);
  }

  /// Канонический вид '#RRGGBB' (заглавные, с решёткой). Невалидный
  /// вход — null: вызывающий сам решает, что делать (Notifier.load
  /// подставит дефолт; setBackgroundColor — ArgumentError).
  static String? canonicalHex(String hex) {
    final v = parseHexOrNull(hex);
    if (v == null) return null;
    final r = (v.value >> 16) & 0xFF;
    final g = (v.value >> 8) & 0xFF;
    final b = v.value & 0xFF;
    return '#'
        '${r.toRadixString(16).padLeft(2, '0').toUpperCase()}'
        '${g.toRadixString(16).padLeft(2, '0').toUpperCase()}'
        '${b.toRadixString(16).padLeft(2, '0').toUpperCase()}';
  }

  @override
  bool operator ==(Object other) =>
      other is ReaderSettings &&
      other.backgroundColor.toUpperCase() == backgroundColor.toUpperCase() &&
      other.brightness == brightness &&
      other.bionicEnabled == bionicEnabled &&
      other.bionicFactor == bionicFactor &&
      other.fontSize == fontSize &&
      other.orientation == orientation &&
      other.paragraphSpacing == paragraphSpacing;

  @override
  int get hashCode => Object.hash(
        backgroundColor.toUpperCase(),
        brightness,
        bionicEnabled,
        bionicFactor,
        fontSize,
        orientation,
        paragraphSpacing,
      );
}