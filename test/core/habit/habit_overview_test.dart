// habit_overview_test.dart — блок «Обзор» (булева): сила сегодня,
// диффы за месяц/год, всего «да».
//
// Логика — lib/core/habit/habit_overview.dart (порт
// OverviewCardPresenter из Loop). Сила — dailyStrength
// (habit_score.dart): m = 0.5^(1/13); при ежедневных «да» подряд
// s_n = 1 − m^n, при пустых интервалах — затухание умножением на m.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/habit/habit_config.dart';
import 'package:py_tasks2/core/habit/habit_overview.dart';

void main() {
  HabitConfig boolHabit() => HabitConfig(
        type: HabitType.boolean,
        freqNum: 1,
        freqDen: 1,
        targetValue: 0,
        unit: '',
      );

  HabitMark mark(DateTime d, int value) => HabitMark(date: d, value: value);

  final double m = math.pow(0.5, 1 / 13).toDouble();

  test('молодая привычка: 30/365 дней назад — раньше якоря, там 0', () {
    final DateTime created = DateTime(2026, 1, 5);
    final DateTime today = DateTime(2026, 1, 8);
    final List<HabitMark> marks = <HabitMark>[
      mark(DateTime(2026, 1, 5), 2),
      mark(DateTime(2026, 1, 6), 2),
      mark(DateTime(2026, 1, 7), 2),
      mark(DateTime(2026, 1, 8), 2),
    ];
    final HabitOverview o =
        habitOverview(boolHabit(), created, marks, now: today);
    final double s4 = 1 - math.pow(m, 4).toDouble();
    expect(o.scoreToday, closeTo(s4, 1e-9));
    expect(o.scoreMonthDiff, closeTo(s4, 1e-9));
    expect(o.scoreYearDiff, closeTo(s4, 1e-9));
    expect(o.totalCount, 4);
  });

  test('месячный дифф: 30 дней назад — первый день ряда', () {
    // Создана 01.12.2025, «да» каждый день 01–31.12, сегодня 31.12.
    final DateTime created = DateTime(2025, 12, 1);
    final DateTime today = DateTime(2025, 12, 31);
    final List<HabitMark> marks = <HabitMark>[
      for (int i = 1; i <= 31; i++) mark(DateTime(2025, 12, i), 2),
    ];
    final HabitOverview o =
        habitOverview(boolHabit(), created, marks, now: today);
    final double s31 = 1 - math.pow(m, 31).toDouble();
    expect(o.scoreToday, closeTo(s31, 1e-9));
    // 30 дней назад = 01.12 — сила первого дня: s_1 = 1 − m.
    expect(o.scoreMonthDiff, closeTo(s31 - (1 - m), 1e-9));
    // 365 дней назад — раньше якоря: 0.
    expect(o.scoreYearDiff, closeTo(s31, 1e-9));
    expect(o.totalCount, 31);
  });

  test('отрицательный дифф: одно «да» в начале, дальше пусто', () {
    final DateTime created = DateTime(2025, 12, 1);
    final DateTime today = DateTime(2025, 12, 31);
    final List<HabitMark> marks = <HabitMark>[mark(DateTime(2025, 12, 1), 2)];
    final HabitOverview o =
        habitOverview(boolHabit(), created, marks, now: today);
    // s_1 = 1 − m, затем 30 пустых интервалов: s_31 = s_1 · m^30.
    final double s31 = (1 - m) * math.pow(m, 30).toDouble();
    expect(o.scoreToday, closeTo(s31, 1e-9));
    expect(o.scoreMonthDiff, closeTo(s31 - (1 - m), 1e-9));
    expect(o.scoreMonthDiff, lessThan(0));
    expect(o.totalCount, 1);
  });

  test('totalCount: пропуск не считается', () {
    final DateTime created = DateTime(2026, 1, 5);
    final DateTime today = DateTime(2026, 1, 8);
    final List<HabitMark> marks = <HabitMark>[
      mark(DateTime(2026, 1, 5), 2),
      mark(DateTime(2026, 1, 6), 1), // пропуск — не «да»
      mark(DateTime(2026, 1, 7), 2),
    ];
    final HabitOverview o =
        habitOverview(boolHabit(), created, marks, now: today);
    expect(o.totalCount, 2);
  });
}