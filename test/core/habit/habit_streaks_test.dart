// habit_streaks_test.dart — лучшие серии: прогоны выполненных дней из
// вычисленных записей (порт StreakList из Loop): «пропуск» — выполненный
// день и серию НЕ рвёт, пустой день рвёт; YES_AUTO дотягивает живой хвост
// до сегодня; сдвиг интервалов уводит старт левее создания; отметки до
// создания и позже сегодня; numeric — периоды; сортировка и лимит.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/habit/habit_config.dart';
import 'package:py_tasks2/core/habit/habit_streaks.dart';

HabitMark mark(int y, int m, int d, int v) =>
    HabitMark(date: DateTime(y, m, d), value: v);

const HabitConfig daily = HabitConfig(
  type: HabitType.boolean,
  freqNum: 1,
  freqDen: 1,
);

const HabitConfig weekly1 = HabitConfig(
  type: HabitType.boolean,
  freqNum: 1,
  freqDen: 7,
);

const HabitConfig weekly3 = HabitConfig(
  type: HabitType.boolean,
  freqNum: 3,
  freqDen: 7,
);

const HabitConfig numDaily8 = HabitConfig(
  type: HabitType.numeric,
  freqNum: 1,
  freqDen: 1,
  targetValue: 8,
  unit: 'л',
);

const HabitConfig numWeekly8 = HabitConfig(
  type: HabitType.numeric,
  freqNum: 1,
  freqDen: 7,
  targetValue: 8,
  unit: 'л',
);

DateTime d(int y, int m, int day) => DateTime(y, m, day);

void main() {
  group('ежедневная boolean', () {
    test('5 дней подряд — одна серия', () {
      final s = habitStreaks(
        daily,
        DateTime(2026, 10, 1),
        [
          mark(2026, 10, 2, 2),
          mark(2026, 10, 3, 2),
          mark(2026, 10, 4, 2),
          mark(2026, 10, 5, 2),
          mark(2026, 10, 6, 2),
        ],
        now: DateTime(2026, 10, 27),
      );
      expect(s.length, 1);
      expect(s.first.start, d(2026, 10, 2));
      expect(s.first.end, d(2026, 10, 6));
      expect(s.first.lengthDays, 5);
    });

    test('живой хвост: конец — сегодня', () {
      final s = habitStreaks(
        daily,
        DateTime(2026, 10, 1),
        [
          mark(2026, 10, 25, 2),
          mark(2026, 10, 26, 2),
          mark(2026, 10, 27, 2),
        ],
        now: DateTime(2026, 10, 27),
      );
      expect(s.length, 1);
      expect(s.first.start, d(2026, 10, 25));
      expect(s.first.end, d(2026, 10, 27)); // не завтра
      expect(s.first.lengthDays, 3);
    });

    test('пропуск НЕ рвёт серию (skip — выполненный день, как в Loop)', () {
      final s = habitStreaks(
        daily,
        DateTime(2026, 10, 1),
        [
          mark(2026, 10, 2, 2),
          mark(2026, 10, 3, 2),
          mark(2026, 10, 4, 1), // пропуск — день считается выполненным
          mark(2026, 10, 5, 2),
        ],
        now: DateTime(2026, 10, 27),
      );
      expect(s.length, 1);
      expect(s.first.start, d(2026, 10, 2));
      expect(s.first.end, d(2026, 10, 5));
      expect(s.first.lengthDays, 4);
    });

    test('пустой день рвёт: две серии, новые сверху', () {
      final s = habitStreaks(
        daily,
        DateTime(2026, 10, 1),
        [
          mark(2026, 10, 2, 2),
          mark(2026, 10, 3, 2),
          // 4-е — пусто
          mark(2026, 10, 5, 2),
        ],
        now: DateTime(2026, 10, 27),
      );
      expect(s.length, 2);
      expect(s.first.start, d(2026, 10, 5)); // новее — первой
      expect(s.first.lengthDays, 1);
      expect(s.last.start, d(2026, 10, 2));
      expect(s.last.lengthDays, 2);
    });

    test('вся история включая сегодня — одна живая серия', () {
      final s = habitStreaks(
        daily,
        DateTime(2026, 10, 20),
        [
          for (var i = 20; i <= 27; i++) mark(2026, 10, i, 2),
        ],
        now: DateTime(2026, 10, 27),
      );
      expect(s.length, 1);
      expect(s.first.start, d(2026, 10, 20));
      expect(s.first.end, d(2026, 10, 27));
      expect(s.first.lengthDays, 8);
    });
  });

  group('недельная (1/7): YES_AUTO дотягивает дни', () {
    test('отметка в текущей неделе — живая серия, конец сегодня', () {
      final s = habitStreaks(
        weekly1,
        DateTime(2026, 9, 28), // понедельник
        [mark(2026, 10, 26, 2)],
        now: DateTime(2026, 10, 27),
      );
      expect(s.length, 1);
      expect(s.first.start, d(2026, 10, 26));
      expect(s.first.end, d(2026, 10, 27));
      expect(s.first.lengthDays, 2);
    });

    test('текущая неделя без отметки — серия закрылась прошлой неделей', () {
      final s = habitStreaks(
        weekly1,
        DateTime(2026, 9, 28),
        [
          mark(2026, 9, 28, 2),
          mark(2026, 10, 5, 2),
          mark(2026, 10, 12, 2),
        ],
        now: DateTime(2026, 10, 27),
      );
      expect(s.length, 1);
      expect(s.first.start, d(2026, 9, 28));
      expect(s.first.end, d(2026, 10, 18)); // конец 3-й недели
      expect(s.first.lengthDays, 21);
      expect(s.first.end, isNot(d(2026, 10, 27))); // не сегодня
    });

    test('4 закрытые недели + текущая — одна живая, 30 дней', () {
      final s = habitStreaks(
        weekly1,
        DateTime(2026, 9, 28),
        [
          mark(2026, 9, 28, 2),
          mark(2026, 10, 5, 2),
          mark(2026, 10, 12, 2),
          mark(2026, 10, 19, 2),
          mark(2026, 10, 26, 2),
        ],
        now: DateTime(2026, 10, 27),
      );
      expect(s.length, 1);
      expect(s.first.start, d(2026, 9, 28));
      expect(s.first.end, d(2026, 10, 27));
      expect(s.first.lengthDays, 30);
    });
  });

  group('недельная с квотой 3/7', () {
    test('две недели по 3 «да»: сдвиг уводит старт левее создания', () {
      final s = habitStreaks(
        weekly3,
        DateTime(2026, 9, 28),
        [
          // Неделя 0 (28.09–04.10): три «да».
          mark(2026, 9, 29, 2),
          mark(2026, 9, 30, 2),
          mark(2026, 10, 1, 2),
          // Неделя 1 (05–11.10): три «да».
          mark(2026, 10, 5, 2),
          mark(2026, 10, 6, 2),
          mark(2026, 10, 7, 2),
        ],
        now: DateTime(2026, 10, 20),
      );
      // Интервалы после сдвига наложений: [25.09–01.10], [29.09–05.10],
      // [30.09–06.10], [05.10–11.10] → сплошные выполненные дни
      // 25.09–11.10. Старт левее создания 28.09 — Loop считает эти дни.
      expect(s.length, 1);
      expect(s.first.start, d(2026, 9, 25));
      expect(s.first.end, d(2026, 10, 11));
      expect(s.first.lengthDays, 17);
    });

    test('два «да» подряд — серия из двух дней (квота не нужна)', () {
      final s = habitStreaks(
        weekly3,
        DateTime(2026, 9, 28),
        [
          mark(2026, 9, 29, 2),
          mark(2026, 9, 30, 2),
        ],
        now: DateTime(2026, 10, 20),
      );
      // Серии — про подряд выполненные дни, а не про квоту интервалов.
      expect(s.length, 1);
      expect(s.first.start, d(2026, 9, 29));
      expect(s.first.end, d(2026, 9, 30));
      expect(s.first.lengthDays, 2);
    });
  });

  group('numeric', () {
    test('недельная: накопление 5000+3000 и разовая 8000 — 14 дней', () {
      final s = habitStreaks(
        numWeekly8,
        DateTime(2026, 9, 28),
        [
          mark(2026, 9, 29, 5000),
          mark(2026, 9, 30, 3000), // сумма недели 0 = 8000
          mark(2026, 10, 6, 8000), // неделя 1 за один день
        ],
        now: DateTime(2026, 10, 13),
      );
      expect(s.length, 1);
      expect(s.first.start, d(2026, 9, 28));
      expect(s.first.end, d(2026, 10, 11));
      expect(s.first.lengthDays, 14);
    });

    test('дневная: дни ниже цели — серий нет', () {
      final s = habitStreaks(
        numDaily8,
        DateTime(2026, 10, 1),
        [
          mark(2026, 10, 2, 5000),
          mark(2026, 10, 3, 3000),
        ],
        now: DateTime(2026, 10, 27),
      );
      expect(s, isEmpty);
    });
  });

  group('границы', () {
    test('отметки раньше создания расширяют историю назад', () {
      final s = habitStreaks(
        daily,
        DateTime(2026, 10, 10),
        [
          mark(2026, 10, 5, 2),
          mark(2026, 10, 6, 2),
          mark(2026, 10, 7, 2),
        ],
        now: DateTime(2026, 10, 27),
      );
      expect(s.length, 1);
      expect(s.first.start, d(2026, 10, 5));
      expect(s.first.end, d(2026, 10, 7));
      expect(s.first.lengthDays, 3);
    });

    test('отметки позже сегодня не считаются', () {
      final s = habitStreaks(
        weekly1,
        DateTime(2026, 9, 28),
        [mark(2026, 10, 28, 2)], // внутри текущей недели, но завтра
        now: DateTime(2026, 10, 27),
      );
      expect(s, isEmpty);
    });

    test('пустая история — пустой список', () {
      expect(
        habitStreaks(daily, DateTime(2026, 10, 1), const [],
            now: DateTime(2026, 10, 27)),
        isEmpty,
      );
    });

    test('только пропуск — серия из одного дня (skip выполнен)', () {
      final s = habitStreaks(
        daily,
        DateTime(2026, 10, 1),
        [mark(2026, 10, 5, 1)],
        now: DateTime(2026, 10, 27),
      );
      expect(s.length, 1);
      expect(s.first.start, d(2026, 10, 5));
      expect(s.first.end, d(2026, 10, 5));
      expect(s.first.lengthDays, 1);
    });
  });

  group('сортировка и лимит', () {
    // Создание 01.09, сегодня 27.10. Серии:
    //   A 02–04.09 (3), B 10–16.09 (7), C 20–24.09 (5), D 01–02.10 (2).
    List<HabitMark> fourStreaks() => [
          for (var i = 2; i <= 4; i++) mark(2026, 9, i, 2),
          for (var i = 10; i <= 16; i++) mark(2026, 9, i, 2),
          for (var i = 20; i <= 24; i++) mark(2026, 9, i, 2),
          mark(2026, 10, 1, 2),
          mark(2026, 10, 2, 2),
        ];

    test('порядок показа — новые сверху', () {
      final s = habitStreaks(
        daily,
        DateTime(2026, 9, 1),
        fourStreaks(),
        now: DateTime(2026, 10, 27),
      );
      expect(s.map((x) => x.lengthDays).toList(), [2, 5, 7, 3]);
      expect(s.first.start, d(2026, 10, 1));
      expect(s.last.start, d(2026, 9, 2));
    });

    test('лимит: топ-3 по длине, показ — новые сверху', () {
      final s = habitStreaks(
        daily,
        DateTime(2026, 9, 1),
        fourStreaks(),
        now: DateTime(2026, 10, 27),
        limit: 3, // топ: B(7), C(5), A(3); D(2) не влезла
      );
      expect(s.map((x) => x.lengthDays).toList(), [5, 7, 3]);
      expect(s.first.start, d(2026, 9, 20)); // C новее B
    });

    test('равная длина — новее выше', () {
      final s = habitStreaks(
        daily,
        DateTime(2026, 10, 1),
        [
          for (var i = 2; i <= 4; i++) mark(2026, 10, i, 2),
          for (var i = 8; i <= 10; i++) mark(2026, 10, i, 2),
        ],
        now: DateTime(2026, 10, 27),
      );
      expect(s.length, 2);
      expect(s.first.start, d(2026, 10, 8));
      expect(s.map((x) => x.lengthDays).toList(), [3, 3]);
    });
  });
}