// ─────────────────────────────────────────────────────────────────────────
// review_forecast.dart — блок обзора «Прогноз»: модель и JSON-кодек
//
// Блок хранится одним значением (review_blocks.value) — JSON-строкой:
//   • top    — текст верхней части (после срока);
//   • due    — срок, ключ 'ГГГГ-ММ-ДД' (обязателен при сохранении);
//   • bottom — текст нижней части (после «Сделано»);
//   • percent — «Сделано»: null (пусто) или целое 0–100.
//
// Схема базы не меняется: тип блока задумано добавлять текстом, значение —
// строкой. Чтение терпимое: мусор в JSON не роняет обзор. Строгие
// требования (срок есть и существует, процент в пределах) проверяет
// validateReviewForecastValue — её зовёт репозиторий при сохранении.
//
// Просрочка — для всех мест, где блок виден: срок ≤ сегодня И процент
// пуст. Цвет выбирает UI (AppAppearance.reviewForecastOverdue).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert' show jsonDecode, jsonEncode;

import '../calendar/date_key.dart'
    show dateOfKey, dateTextRuFromKey, dayOnly;

/// Пределы процента «Сделано»: целое 0–100; пусто — не заполнено.
const int reviewForecastPercentMin = 0;
const int reviewForecastPercentMax = 100;

/// Ключи JSON значения блока (стабильны: старые записи базы и дневника
/// отмены читаются этим же кодеком).
const String reviewForecastTopField = 'top';
const String reviewForecastDueField = 'due';
const String reviewForecastBottomField = 'bottom';
const String reviewForecastPercentField = 'percent';

/// Блок «Прогноз»: два текста, срок и процент «Сделано».
class ReviewForecast {
  const ReviewForecast({
    this.topText = '',
    this.dueKey = '',
    this.bottomText = '',
    this.percent,
  });

  /// Текст верхней части (слева).
  final String topText;

  /// Срок — ключ 'ГГГГ-ММ-ДД'; пусто — не задан.
  final String dueKey;

  /// Текст нижней части (слева).
  final String bottomText;

  /// «Сделано»: null — пусто, иначе 0–100.
  final int? percent;

  /// Срок датой; null — не задан или испорчен.
  DateTime? get due => dateOfKey(dueKey);

  /// Срок в виде 'ДД.ММ.ГГГГ'; пусто — срока нет.
  String get dueText => dateTextRuFromKey(dueKey);

  /// Есть ли что показывать в карточке: тексты или срок.
  bool get hasContent =>
      topText.trim().isNotEmpty ||
      bottomText.trim().isNotEmpty ||
      dueKey.trim().isNotEmpty;

  /// Просрочено ли: срок ≤ [today] и процент не заполнен.
  bool isOverdue(DateTime today) {
    final dueDay = due;
    if (dueDay == null || percent != null) return false;
    return !dueDay.isAfter(dayOnly(today));
  }

  Map<String, Object?> toJson() => {
    reviewForecastTopField: topText,
    reviewForecastDueField: dueKey,
    reviewForecastBottomField: bottomText,
    reviewForecastPercentField: percent,
  };

  /// Значение блока для базы и снимка истории.
  String toValue() => jsonEncode(toJson());

  /// Разбор значения блока. Не JSON (или не объект) — считаем строку
  /// верхним текстом: старые/битые данные не должны исчезнуть из показа.
  factory ReviewForecast.fromValue(String raw) {
    final map = _decodeValue(raw);
    if (map == null) {
      final text = raw.trim();
      return ReviewForecast(topText: text);
    }
    final top = map[reviewForecastTopField];
    final due = map[reviewForecastDueField];
    final bottom = map[reviewForecastBottomField];
    return ReviewForecast(
      topText: top is String ? top : '',
      dueKey: due is String ? due.trim() : '',
      bottomText: bottom is String ? bottom : '',
      percent: _percentOf(map[reviewForecastPercentField]),
    );
  }
}

/// Строгая проверка значения блока «Прогноз» для репозитория: срок
/// обязателен и существует в календаре, процент — пусто или целое 0–100.
/// Неверное значение — ArgumentError с понятным текстом.
void validateReviewForecastValue(String raw) {
  final map = _decodeValue(raw);
  if (map == null) {
    throw ArgumentError('Блок «Прогноз»: не задан срок');
  }
  final dueRaw = map[reviewForecastDueField];
  final due = dueRaw is String ? dueRaw.trim() : '';
  if (due.isEmpty) {
    throw ArgumentError('Блок «Прогноз»: не задан срок');
  }
  if (dateOfKey(due) == null) {
    throw ArgumentError('Блок «Прогноз»: некорректный срок "$due"');
  }
  final percentRaw = map[reviewForecastPercentField];
  if (percentRaw == null) return;
  if (percentRaw is String && percentRaw.trim().isEmpty) return;
  final percent = percentRaw is int
      ? percentRaw
      : (percentRaw is num
            ? percentRaw.toInt()
            : int.tryParse(percentRaw is String ? percentRaw.trim() : ''));
  if (percent == null ||
      percent < reviewForecastPercentMin ||
      percent > reviewForecastPercentMax) {
    throw ArgumentError(
      'Блок «Прогноз»: процент «Сделано» — целое от '
      '$reviewForecastPercentMin до $reviewForecastPercentMax',
    );
  }
}

/// JSON-объект значения; null — пусто, не JSON или не объект.
Map<String, dynamic>? _decodeValue(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  try {
    final decoded = jsonDecode(text);
    if (decoded is! Map) return null;
    return decoded.cast<String, dynamic>();
  } on FormatException {
    return null;
  }
}

/// Процент из JSON: null/мусор/вне пределов — пусто (терпимое чтение).
int? _percentOf(Object? raw) {
  final n = raw is int
      ? raw
      : (raw is num
            ? raw.toInt()
            : int.tryParse(raw is String ? raw.trim() : ''));
  if (n == null ||
      n < reviewForecastPercentMin ||
      n > reviewForecastPercentMax) {
    return null;
  }
  return n;
}
