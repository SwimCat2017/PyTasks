// ─────────────────────────────────────────────────────────────────────────
// habit_target.dart — данные блока «Цель» (числовая привычка): сколько
// сделано и сколько осталось в текущем периоде
//
// Порт TargetCardPresenter из Loop Habit Tracker на рельсы этого
// проекта:
//  - читаются ВЫЧИСЛЕННЫЕ записи (computeHabitEntries,
//    habit_entries.dart) — как habit.computedEntries в Loop; дни
//    новее сегодня не считаются;
//  - периоды КАЛЕНДАРНЫЕ (bucketStartOf, habit_bars.dart: день /
//    неделя с понедельника / месяц / квартал / год) — те же границы,
//    что у «Истории» и «Результата», а не Loop-приближения;
//  - строки — как в Loop: «Сегодня» только при ден ≤ 1, «Неделя» при
//    ден ≤ 7, «Месяц» / «Квартал» / «Год» — всегда;
//  - значение периода — сумма max(0, value) записей (unknown → 0,
//    ÷1000 — в единицы привычки); пропуск (skip) вклада не даёт, но
//    снимает дневную долю с цели периода (max(0, …));
//  - цель периода по знаменателю частоты (как в Loop): ден = 7 →
//    неделя = targetValue, месяц = targetValue × недель в месяце
//    (дней месяца ~/ 7), квартал = × 13, год = × 52; ден = 30 →
//    месяц = targetValue, квартал = × 3, год = × 12; иначе — дневная
//    доля (targetValue / ден) × дней периода (месяц — реальный,
//    квартал — 91 день, год — реальный).
//
// Для булевых привычек блок не показывается: булевой — «Обзор»
// (habit_overview.dart), как overviewCard / targetCard в Loop.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'habit_bars.dart' show HabitBarPeriod, bucketStartOf;
import 'habit_config.dart';
import 'habit_entries.dart';

DateTime _day(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

/// Число дней месяца этой даты.
int _monthLength(DateTime d) => DateTime(d.year, d.month + 1, 0).day;

/// Одна строка блока «Цель»: период, сделано и цель — в единицах
/// привычки (не ×1000).
class HabitTargetRow {
  const HabitTargetRow({
    required this.period,
    required this.value,
    required this.target,
  });

  /// Календарный период строки; подпись («Сегодня» и т.д.) — в UI.
  final HabitBarPeriod period;

  /// Сделано в текущем периоде.
  final double value;

  /// Цель текущего периода за вычетом дневных долей пропущенных
  /// дней; не отрицательная.
  final double target;
}

/// Данные блока «Цель» из истории отметок. [now] — «сегодня» (тесты).
List<HabitTargetRow> habitTargetRows(
  HabitConfig config,
  DateTime createdAt,
  List<HabitMark> marks, {
  DateTime? now,
}) {
  now ??= DateTime.now();
  final DateTime today = _day(now);

  final HabitEntries entries =
      computeHabitEntries(config, createdAt, marks, now: now);

  // Знаменатель частоты с нормализацией как в computeHabitEntries
  // (num = den → 1/1); мусорный den < 1 — как ежедневная.
  int den = config.freqDen;
  if (config.freqNum == den || den < 1) den = 1;

  final double dailyTarget = config.targetValue / den;
  final int daysInMonth = _monthLength(today);
  final int daysInYear = DateTime(today.year + 1, 1, 1)
      .difference(DateTime(today.year, 1, 1))
      .inDays;

  // Показываемые периоды — как в Loop: сегодня только у ежедневной,
  // неделя — у недельной (и ежедневной); месяц/квартал/год — всегда.
  final List<HabitBarPeriod> periods = <HabitBarPeriod>[
    if (den <= 1) HabitBarPeriod.day,
    if (den <= 7) HabitBarPeriod.week,
    HabitBarPeriod.month,
    HabitBarPeriod.quarter,
    HabitBarPeriod.year,
  ];

  // Цель периода ДО вычета пропусков (targetToday/… в Loop).
  double baseTargetOf(HabitBarPeriod p) {
    switch (p) {
      case HabitBarPeriod.day:
        return dailyTarget;
      case HabitBarPeriod.week:
        return den == 7 ? config.targetValue : dailyTarget * 7;
      case HabitBarPeriod.month:
        if (den == 30) return config.targetValue;
        if (den == 7) return config.targetValue * (daysInMonth ~/ 7);
        return dailyTarget * daysInMonth;
      case HabitBarPeriod.quarter:
        if (den == 30) return config.targetValue * 3;
        if (den == 7) return config.targetValue * 13;
        return dailyTarget * 91;
      case HabitBarPeriod.year:
        if (den == 30) return config.targetValue * 12;
        if (den == 7) return config.targetValue * 52;
        return dailyTarget * daysInYear;
    }
  }

  // Суммы и пропуски ТЕКУЩЕГО календарного периода — одним проходом
  // по вычисленным записям (они уже не новее сегодня; фильтр —
  // защита от мусора).
  final Map<HabitBarPeriod, double> sums = <HabitBarPeriod, double>{};
  final Map<HabitBarPeriod, int> skipped = <HabitBarPeriod, int>{};
  for (final HabitEntry e in entries.byDay.values) {
    final DateTime d = _day(e.day);
    if (d.isAfter(today)) continue;
    for (final HabitBarPeriod p in periods) {
      if (bucketStartOf(d, p) != bucketStartOf(today, p)) continue;
      if (e.value == EntryValues.skip) {
        skipped[p] = (skipped[p] ?? 0) + 1;
      } else {
        sums[p] = (sums[p] ?? 0) + math.max(0, e.value) / 1000.0;
      }
    }
  }

  return <HabitTargetRow>[
    for (final HabitBarPeriod p in periods)
      HabitTargetRow(
        period: p,
        value: sums[p] ?? 0,
        target: math.max(
          0.0,
          baseTargetOf(p) - dailyTarget * (skipped[p] ?? 0),
        ),
      ),
  ];
}