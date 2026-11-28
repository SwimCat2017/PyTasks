// habit_score_test.dart — график «Результат»: по-дневная сила —
// СКОЛЬЗЯЩЕЕ ОКНО по вычисленным записям (порт ScoreList из Loop):
// сглаживание ×2 для не-ежедневных булевых (одно «да» из 1/7 — полцели),
// SKIP переносит силу без шага и не занимает слот окна, UNKNOWN и
// YES_AUTO — слот с нулевым вкладом, вытеснение старых значений из
// окна, числовые — сумма окна против цели, якорь, время. Бакеты —
// календарные границы (неделя с понедельника, месяц, квартал, год),
// среднее по дням бакета, диапазон 0..1.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/habit/habit_bars.dart' show HabitBarPeriod;
import 'package:py_tasks2/core/habit/habit_config.dart';
import 'package:py_tasks2/core/habit/habit_score.dart';

HabitMark mark(int y, int m, int d, int v) =>
    HabitMark(date: DateTime(y, m, d), value: v);

DateTime day(int y, int m, int d) => DateTime(y, m, d);

HabitConfig dailyBool() => const HabitConfig(
      type: HabitType.boolean,
      freqNum: 1,
      freqDen: 1,
    );

HabitConfig weekBool() => const HabitConfig(
      type: HabitType.boolean,
      freqNum: 1,
      freqDen: 7,
    );

HabitConfig dailyNum() => const HabitConfig(
      type: HabitType.numeric,
      freqNum: 1,
      freqDen: 1,
      targetValue: 2,
      unit: 'л',
    );

HabitConfig weeklyNum() => const HabitConfig(
      type: HabitType.numeric,
      freqNum: 1,
      freqDen: 7,
      targetValue: 8,
      unit: 'л',
    );

/// Ожидаемая по-дневная серия из pct по дням: null — «пропуск» (сила
/// переносится без шага формулы), иначе шаг computeScore(prev, freq,
/// pct). pct-ы выводятся руками из семантики окна — тест фиксирует
/// именно её, а не пересказывает реализацию.
List<double> chainScores(double freq, List<double?> pcts) {
  var s = 0.0;
  final out = <double>[];
  for (final double? p in pcts) {
    if (p != null) s = HabitConfig.computeScore(s, freq, p);
    out.add(s);
  }
  return out;
}

void expectScores(
  List<({DateTime day, double score})> days,
  List<double> expected,
) {
  expect(days.length, expected.length);
  for (var i = 0; i < expected.length; i++) {
    expect(days[i].score, closeTo(expected[i], 1e-9), reason: 'день $i');
  }
}

/// Средняя сила отрезка.
double avg(Iterable<double> xs) =>
    xs.fold<double>(0, (a, x) => a + x) / xs.length;

void main() {
  group('dailyStrength — скользящее окно (порт ScoreList)', () {
    test('ежедневная булева: «да» поднимает, пустой день затухает; время отбрасывается', () {
      final days = dailyStrength(
        dailyBool(),
        day(2026, 10, 26),
        [
          HabitMark(date: DateTime(2026, 10, 26, 23, 59), value: 2),
          mark(2026, 10, 28, 2),
        ],
        now: DateTime(2026, 10, 28, 15, 30),
      );
      expect(days.length, 3);
      expect(days[0].day, day(2026, 10, 26));
      expect(days[2].day, day(2026, 10, 28));
      expectScores(days, chainScores(1, [1.0, 0.0, 1.0]));
    });

    test('пропуск: сила переносится без шага, слот в окне не занимает', () {
      final days = dailyStrength(
        dailyBool(),
        day(2026, 10, 26),
        [mark(2026, 10, 26, 2), mark(2026, 10, 27, 1)],
        now: day(2026, 10, 28),
      );
      // 26-е — «да»; 27-е — пропуск, сила та же; 28-е — окно уже без
      // «да» 26-го (пропуск слота не занял) — затухание.
      expectScores(days, chainScores(1, [1.0, null, 0.0]));
      expect(days[1].score, days[0].score);
    });

    test('недельная (1/7): окно 2 из 14 — одно «да» это полцели', () {
      final f = 1 / 7;
      final days = dailyStrength(
        weekBool(),
        day(2026, 10, 5), // понедельник
        [mark(2026, 10, 6, 2)],
        now: day(2026, 10, 28),
      );
      expect(days.length, 24);
      // 5-е пусто; 6–19-е «да» в окне (pct 0,5); с 20-го вытеснено.
      expectScores(
        days,
        chainScores(f, [
          0.0,
          ...List<double?>.filled(14, 0.5),
          ...List<double?>.filled(9, 0.0),
        ]),
      );
      expect(days[1].score,
          closeTo(HabitConfig.computeScore(0, f, 0.5), 1e-9));
      // 20-е — первый день без «да» в окне.
      expect(days[15].score,
          closeTo(HabitConfig.computeScore(days[14].score, f, 0), 1e-9));
      expect(days[15].score, lessThan(days[14].score));
    });

    test('недельная: два «да» в окне 14 дней закрывают цель', () {
      final f = 1 / 7;
      final days = dailyStrength(
        weekBool(),
        day(2026, 10, 5),
        [mark(2026, 10, 6, 2), mark(2026, 10, 13, 2)],
        now: day(2026, 10, 28),
      );
      // 6–12-е: одно «да» (0,5); 13–19-е: два (1); 20–26-е: второе ещё
      // в окне (0,5); 27–28-е: ноль.
      expectScores(
        days,
        chainScores(f, [
          0.0,
          ...List<double?>.filled(7, 0.5),
          ...List<double?>.filled(7, 1.0),
          ...List<double?>.filled(7, 0.5),
          0.0,
          0.0,
        ]),
      );
    });

    test('пропуск между «да»: окно держит оба «да»', () {
      final f = 1 / 7;
      final days = dailyStrength(
        weekBool(),
        day(2026, 10, 5),
        [mark(2026, 10, 6, 2), mark(2026, 10, 10, 1), mark(2026, 10, 13, 2)],
        now: day(2026, 10, 14),
      );
      expect(days.length, 10);
      expectScores(
        days,
        chainScores(f, [
          0.0, // 5-е
          0.5, 0.5, 0.5, 0.5, // 6–9
          null, // 10-е: пропуск — перенос
          0.5, 0.5, // 11–12
          1.0, 1.0, // 13–14: два «да» в окне
        ]),
      );
    });

    test('3/7: окно 6 из 14 — два «да» это треть цели', () {
      final f = 3 / 7;
      final days = dailyStrength(
        const HabitConfig(type: HabitType.boolean, freqNum: 3, freqDen: 7),
        day(2026, 10, 5),
        [mark(2026, 10, 6, 2), mark(2026, 10, 7, 2)],
        now: day(2026, 10, 8),
      );
      // Интервала нет (да меньше тройки), но окно уже удвоено: 6/14.
      expectScores(days, chainScores(f, [0.0, 1 / 6, 2 / 6, 2 / 6]));
    });

    test('numeric недельная: сумма окна против цели', () {
      final f = 1 / 7;
      final days = dailyStrength(
        weeklyNum(),
        day(2026, 10, 5),
        [mark(2026, 10, 5, 3000), mark(2026, 10, 7, 5000)],
        now: day(2026, 10, 11),
      );
      expect(days.length, 7);
      // 3 из 8 → 0,375; с 7-го 8 из 8 → 1 (окно у числовых НЕ удвоено).
      expectScores(
          days, chainScores(f, [0.375, 0.375, 1.0, 1.0, 1.0, 1.0, 1.0]));
    });

    test('numeric: окно 7 дней — отметка вытесняется, сумма обнуляется', () {
      final f = 1 / 7;
      final days = dailyStrength(
        weeklyNum(),
        day(2026, 10, 5),
        [mark(2026, 10, 5, 8000)],
        now: day(2026, 10, 20),
      );
      expect(days.length, 16);
      // 5–11-е: 8 из 8 в окне; с 12-го отметки в окне нет.
      expectScores(
        days,
        chainScores(f, [
          ...List<double?>.filled(7, 1.0),
          ...List<double?>.filled(9, 0.0),
        ]),
      );
      expect(days[7].score, lessThan(days[6].score));
    });

    test('numeric дневная: дробь и кап', () {
      final days = dailyStrength(
        dailyNum(),
        day(2026, 10, 26),
        [mark(2026, 10, 26, 1500)],
        now: day(2026, 10, 28),
      );
      expectScores(days, chainScores(1, [0.75, 0.0, 0.0]));
    });

    test('пустая история — ряд от якоря до сегодня, все нули', () {
      final days = dailyStrength(dailyBool(), day(2026, 10, 5), const [],
          now: day(2026, 10, 28));
      expect(days.length, 24);
      for (final d in days) {
        expect(d.score, 0);
      }
    });

    test('создана сегодня — одна точка 0', () {
      final days = dailyStrength(dailyBool(), day(2026, 10, 28), const [],
          now: day(2026, 10, 28));
      expect(days.length, 1);
      expect(days[0].day, day(2026, 10, 28));
      expect(days[0].score, 0);
    });

    test('отметка раньше создания расширяет ряд назад (якорь)', () {
      final days = dailyStrength(
        dailyBool(),
        day(2026, 10, 10),
        [mark(2026, 10, 1, 2)],
        now: day(2026, 10, 28),
      );
      expect(days.length, 28);
      expect(days.first.day, day(2026, 10, 1));
      expectScores(
          days, chainScores(1, [1.0, ...List<double?>.filled(27, 0.0)]));
    });

    test('создание в будущем — пустой ряд', () {
      expect(
        dailyStrength(dailyBool(), day(2026, 11, 5), const [],
            now: day(2026, 10, 28)),
        isEmpty,
      );
    });
  });

  group('habitScoreBuckets — бакеты', () {
    test('период «день» — бакеты = дни', () {
      final c = dailyBool();
      final created = day(2026, 10, 26);
      final marks = <HabitMark>[
        HabitMark(date: DateTime(2026, 10, 26, 23, 59), value: 2),
        mark(2026, 10, 28, 2),
      ];
      final now = day(2026, 10, 28);
      final expected = chainScores(1, [1.0, 0.0, 1.0]);
      final buckets = habitScoreBuckets(c, created, marks,
          period: HabitBarPeriod.day, now: now);
      expect(buckets.length, 3);
      expect(buckets[0].start, day(2026, 10, 26));
      expect(buckets[0].score, closeTo(expected[0], 1e-9));
      expect(buckets[1].start, day(2026, 10, 27));
      expect(buckets[1].score, closeTo(expected[1], 1e-9));
      expect(buckets[2].start, day(2026, 10, 28));
      expect(buckets[2].score, closeTo(expected[2], 1e-9));
    });

    test('неделя — среднее трёх дней', () {
      final c = dailyBool();
      final created = day(2026, 10, 26);
      final marks = <HabitMark>[
        HabitMark(date: DateTime(2026, 10, 26, 23, 59), value: 2),
        mark(2026, 10, 28, 2),
      ];
      final now = day(2026, 10, 28);
      final buckets = habitScoreBuckets(c, created, marks,
          period: HabitBarPeriod.week, now: now);
      expect(buckets.length, 1);
      expect(buckets[0].start, day(2026, 10, 26)); // понедельник
      expect(buckets[0].score,
          closeTo(avg(chainScores(1, [1.0, 0.0, 1.0])), 1e-9));
    });

    test('месяц, квартал, год — один бакет с тем же средним', () {
      final c = dailyBool();
      final created = day(2026, 10, 26);
      final marks = <HabitMark>[
        HabitMark(date: DateTime(2026, 10, 26, 23, 59), value: 2),
        mark(2026, 10, 28, 2),
      ];
      final now = day(2026, 10, 28);
      final mean = avg(chainScores(1, [1.0, 0.0, 1.0]));
      final month = habitScoreBuckets(c, created, marks,
          period: HabitBarPeriod.month, now: now);
      expect(month.single.start, day(2026, 10, 1));
      expect(month.single.score, closeTo(mean, 1e-9));
      final quarter = habitScoreBuckets(c, created, marks,
          period: HabitBarPeriod.quarter, now: now);
      expect(quarter.single.start, day(2026, 10, 1));
      expect(quarter.single.score, closeTo(mean, 1e-9));
      final year = habitScoreBuckets(c, created, marks,
          period: HabitBarPeriod.year, now: now);
      expect(year.single.start, day(2026, 1, 1));
      expect(year.single.score, closeTo(mean, 1e-9));
    });

    test('недели, выровненные по созданию в пн: среднее оконных дней', () {
      final f = 1 / 7;
      final expectedDays = chainScores(f, [
        0.0,
        ...List<double?>.filled(14, 0.5),
        ...List<double?>.filled(9, 0.0),
      ]);
      final buckets = habitScoreBuckets(
        weekBool(),
        day(2026, 10, 5),
        [mark(2026, 10, 6, 2)],
        period: HabitBarPeriod.week,
        now: day(2026, 10, 28),
      );
      expect(buckets.length, 4);
      expect(buckets[0].start, day(2026, 10, 5));
      expect(buckets[0].score, closeTo(avg(expectedDays.sublist(0, 7)), 1e-9));
      expect(buckets[1].start, day(2026, 10, 12));
      expect(buckets[1].score, closeTo(avg(expectedDays.sublist(7, 14)), 1e-9));
      expect(buckets[2].start, day(2026, 10, 19));
      expect(buckets[2].score, closeTo(avg(expectedDays.sublist(14, 21)), 1e-9));
      expect(buckets[3].start, day(2026, 10, 26));
      expect(buckets[3].score, closeTo(avg(expectedDays.sublist(21, 24)), 1e-9));
    });

    test('недели, смещённые от создания (среда): смешанные средние', () {
      final f = 1 / 7;
      final expectedDays = chainScores(f, [
        ...List<double?>.filled(14, 0.5), // 7–20 октября
        ...List<double?>.filled(8, 0.0), // 21–28
      ]);
      final buckets = habitScoreBuckets(
        weekBool(),
        day(2026, 10, 7), // среда
        [mark(2026, 10, 7, 2)],
        period: HabitBarPeriod.week,
        now: day(2026, 10, 28),
      );
      expect(buckets.length, 4);
      expect(buckets[0].start, day(2026, 10, 5)); // пн недели создания
      expect(buckets[0].score,
          closeTo(avg(expectedDays.sublist(0, 5)), 1e-9)); // 7–11
      expect(buckets[1].start, day(2026, 10, 12));
      expect(buckets[1].score, closeTo(avg(expectedDays.sublist(5, 12)), 1e-9));
      expect(buckets[2].start, day(2026, 10, 19));
      expect(buckets[2].score, closeTo(avg(expectedDays.sublist(12, 19)), 1e-9));
      expect(buckets[3].start, day(2026, 10, 26));
      expect(buckets[3].score,
          closeTo(avg(expectedDays.sublist(19, 22)), 1e-9)); // 26–28
    });

    test('граница недели: воскресенье и понедельник — разные бакеты', () {
      final c = dailyBool();
      final created = day(2026, 10, 19); // понедельник
      final marks = <HabitMark>[mark(2026, 10, 20, 2), mark(2026, 10, 27, 2)];
      final now = day(2026, 10, 28);
      final days = dailyStrength(c, created, marks, now: now);
      final buckets = habitScoreBuckets(c, created, marks,
          period: HabitBarPeriod.week, now: now);
      expect(buckets.length, 2);
      expect(buckets[0].start, day(2026, 10, 19));
      expect(buckets[0].score,
          closeTo(avg(days.sublist(0, 7).map((e) => e.score)), 1e-9));
      expect(buckets[1].start, day(2026, 10, 26));
      expect(buckets[1].score,
          closeTo(avg(days.sublist(7).map((e) => e.score)), 1e-9));
    });

    test('граница месяца: сентябрь и октябрь — разные бакеты', () {
      final c = dailyBool();
      final created = day(2026, 9, 20);
      final marks = <HabitMark>[mark(2026, 9, 20, 2), mark(2026, 10, 28, 2)];
      final now = day(2026, 10, 28);
      final days = dailyStrength(c, created, marks, now: now);
      expect(days.length, 39);
      final buckets = habitScoreBuckets(c, created, marks,
          period: HabitBarPeriod.month, now: now);
      expect(buckets.length, 2);
      expect(buckets[0].start, day(2026, 9, 1));
      expect(buckets[0].score,
          closeTo(avg(days.sublist(0, 11).map((e) => e.score)), 1e-9)); // 20–30.09
      expect(buckets[1].start, day(2026, 10, 1));
      expect(buckets[1].score,
          closeTo(avg(days.sublist(11).map((e) => e.score)), 1e-9));
    });

    test('кварталы: сплошной ряд через год', () {
      final c = dailyBool();
      final created = day(2025, 11, 15);
      final marks = <HabitMark>[
        mark(2025, 11, 15, 2),
        mark(2026, 5, 20, 2),
        mark(2026, 10, 27, 2),
        mark(2026, 10, 28, 2),
      ];
      final now = day(2026, 10, 28);
      final days = dailyStrength(c, created, marks, now: now);
      expect(days.length, 348); // 15.11.2025 … 28.10.2026
      final buckets = habitScoreBuckets(c, created, marks,
          period: HabitBarPeriod.quarter, now: now);
      expect(buckets.length, 5);
      expect(buckets[0].start, day(2025, 10, 1));
      expect(buckets[0].score,
          closeTo(avg(days.sublist(0, 47).map((e) => e.score)), 1e-9));
      expect(buckets[1].start, day(2026, 1, 1));
      expect(buckets[1].score,
          closeTo(avg(days.sublist(47, 137).map((e) => e.score)), 1e-9));
      expect(buckets[2].start, day(2026, 4, 1));
      expect(buckets[2].score,
          closeTo(avg(days.sublist(137, 228).map((e) => e.score)), 1e-9));
      expect(buckets[3].start, day(2026, 7, 1));
      expect(buckets[3].score,
          closeTo(avg(days.sublist(228, 320).map((e) => e.score)), 1e-9));
      expect(buckets[4].start, day(2026, 10, 1));
      expect(buckets[4].score,
          closeTo(avg(days.sublist(320).map((e) => e.score)), 1e-9));
    });

    test('годы: два бакета', () {
      final c = dailyBool();
      final created = day(2025, 11, 15);
      final marks = <HabitMark>[
        mark(2025, 11, 15, 2),
        mark(2026, 5, 20, 2),
        mark(2026, 10, 27, 2),
        mark(2026, 10, 28, 2),
      ];
      final now = day(2026, 10, 28);
      final days = dailyStrength(c, created, marks, now: now);
      final buckets = habitScoreBuckets(c, created, marks,
          period: HabitBarPeriod.year, now: now);
      expect(buckets.length, 2);
      expect(buckets[0].start, day(2025, 1, 1));
      expect(buckets[0].score,
          closeTo(avg(days.sublist(0, 47).map((e) => e.score)), 1e-9));
      expect(buckets[1].start, day(2026, 1, 1));
      expect(buckets[1].score,
          closeTo(avg(days.sublist(47).map((e) => e.score)), 1e-9));
    });

    test('отметка раньше создания — первый бакет расширен назад', () {
      final buckets = habitScoreBuckets(
        dailyBool(),
        day(2026, 10, 10),
        [mark(2026, 10, 1, 2)],
        period: HabitBarPeriod.week,
        now: day(2026, 10, 28),
      );
      expect(buckets.length, 5); // 28.09 … 26.10
      expect(buckets.first.start, day(2026, 9, 28)); // пн недели отметки
    });

    test('создана сегодня — один бакет 0', () {
      final buckets = habitScoreBuckets(dailyBool(), day(2026, 10, 28),
          const [], period: HabitBarPeriod.week, now: day(2026, 10, 28));
      expect(buckets.length, 1);
      expect(buckets[0].start, day(2026, 10, 26));
      expect(buckets[0].score, 0);
    });

    test('создание в будущем — пустой ряд бакетов', () {
      expect(
        habitScoreBuckets(dailyBool(), day(2026, 11, 5), const [],
            period: HabitBarPeriod.week, now: day(2026, 10, 28)),
        isEmpty,
      );
    });

    test('длинная история «да»: значения в (0, 1), растёт к 1', () {
      final c = dailyBool();
      final created = day(2026, 1, 1);
      final marks = <HabitMark>[
        for (var i = 0; i <= 300; i++)
          HabitMark(date: day(2026, 1, 1).add(Duration(days: i)), value: 2),
      ];
      final now = day(2026, 10, 28);
      final days = dailyStrength(c, created, marks, now: now);
      expect(days.length, 301);
      for (final d in days) {
        expect(d.score, greaterThan(0));
        expect(d.score, lessThan(1));
      }
      expect(days.last.score, greaterThan(0.99));
      final buckets = habitScoreBuckets(c, created, marks,
          period: HabitBarPeriod.week, now: now);
      expect(buckets.length, 44); // 29.12.2025 … 26.10.2026
      for (final b in buckets) {
        expect(b.score, greaterThan(0));
        expect(b.score, lessThan(1));
      }
      expect(buckets.last.score, greaterThan(0.99));
      expect(buckets.first.score, lessThan(buckets.last.score));
    });

    test('numeric — среднее по дням', () {
      final buckets = habitScoreBuckets(
        dailyNum(),
        day(2026, 10, 26),
        [mark(2026, 10, 26, 1500)],
        period: HabitBarPeriod.week,
        now: day(2026, 10, 28),
      );
      expect(buckets.single.start, day(2026, 10, 26));
      expect(buckets.single.score,
          closeTo(avg(chainScores(1, [0.75, 0.0, 0.0])), 1e-9));
    });
  });
}