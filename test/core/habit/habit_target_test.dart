// habit_target_test.dart — блок «Цель» (числовая): набор строк
// периодов, суммы значений, цели по частоте, вычет пропусков.
//
// Логика — lib/core/habit/habit_target.dart (порт TargetCardPresenter
// из Loop). Записи — computeHabitEntries (habit_entries.dart):
// будущее не вычисляется, периоды календарные (bucketStartOf).

import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/habit/habit_bars.dart' show HabitBarPeriod;
import 'package:py_tasks2/core/habit/habit_config.dart';
import 'package:py_tasks2/core/habit/habit_target.dart';

void main() {
  // Создана в пн 05.01.2026; «сегодня» — чт 08.01 (неделя 05–11.01,
  // январь 2026 — 31 день, год — 365).
  final DateTime created = DateTime(2026, 1, 5);
  final DateTime today = DateTime(2026, 1, 8);

  HabitConfig numeric({int freqDen = 7, double targetValue = 10}) =>
      HabitConfig(
        type: HabitType.numeric,
        freqNum: 1,
        freqDen: freqDen,
        targetValue: targetValue,
        unit: 'км',
      );

  HabitMark mark(DateTime d, int value) => HabitMark(date: d, value: value);

  HabitTargetRow? rowOf(List<HabitTargetRow> rows, HabitBarPeriod p) {
    for (final HabitTargetRow r in rows) {
      if (r.period == p) return r;
    }
    return null;
  }

  test('недельная: строка «Неделя» — цель targetValue, сумма ÷1000', () {
    final HabitConfig c = numeric(freqDen: 7, targetValue: 10);
    final List<HabitMark> marks = <HabitMark>[
      mark(DateTime(2026, 1, 5), 3000),
      mark(DateTime(2026, 1, 6), 2000),
    ];
    final List<HabitTargetRow> rows =
        habitTargetRows(c, created, marks, now: today);
    expect(rows.map((HabitTargetRow r) => r.period).toList(),
        <HabitBarPeriod>[
      HabitBarPeriod.week,
      HabitBarPeriod.month,
      HabitBarPeriod.quarter,
      HabitBarPeriod.year,
    ]);
    final HabitTargetRow w = rowOf(rows, HabitBarPeriod.week)!;
    expect(w.value, 5);
    expect(w.target, 10);
    // Месяц: ×(31 ~/ 7) = 4; квартал: × 13; год: × 52.
    expect(rowOf(rows, HabitBarPeriod.month)!.value, 5);
    expect(rowOf(rows, HabitBarPeriod.month)!.target, 40);
    expect(rowOf(rows, HabitBarPeriod.quarter)!.target, 130);
    expect(rowOf(rows, HabitBarPeriod.year)!.target, 520);
  });

  test('пропуск: вклада не даёт, но снимает дневную долю с цели', () {
    final HabitConfig c = numeric(freqDen: 7, targetValue: 10);
    final List<HabitMark> marks = <HabitMark>[
      mark(DateTime(2026, 1, 5), 3000),
      mark(DateTime(2026, 1, 6), 2000),
      mark(DateTime(2026, 1, 7), 1), // пропуск
    ];
    final List<HabitTargetRow> rows =
        habitTargetRows(c, created, marks, now: today);
    final HabitTargetRow w = rowOf(rows, HabitBarPeriod.week)!;
    expect(w.value, 5); // пропуск вклада не даёт
    expect(w.target, closeTo(10 - 10 / 7, 1e-9));
    expect(rowOf(rows, HabitBarPeriod.month)!.target,
        closeTo(40 - 10 / 7, 1e-9));
  });

  test('ежедневная: есть «Сегодня», цели — дневная доля × дней', () {
    final HabitConfig c = numeric(freqDen: 1, targetValue: 2);
    final List<HabitMark> marks = <HabitMark>[
      mark(DateTime(2026, 1, 7), 500),
      mark(DateTime(2026, 1, 8), 1500),
    ];
    final List<HabitTargetRow> rows =
        habitTargetRows(c, created, marks, now: today);
    expect(rows.map((HabitTargetRow r) => r.period).toList(),
        <HabitBarPeriod>[
      HabitBarPeriod.day,
      HabitBarPeriod.week,
      HabitBarPeriod.month,
      HabitBarPeriod.quarter,
      HabitBarPeriod.year,
    ]);
    final HabitTargetRow day = rowOf(rows, HabitBarPeriod.day)!;
    expect(day.value, 1.5); // только сегодняшняя отметка
    expect(day.target, 2);
    final HabitTargetRow week = rowOf(rows, HabitBarPeriod.week)!;
    expect(week.value, 2); // вчерашняя + сегодняшняя
    expect(week.target, 14);
    expect(rowOf(rows, HabitBarPeriod.month)!.target, 62);
    expect(rowOf(rows, HabitBarPeriod.quarter)!.target, 182);
    expect(rowOf(rows, HabitBarPeriod.year)!.target, 730);
  });

  test('месячная: «Недели» нет, месяц = targetValue', () {
    final HabitConfig c = numeric(freqDen: 30, targetValue: 100);
    final List<HabitMark> marks = <HabitMark>[
      mark(DateTime(2026, 1, 5), 3000),
      mark(DateTime(2026, 1, 6), 2000),
    ];
    final List<HabitTargetRow> rows =
        habitTargetRows(c, created, marks, now: today);
    expect(rows.map((HabitTargetRow r) => r.period).toList(),
        <HabitBarPeriod>[
      HabitBarPeriod.month,
      HabitBarPeriod.quarter,
      HabitBarPeriod.year,
    ]);
    expect(rowOf(rows, HabitBarPeriod.month)!.value, 5);
    expect(rowOf(rows, HabitBarPeriod.month)!.target, 100);
    expect(rowOf(rows, HabitBarPeriod.quarter)!.target, 300);
    expect(rowOf(rows, HabitBarPeriod.year)!.target, 1200);
  });

  test('без отметок: значения 0, цели полные', () {
    final HabitConfig c = numeric(freqDen: 1, targetValue: 2);
    final List<HabitTargetRow> rows =
        habitTargetRows(c, created, const <HabitMark>[], now: today);
    expect(rows, hasLength(5));
    for (final HabitTargetRow r in rows) {
      expect(r.value, 0);
    }
    expect(rowOf(rows, HabitBarPeriod.day)!.target, 2);
    expect(rowOf(rows, HabitBarPeriod.year)!.target, 730);
  });

  test('будущая отметка не считается', () {
    final HabitConfig c = numeric(freqDen: 7, targetValue: 10);
    final List<HabitMark> marks = <HabitMark>[
      mark(DateTime(2026, 1, 5), 3000),
      mark(DateTime(2026, 1, 6), 2000),
      mark(DateTime(2026, 1, 9), 5000), // завтра — мимо
    ];
    final List<HabitTargetRow> rows =
        habitTargetRows(c, created, marks, now: today);
    expect(rowOf(rows, HabitBarPeriod.week)!.value, 5);
  });

  test('цель 0: цели 0, значение считается', () {
    final HabitConfig c = numeric(freqDen: 1, targetValue: 0);
    final List<HabitMark> marks = <HabitMark>[mark(DateTime(2026, 1, 8), 2000)];
    final List<HabitTargetRow> rows =
        habitTargetRows(c, created, marks, now: today);
    expect(rowOf(rows, HabitBarPeriod.day)!.value, 2);
    expect(rowOf(rows, HabitBarPeriod.day)!.target, 0);
  });
}