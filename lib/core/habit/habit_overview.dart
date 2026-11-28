// ─────────────────────────────────────────────────────────────────────────
// habit_overview.dart — данные блока «Обзор» (булева привычка): сила
// сегодня, изменение за месяц и за год, всего «да»
//
// Порт OverviewCardPresenter из Loop Habit Tracker на рельсы этого
// проекта:
//  - сила сегодня — по-дневная серия силы (dailyStrength,
//    habit_score.dart), последний день ряда; дня в ряду нет (раньше
//    якоря min(создание, ранняя отметка)) — 0, как ScoreList.get в
//    Loop (нет записи — Score(date, 0));
//  - «месяц» / «год» — разность силы сегодня и силы 30 / 365
//    календарных дней назад (как в Loop); может быть отрицательной —
//    знак покажет UI;
//  - «всего» — число ХРАНИМЫХ «да» (value = 2) по всей истории
//    отметок, как originalEntries + YES_MANUAL в Loop: вычисленные
//    YES_AUTO не считаются.
//
// Для числовых привычек блок не показывается: в редакторе числовой
// привычке показывается «Цель» (habit_target.dart), булевой — «Обзор»
// — как overviewCard / targetCard в ShowHabitView Loop.
// ─────────────────────────────────────────────────────────────────────────

import 'habit_config.dart';
import 'habit_score.dart';

DateTime _day(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

/// Дата + k дней арифметикой конструктора — нормализует переполнение
/// месяца/года и не зависит от перевода часов.
DateTime _plusDays(DateTime d, int k) => DateTime(d.year, d.month, d.day + k);

/// Данные блока «Обзор»: доли 0..1, диффы могут быть отрицательными.
class HabitOverview {
  const HabitOverview({
    required this.scoreToday,
    required this.scoreMonthDiff,
    required this.scoreYearDiff,
    required this.totalCount,
  });

  /// Сила привычки сегодня, 0..1 (кольцо и большая цифра).
  final double scoreToday;

  /// Изменение за месяц: сегодня − 30 дней назад; может быть < 0.
  final double scoreMonthDiff;

  /// Изменение за год: сегодня − 365 дней назад; может быть < 0.
  final double scoreYearDiff;

  /// Всего «да» за всю историю отметок (ручные, не YES_AUTO).
  final int totalCount;
}

/// Данные «Обзора» из истории отметок. [now] — «сегодня» (для тестов).
HabitOverview habitOverview(
  HabitConfig c,
  DateTime createdAt,
  List<HabitMark> marks, {
  DateTime? now,
}) {
  now ??= DateTime.now();
  final DateTime today = _day(now);

  // По-дневная серия силы; дня нет в ряду (раньше якоря) — 0.
  final Map<DateTime, double> byDay = <DateTime, double>{
    for (final ({DateTime day, double score}) e
        in dailyStrength(c, createdAt, marks, now: now))
      e.day: e.score,
  };
  double scoreAt(DateTime d) => byDay[_day(d)] ?? 0;

  final double scoreToday = scoreAt(today);

  return HabitOverview(
    scoreToday: scoreToday,
    scoreMonthDiff: scoreToday - scoreAt(_plusDays(today, -30)),
    scoreYearDiff: scoreToday - scoreAt(_plusDays(today, -365)),
    // Только ручные «да»; пропуск (1) и пустота не считаются.
    totalCount: marks.where((HabitMark mk) => mk.value == 2).length,
  );
}