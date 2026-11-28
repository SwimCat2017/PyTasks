// ─────────────────────────────────────────────────────────────────────────
// review_filter.dart — настройки фильтра списка обзоров
//
// Фильтр — настройка ПРОГРАММЫ, а не действие пользователя: в дневник
// отмены не пишется, хранится строкой settings ключом 'review.filter'
// (см. ReviewRepository.reviewFilter / saveReviewFilter).
//
// Правило отбора при включённом фильтре:
//   • тип обзора — из отмеченных (выборку по типам делает репозиторий,
//     здесь — только даты);
//   • дата-«кратность»: неделя — тот же день недели, месяц — то же число
//     месяца (31-е в коротком месяце — его последний день), год — то же
//     число и месяц, что у сегодняшнего дня. Считаем и в прошлое, и в
//     будущее (n = 0, ±1, ±2, …);
//   • вокруг каждой найденной даты-кратности включается диапазон
//     «дней до» … «дней после»;
//   • «По сроку «Прогноз»» (по умолчанию включено): дополнительно
//     подходят обзоры, у которых есть ВЫДЕЛЕННЫЙ блок «Прогноз», а его
//     срок подходит под те же правила дат.
// Ни один период не отмечен — дат-кратностей нет: фильтр только по типам.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert' show jsonDecode, jsonEncode;

import '../calendar/date_key.dart' show dayOnly;

/// Ключ строки настроек фильтра в таблице settings.
const String reviewFilterSettingKey = 'review.filter';

/// Предел «дней до/после»: защита от арифметики на миллиардах дней
/// (в поле диалога — не больше 4 цифр).
const int reviewFilterMaxDays = 9999;

/// Настройки фильтра: типы обзоров, периоды-кратности, диапазон дней
/// вокруг найденных дат, галочка срока «Прогноза» и общий выключатель.
class ReviewFilter {
  const ReviewFilter({
    this.enabled = false,
    this.typeUuids = const <String>{},
    this.week = false,
    this.month = false,
    this.year = false,
    this.daysBefore = 0,
    this.daysAfter = 0,
    this.forecast = true,
  });

  /// Фильтр включён: список обзоров строится по этому правилу.
  final bool enabled;

  /// uuid отмеченных типов обзоров строками. Пусто — ни один обзор не
  /// подходит (тип проверяется в репозитории).
  final Set<String> typeUuids;

  /// Искать даты, кратные неделе (тот же день недели от сегодня).
  final bool week;

  /// Искать даты, кратные месяцу (то же число месяца от сегодня).
  final bool month;

  /// Искать даты, кратные году (то же число и месяц от сегодня).
  final bool year;

  /// Сколько дней ДО каждой найденной даты ещё включить в фильтр.
  final int daysBefore;

  /// Сколько дней ПОСЛЕ каждой найденной даты ещё включить в фильтр.
  final int daysAfter;

  /// Учитывать срок выделенного блока «Прогноз» как дополнительную дату
  /// обзора. По умолчанию включено.
  final bool forecast;

  /// Есть ли хоть одно правило по датам. Нет — фильтр только по типам.
  bool get hasPeriodRule => week || month || year;

  ReviewFilter copyWith({
    bool? enabled,
    Set<String>? typeUuids,
    bool? week,
    bool? month,
    bool? year,
    int? daysBefore,
    int? daysAfter,
    bool? forecast,
  }) {
    return ReviewFilter(
      enabled: enabled ?? this.enabled,
      typeUuids: typeUuids ?? this.typeUuids,
      week: week ?? this.week,
      month: month ?? this.month,
      year: year ?? this.year,
      daysBefore: daysBefore ?? this.daysBefore,
      daysAfter: daysAfter ?? this.daysAfter,
      forecast: forecast ?? this.forecast,
    );
  }

  /// Формат строки settings. Типы сортируются: запись не зависит от
  /// порядка, в котором галочки ставили.
  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'types': [...typeUuids]..sort(),
    'week': week,
    'month': month,
    'year': year,
    'daysBefore': daysBefore,
    'daysAfter': daysAfter,
    'forecast': forecast,
  };

  String toJsonString() => jsonEncode(toJson());

  /// Разбор записи. Пропущенное поле — значение по умолчанию, мусор в
  /// отдельном поле не роняет остальные. Отрицательные дни — 0,
  /// больше предела — предел. Галочка «По сроку «Прогноз»» появилась
  /// позже остальных полей: нет её в старой записи — включена.
  factory ReviewFilter.fromJson(Map<String, dynamic> json) {
    final rawTypes = json['types'];
    final types = <String>{};
    if (rawTypes is List) {
      for (final item in rawTypes) {
        if (item is String && item.trim().isNotEmpty) types.add(item);
      }
    }
    return ReviewFilter(
      enabled: _bool(json['enabled']),
      typeUuids: types,
      week: _bool(json['week']),
      month: _bool(json['month']),
      year: _bool(json['year']),
      daysBefore: _clampDays(json['daysBefore']),
      daysAfter: _clampDays(json['daysAfter']),
      forecast: json['forecast'] is bool ? json['forecast'] as bool : true,
    );
  }

  /// Строка settings → настройки. Нет строки / мусор — null: вызывающий
  /// (репозиторий) подставит значение по умолчанию.
  static ReviewFilter? fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return ReviewFilter.fromJson(decoded.cast<String, dynamic>());
    } on FormatException {
      return null;
    }
  }

  static int _clampDays(Object? raw) {
    final n = raw is int ? raw : (raw is num ? raw.toInt() : 0);
    if (n <= 0) return 0;
    return n > reviewFilterMaxDays ? reviewFilterMaxDays : n;
  }

  /// Bool из JSON: не bool (строка, число, null) — false.
  static bool _bool(Object? raw) => raw is bool ? raw : false;
}

/// Подходит ли ДАТА обзора под фильтр. Тип здесь не проверяется — его
/// учитывает выборка репозитория. Выключенный фильтр пропускает любую
/// дату: только по датам фильтр не режет.
bool reviewDateMatchesFilter({
  required DateTime date,
  required DateTime today,
  required ReviewFilter filter,
}) {
  if (!filter.enabled) return true;

  final day = dayOnly(date);
  final baseDay = dayOnly(today);
  final before = _clamp(filter.daysBefore);
  final after = _clamp(filter.daysAfter);

  // Периодов нет — дат-кратностей нет; дата подходит (фильтр по типам).
  if (!filter.hasPeriodRule) return true;

  if (filter.week && _weekMultipleInRange(day, baseDay, before, after)) {
    return true;
  }
  if (filter.month && _monthMultipleInRange(day, baseDay, before, after)) {
    return true;
  }
  if (filter.year && _yearMultipleInRange(day, baseDay, before, after)) {
    return true;
  }
  return false;
}

int _clamp(int days) {
  if (days <= 0) return 0;
  return days > reviewFilterMaxDays ? reviewFilterMaxDays : days;
}

/// Кратность неделям: даты-кратности отстоят от сегодня на 7k дней.
/// Существует ли k с today + 7k − before ≤ date ≤ today + 7k + after.
bool _weekMultipleInRange(
  DateTime date,
  DateTime today,
  int before,
  int after,
) {
  return _stepMultipleInRange(_dayDiff(date, today), 7, before, after);
}

/// Общая проверка для шага: существует ли целое k, при котором
/// −before ≤ diff − step·k ≤ after.
bool _stepMultipleInRange(int diff, int step, int before, int after) {
  final low = _ceilDiv(diff - after, step);
  final high = _floorDiv(diff + before, step);
  return low <= high;
}

/// Кратность месяцу: дата-кратность — то же число месяца, что у сегодня,
/// с переносом на последний день короткого месяца.
bool _monthMultipleInRange(
  DateTime date,
  DateTime today,
  int before,
  int after,
) {
  final maxDays = before > after ? before : after;
  // Любая дата-кратность, чей диапазон накрывает date, отстоит от неё
  // меньше чем maxDays дней. В месяцах это не больше maxDays / 28.
  final span = maxDays ~/ 28 + 2;
  final diffMonths = (date.year - today.year) * 12 + (date.month - today.month);
  for (var n = diffMonths - span; n <= diffMonths + span; n++) {
    if (_withinRange(date, _addMonthsClamped(today, n), before, after)) {
      return true;
    }
  }
  return false;
}

/// Кратность году: дата-кратность — то же число и месяц, что у сегодня,
/// 29 февраля — 28-е в невисокосный год.
bool _yearMultipleInRange(
  DateTime date,
  DateTime today,
  int before,
  int after,
) {
  final maxDays = before > after ? before : after;
  final span = maxDays ~/ 365 + 2;
  final diffYears = date.year - today.year;
  for (var n = diffYears - span; n <= diffYears + span; n++) {
    if (_withinRange(date, _addYearsClamped(today, n), before, after)) {
      return true;
    }
  }
  return false;
}

/// date попадает в [base − before; base + after].
bool _withinRange(DateTime date, DateTime base, int before, int after) {
  final diff = _dayDiff(date, base);
  return diff >= -before && diff <= after;
}

/// Дней от b до a (по календарю, без времени и часовых поясов).
int _dayDiff(DateTime a, DateTime b) {
  final ua = DateTime.utc(a.year, a.month, a.day);
  final ub = DateTime.utc(b.year, b.month, b.day);
  return ua.difference(ub).inDays;
}

/// Сдвиг на months месяцев с сохранением числа (31-е → последний день).
DateTime _addMonthsClamped(DateTime day, int months) {
  final total = day.year * 12 + (day.month - 1) + months;
  final year = _floorDiv(total, 12);
  final month = total - year * 12 + 1;
  final lastDay = _daysInMonth(year, month);
  return DateTime(year, month, day.day > lastDay ? lastDay : day.day);
}

/// Сдвиг на years лет с сохранением числа (29 февраля → 28-е).
DateTime _addYearsClamped(DateTime day, int years) {
  final year = day.year + years;
  final lastDay = _daysInMonth(year, day.month);
  return DateTime(year, day.month, day.day > lastDay ? lastDay : day.day);
}

/// Число дней в месяце (day = 0 следующего месяца = последний день этого).
int _daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// Деление с округлением вниз: у Dart ~/ отбрасывает дробную часть.
int _floorDiv(int a, int b) {
  final q = a ~/ b;
  final r = a % b;
  return (r != 0 && ((r < 0) != (b < 0))) ? q - 1 : q;
}

/// Деление с округлением вверх.
int _ceilDiv(int a, int b) => -_floorDiv(-a, b);
