// habit_frequency_test.dart — частота по дняям недели: карта месяц →
// 7 счётчиков (пн = 0), знаменатели кружков (вхождения дня недели в
// месяц, максимум по истории), границы месяцев и года, нормализация.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/habit/habit_config.dart';
import 'package:py_tasks2/core/habit/habit_frequency.dart';

 HabitMark mark(int y, int m, int d, int v) =>
    HabitMark(date: DateTime(y, m, d), value: v);

HabitConfig boolCfg() => const HabitConfig(
      type: HabitType.boolean,
      freqNum: 1,
      freqDen: 1,
    );

HabitConfig numCfg() => const HabitConfig(
      type: HabitType.numeric,
      freqNum: 1,
      freqDen: 1,
      targetValue: 8,
      unit: 'л',
    );

void main() {
  group('weekdayOccurrencesInMonth', () {
    // Октябрь 2026: 31 день, 1-е — четверг → пн-ср и вс по 4,
    // чт-сб по 5.
    test('октябрь 2026 (31 день с четверга)', () {
      expect(
        weekdayOccurrencesInMonth(DateTime(2026, 10, 1)),
        [4, 4, 4, 5, 5, 5, 4],
      );
    });

    test('февраль 2026 — невисокосный, всем по 4', () {
      expect(
        weekdayOccurrencesInMonth(DateTime(2026, 2, 1)),
        [4, 4, 4, 4, 4, 4, 4],
      );
    });

    // Февраль 2024: 29 дней, 1-е — четверг → четвергу 5.
    test('февраль 2024 — високосный', () {
      expect(
        weekdayOccurrencesInMonth(DateTime(2024, 2, 1)),
        [4, 4, 4, 5, 4, 4, 4],
      );
    });

    // Декабрь 2026: 31 день, 1-е — вторник → вт-чт по 5.
    test('декабрь 2026 (31 день со вторника)', () {
      expect(
        weekdayOccurrencesInMonth(DateTime(2026, 12, 1)),
        [4, 5, 5, 5, 4, 4, 4],
      );
    });

    test('нормализация: любой день месяца и время — как первое число',
        () {
      final a = weekdayOccurrencesInMonth(DateTime(2026, 10, 1));
      expect(weekdayOccurrencesInMonth(DateTime(2026, 10, 17)), a);
      expect(weekdayOccurrencesInMonth(DateTime(2026, 10, 31, 15, 30)), a);
    });
  });

  group('weekdayFrequency — boolean', () {
    test('три «да» в понедельники октября', () {
      final map = weekdayFrequency(boolCfg(), [
        mark(2026, 10, 5, 2),
        mark(2026, 10, 12, 2),
        mark(2026, 10, 19, 2),
      ]);
      expect(map[DateTime(2026, 10, 1)], [3, 0, 0, 0, 0, 0, 0]);
    });

    test('месяц только с пропуском — в карте, нули', () {
      final map = weekdayFrequency(boolCfg(), [mark(2026, 10, 6, 1)]);
      expect(map[DateTime(2026, 10, 1)], [0, 0, 0, 0, 0, 0, 0]);
      expect(map.length, 1);
    });

    test('соседние месяцы — разные ключи (ср 30.09 и чт 01.10)', () {
      final map = weekdayFrequency(boolCfg(), [
        mark(2026, 9, 30, 2),
        mark(2026, 10, 1, 2),
      ]);
      expect(map.length, 2);
      expect(map[DateTime(2026, 9, 1)]![2], 1); // среда
      expect(map[DateTime(2026, 10, 1)]![3], 1); // четверг
    });

    test('декабрь→январь — год в ключе меняется', () {
      final map = weekdayFrequency(boolCfg(), [
        mark(2026, 12, 31, 2), // четверг
        mark(2027, 1, 1, 2), // пятница
      ]);
      expect(map.length, 2);
      expect(map[DateTime(2026, 12, 1)]![3], 1);
      expect(map[DateTime(2027, 1, 1)]![4], 1);
    });

    test('пустая история — пустая карта', () {
      expect(weekdayFrequency(boolCfg(), const []), isEmpty);
    });

    test('дубль дня — побеждает последняя отметка', () {
      final map = weekdayFrequency(boolCfg(), [
        mark(2026, 10, 5, 2),
        mark(2026, 10, 5, 1), // «да» заменена пропуском
      ]);
      expect(map[DateTime(2026, 10, 1)], [0, 0, 0, 0, 0, 0, 0]);
    });

    test('время отметки отбрасывается (23:59 понедельника)', () {
      final map = weekdayFrequency(boolCfg(), [
        HabitMark(date: DateTime(2026, 10, 5, 23, 59), value: 2),
      ]);
      expect(map[DateTime(2026, 10, 1)]![0], 1);
    });
  });

  group('weekdayFrequency — numeric', () {
    test('сумма значений (×1000) по дню недели', () {
      final map = weekdayFrequency(numCfg(), [
        mark(2026, 10, 5, 1500),
        mark(2026, 10, 12, 2500),
      ]);
      expect(map[DateTime(2026, 10, 1)]![0], 4000);
    });

    test('значение 1 (пропуск) не считается', () {
      final map = weekdayFrequency(numCfg(), [mark(2026, 10, 5, 1)]);
      expect(map[DateTime(2026, 10, 1)], [0, 0, 0, 0, 0, 0, 0]);
    });
  });

  group('maxWeekdayFrequency', () {
    test('пустая карта — 1', () {
      expect(maxWeekdayFrequency(const {}), 1);
    });

    test('берёт максимум счётчиков', () {
      final map = <DateTime, List<int>>{
        DateTime(2026, 10, 1): [3, 0, 0, 0, 0, 0, 0],
        DateTime(2026, 9, 1): [0, 5, 0, 0, 0, 0, 0],
      };
      expect(maxWeekdayFrequency(map), 5);
    });

    test('все нули — 1', () {
      final map = <DateTime, List<int>>{
        DateTime(2026, 10, 1): [0, 0, 0, 0, 0, 0, 0],
      };
      expect(maxWeekdayFrequency(map), 1);
    });
  });
}