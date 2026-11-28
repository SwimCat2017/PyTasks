// ─────────────────────────────────────────────────────────────────────────
// habit_bars.dart — данные столбчатой диаграммы прогресса «История»
//
// Бакет — КАЛЕНДАРНЫЙ период: день / неделя (с понедельника,
// UI_RULES §2) / месяц (календарный — НЕ «30 дней») / квартал / год.
// Не путать с интервалами привычки (freqDen дней от даты создания —
// они кормят силу, серии и заливку ленты): бакеты — только агрегация
// для диаграммы, как BarCard в Loop Habit Tracker.
//
// Сумма бакета — как intervalSums: boolean — число «да» (каждое
// value=2 — единица); numeric — сумма значений (×1000, при показе
// ÷1000). Пропуски (1) и пустые дни вклада не дают.
//
// Ряд бакетов сплошной — от min(дата создания, самая ранняя отметка)
// до сегодня: пустые бакеты остаются в ряду (нулевой столбик, подпись
// оси на месте), последний — текущий, неполный. Отметки раньше
// создания считаются — якорь общий с сеткой ленты (согласовано).
// ─────────────────────────────────────────────────────────────────────────

import 'habit_config.dart';

/// Период агрегации столбиков диаграммы «История».
enum HabitBarPeriod { day, week, month, quarter, year }

/// Дата без времени (сравниваем только нормализованные — UI_RULES §2).
DateTime _day(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

/// Начало календарного бакета, в который попадает [day].
DateTime bucketStartOf(DateTime day, HabitBarPeriod period) {
  switch (period) {
    case HabitBarPeriod.day:
      return DateTime(day.year, day.month, day.day);
    case HabitBarPeriod.week:
      // Неделя с понедельника (UI_RULES §2); конструктор сам
      // нормализует отрицательный день (1 июля → 29 июня и т.п.).
      return DateTime(day.year, day.month, day.day - (day.weekday - 1));
    case HabitBarPeriod.month:
      return DateTime(day.year, day.month, 1);
    case HabitBarPeriod.quarter:
      // Кварталы: янв–мар, апр–июн, июл–сен, окт–дек.
      return DateTime(day.year, 1 + 3 * ((day.month - 1) ~/ 3), 1);
    case HabitBarPeriod.year:
      return DateTime(day.year, 1, 1);
  }
}

/// Начало СЛЕДУЮЩЕГО бакета (бакеты идут подряд, без дыр).
DateTime nextBucketStart(DateTime bucketStart, HabitBarPeriod period) {
  switch (period) {
    case HabitBarPeriod.day:
      return DateTime(bucketStart.year, bucketStart.month, bucketStart.day + 1);
    case HabitBarPeriod.week:
      return DateTime(bucketStart.year, bucketStart.month, bucketStart.day + 7);
    case HabitBarPeriod.month:
      return DateTime(bucketStart.year, bucketStart.month + 1, 1);
    case HabitBarPeriod.quarter:
      return DateTime(bucketStart.year, bucketStart.month + 3, 1);
    case HabitBarPeriod.year:
      return DateTime(bucketStart.year + 1, 1, 1);
  }
}

/// Бакеты диаграммы «История»: сплошной ряд от первого до сегодня.
///
/// Каждый элемент: start — календарное начало бакета; sum — выполненный
/// объём в «единицах цели»: boolean — число «да», numeric — сумма
/// значений ×1000 (при показе ÷1000). Пустые бакеты — sum 0 (столбик
/// нулевой высоты, подпись оси остаётся). Последний бакет — текущий,
/// неполный.
///
/// Диапазон — от min(дата создания, самая ранняя отметка) до [now]
/// (по умолчанию сегодня): отметка задним числом раньше создания
/// расширяет диапазон назад и считается — якорь общий с сеткой ленты
/// истории. Конфиг нужен только для вида суммы (boolean/numeric).
List<({DateTime start, int sum})> habitBars(
  HabitConfig config,
  DateTime createdAt,
  List<HabitMark> marks, {
  required HabitBarPeriod period,
  DateTime? now,
}) {
  final DateTime today = _day(now ?? DateTime.now());

  // Якорь: min(создание, самая ранняя отметка).
  DateTime anchor = _day(createdAt);
  for (final HabitMark m in marks) {
    final DateTime d = _day(m.date);
    if (d.isBefore(anchor)) anchor = d;
  }

  final DateTime first = bucketStartOf(anchor, period);
  final DateTime last = bucketStartOf(today, period);
  // Создание «в будущем» (перевёрнутые часы) — данных нет.
  if (last.isBefore(first)) return const <({DateTime start, int sum})>[];

  // Суммы одним проходом: отметка попадает в свой бакет. Отметка не
  // бывает левее anchor — её бакет не раньше first.
  final Map<DateTime, int> sums = <DateTime, int>{};
  for (final HabitMark m in marks) {
    if (m.value < 2) continue; // пропуск и пустота — вклад 0
    final DateTime b = bucketStartOf(_day(m.date), period);
    final int unit = config.type == HabitType.boolean ? 1 : m.value;
    sums[b] = (sums[b] ?? 0) + unit;
  }

  // Сплошной ряд: включая пустые бакеты (для оси диаграммы).
  final List<({DateTime start, int sum})> result =
      <({DateTime start, int sum})>[];
  for (DateTime b = first; !b.isAfter(last);
      b = nextBucketStart(b, period)) {
    result.add((start: b, sum: sums[b] ?? 0));
  }
  return result;
}