import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/habit/habit_bars.dart';
import 'package:py_tasks2/core/habit/habit_config.dart';

void main() {
  group('bucketStartOf — календарные границы бакетов', () {
    test('день — сама дата', () {
      expect(bucketStartOf(DateTime(2026, 10, 26), HabitBarPeriod.day),
          DateTime(2026, 10, 26));
    });

    test('неделя — понедельник (воскресенье и середина недели)', () {
      // 2026-10-25 — воскресенье, его неделя начинается в пн 19-го.
      expect(bucketStartOf(DateTime(2026, 10, 25), HabitBarPeriod.week),
          DateTime(2026, 10, 19));
      // 2026-06-03 (ср) → пн 1 июня; неделя, начавшаяся в мае, — нет.
      expect(bucketStartOf(DateTime(2026, 6, 3), HabitBarPeriod.week),
          DateTime(2026, 6, 1));
      // 2026-07-01 (ср) → пн 29 июня: переход через границу месяца.
      expect(bucketStartOf(DateTime(2026, 7, 1), HabitBarPeriod.week),
          DateTime(2026, 6, 29));
    });

    test('месяц — первое число', () {
      expect(bucketStartOf(DateTime(2026, 6, 15), HabitBarPeriod.month),
          DateTime(2026, 6, 1));
      expect(bucketStartOf(DateTime(2026, 12, 31), HabitBarPeriod.month),
          DateTime(2026, 12, 1));
    });

    test('квартал — первое число квартала', () {
      expect(bucketStartOf(DateTime(2026, 2, 10), HabitBarPeriod.quarter),
          DateTime(2026, 1, 1));
      expect(bucketStartOf(DateTime(2026, 4, 15), HabitBarPeriod.quarter),
          DateTime(2026, 4, 1));
      expect(bucketStartOf(DateTime(2026, 7, 4), HabitBarPeriod.quarter),
          DateTime(2026, 7, 1));
      expect(bucketStartOf(DateTime(2026, 12, 31), HabitBarPeriod.quarter),
          DateTime(2026, 10, 1));
    });

    test('год — 1 января', () {
      expect(bucketStartOf(DateTime(2026, 6, 15), HabitBarPeriod.year),
          DateTime(2026, 1, 1));
    });
  });

  group('nextBucketStart — следующий бакет подряд', () {
    test('день: конец февраля невисокосного года', () {
      expect(nextBucketStart(DateTime(2026, 2, 28), HabitBarPeriod.day),
          DateTime(2026, 3, 1));
    });

    test('неделя: через границу месяца (пн 23 февраля → пн 2 марта)', () {
      expect(nextBucketStart(DateTime(2026, 2, 23), HabitBarPeriod.week),
          DateTime(2026, 3, 2));
    });

    test('месяц: декабрь → январь следующего года', () {
      expect(nextBucketStart(DateTime(2026, 12, 1), HabitBarPeriod.month),
          DateTime(2027, 1, 1));
    });

    test('квартал: октябрь → январь следующего года', () {
      expect(nextBucketStart(DateTime(2026, 10, 1), HabitBarPeriod.quarter),
          DateTime(2027, 1, 1));
    });

    test('год', () {
      expect(nextBucketStart(DateTime(2026, 1, 1), HabitBarPeriod.year),
          DateTime(2027, 1, 1));
    });
  });

  group('habitBars — суммы по бакетам', () {
    test('boolean по неделям: «да» считаются, пропуск — нет; пустые в ряду', () {
      final marks = <HabitMark>[
        HabitMark(date: DateTime(2026, 9, 29), value: 2), // неделя 28.09
        HabitMark(date: DateTime(2026, 9, 30), value: 1), // пропуск — 0
        HabitMark(date: DateTime(2026, 10, 1), value: 2), // та же неделя
        HabitMark(date: DateTime(2026, 10, 6), value: 2), // неделя 05.10
      ];
      final bars = habitBars(
        const HabitConfig(type: HabitType.boolean, freqNum: 3, freqDen: 7),
        DateTime(2026, 10, 1), // четверг: его неделя началась 28.09
        marks,
        period: HabitBarPeriod.week,
        now: DateTime(2026, 10, 12), // понедельник — текущая неделя
      );
      expect(bars.length, 3);
      expect(bars[0], (start: DateTime(2026, 9, 28), sum: 2));
      expect(bars[1], (start: DateTime(2026, 10, 5), sum: 1));
      expect(bars[2], (start: DateTime(2026, 10, 12), sum: 0)); // неполный
    });

    test('numeric по месяцам: сумма значений ×1000', () {
      final marks = <HabitMark>[
        HabitMark(date: DateTime(2026, 1, 20), value: 1500), // 1,5
        HabitMark(date: DateTime(2026, 1, 25), value: 1000), // 1
        HabitMark(date: DateTime(2026, 2, 1), value: 500), // 0,5
      ];
      final bars = habitBars(
        const HabitConfig(
          type: HabitType.numeric,
          freqNum: 1,
          freqDen: 30,
          targetValue: 2,
        ),
        DateTime(2026, 1, 15),
        marks,
        period: HabitBarPeriod.month,
        now: DateTime(2026, 2, 15),
      );
      expect(bars.length, 2);
      expect(bars[0], (start: DateTime(2026, 1, 1), sum: 2500));
      expect(bars[1], (start: DateTime(2026, 2, 1), sum: 500));
    });

    test('ранняя отметка раньше создания расширяет диапазон и считается', () {
      final bars = habitBars(
        const HabitConfig(type: HabitType.boolean, freqNum: 1, freqDen: 1),
        DateTime(2026, 3, 10),
        <HabitMark>[HabitMark(date: DateTime(2026, 1, 6), value: 2)],
        period: HabitBarPeriod.month,
        now: DateTime(2026, 3, 15),
      );
      expect(bars.length, 3);
      expect(bars[0], (start: DateTime(2026, 1, 1), sum: 1));
      expect(bars[1], (start: DateTime(2026, 2, 1), sum: 0));
      expect(bars[2], (start: DateTime(2026, 3, 1), sum: 0));
    });

    test('по дням: каждый день — свой бакет, пропуск не считается', () {
      final marks = <HabitMark>[
        HabitMark(date: DateTime(2026, 10, 1), value: 2),
        HabitMark(date: DateTime(2026, 10, 2), value: 1), // пропуск
        HabitMark(date: DateTime(2026, 10, 3), value: 2),
        HabitMark(date: DateTime(2026, 10, 4), value: 2),
      ];
      final bars = habitBars(
        const HabitConfig(type: HabitType.boolean, freqNum: 1, freqDen: 1),
        DateTime(2026, 10, 1),
        marks,
        period: HabitBarPeriod.day,
        now: DateTime(2026, 10, 4),
      );
      expect(bars.map((b) => b.sum).toList(), <int>[1, 0, 1, 1]);
    });

    test('по кварталам: сплошной ряд через границу квартала', () {
      final marks = <HabitMark>[
        HabitMark(date: DateTime(2026, 2, 10), value: 2),
        HabitMark(date: DateTime(2026, 3, 31), value: 2),
        HabitMark(date: DateTime(2026, 4, 1), value: 2),
        HabitMark(date: DateTime(2026, 4, 2), value: 2),
      ];
      final bars = habitBars(
        const HabitConfig(type: HabitType.boolean, freqNum: 1, freqDen: 7),
        DateTime(2026, 2, 1),
        marks,
        period: HabitBarPeriod.quarter,
        now: DateTime(2026, 4, 5),
      );
      expect(bars.length, 2);
      expect(bars[0], (start: DateTime(2026, 1, 1), sum: 2));
      expect(bars[1], (start: DateTime(2026, 4, 1), sum: 2));
    });

    test('по годам: текущий год — последний, неполный', () {
      final marks = <HabitMark>[
        HabitMark(date: DateTime(2025, 6, 20), value: 2),
        HabitMark(date: DateTime(2026, 1, 5), value: 2),
      ];
      final bars = habitBars(
        const HabitConfig(type: HabitType.boolean, freqNum: 1, freqDen: 1),
        DateTime(2025, 6, 15),
        marks,
        period: HabitBarPeriod.year,
        now: DateTime(2026, 10, 26),
      );
      expect(bars.length, 2);
      expect(bars[0], (start: DateTime(2025, 1, 1), sum: 1));
      expect(bars[1], (start: DateTime(2026, 1, 1), sum: 1));
    });

    test('создание сегодня без отметок — один пустой бакет', () {
      final bars = habitBars(
        const HabitConfig(type: HabitType.boolean, freqNum: 1, freqDen: 1),
        DateTime(2026, 10, 26),
        const <HabitMark>[],
        period: HabitBarPeriod.week,
        now: DateTime(2026, 10, 26),
      );
      expect(bars.length, 1);
      expect(bars[0], (start: DateTime(2026, 10, 26), sum: 0));
    });

    test('время в датах отбрасывается', () {
      final bars = habitBars(
        const HabitConfig(type: HabitType.boolean, freqNum: 1, freqDen: 1),
        DateTime(2026, 10, 1, 13, 45),
        <HabitMark>[HabitMark(date: DateTime(2026, 10, 2, 23, 59), value: 2)],
        period: HabitBarPeriod.day,
        now: DateTime(2026, 10, 2, 8, 0),
      );
      expect(bars.length, 2);
      expect(bars[0].sum, 0);
      expect(bars[1].sum, 1);
    });
  });
}