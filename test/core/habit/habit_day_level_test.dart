// habit_day_level_test.dart — habitDayLevel (уровень заливки клетки
// истории, UI_RULES §3) и nextBooleanMark (цикл boolean-отметки по
// тапу в списке). Логика — lib/core/habit/habit_config.dart.

import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/habit/habit_config.dart';

void main() {
  // Создана в пн 05.01.2026; «сегодня» по умолчанию — чт 08.01
  // (интервал [05.01, 12.01) ещё открыт).
  final DateTime created = DateTime(2026, 1, 5);
  final DateTime today = DateTime(2026, 1, 8);

  HabitConfig boolHabit(int freqNum, int freqDen) => HabitConfig(
        type: HabitType.boolean,
        freqNum: freqNum,
        freqDen: freqDen,
        targetValue: 0,
        unit: '',
      );

  HabitMark mark(DateTime d, int value) => HabitMark(date: d, value: value);

  group('habitDayLevel', () {
    test('boolean «да» — уровень 3, где бы ни стояла', () {
      final c = boolHabit(1, 1);
      final marks = <HabitMark>[mark(DateTime(2026, 1, 6), 2)];
      expect(habitDayLevel(c, created, marks, DateTime(2026, 1, 6), today),
          3);
      // И задним числом, раньше создания.
      final early = <HabitMark>[mark(DateTime(2025, 12, 15), 2)];
      expect(
        habitDayLevel(
            c, created, early, DateTime(2025, 12, 15), DateTime(2026, 1, 8)),
        3,
      );
    });

    test('ежедневная: без отметки и «не выполнил» — 0', () {
      final c = boolHabit(1, 1);
      expect(habitDayLevel(c, created, const [], DateTime(2026, 1, 6), today),
          0);
      final skip = <HabitMark>[mark(DateTime(2026, 1, 6), 1)];
      expect(habitDayLevel(c, created, skip, DateTime(2026, 1, 6), today), 0);
    });

    test('раз в 7 дней: без отметки в открытом интервале — 1 (и сегодня)',
        () {
      final c = boolHabit(1, 7);
      expect(habitDayLevel(c, created, const [], DateTime(2026, 1, 6), today),
          1);
      expect(habitDayLevel(c, created, const [], DateTime(2026, 1, 8), today),
          1);
    });

    test('раз в 7 дней: «не выполнил» = «нет отметки» в открытом', () {
      final c = boolHabit(1, 7);
      final skip = <HabitMark>[mark(DateTime(2026, 1, 6), 1)];
      expect(habitDayLevel(c, created, skip, DateTime(2026, 1, 6), today), 1);
    });

    test('раз в 7 дней: закрытый без «да» — 0 (и «не выполнил» тоже)', () {
      final c = boolHabit(1, 7);
      final t = DateTime(2026, 1, 13); // [05.01, 12.01) закрыт
      expect(habitDayLevel(c, created, const [], DateTime(2026, 1, 6), t), 0);
      final skip = <HabitMark>[mark(DateTime(2026, 1, 6), 1)];
      expect(habitDayLevel(c, created, skip, DateTime(2026, 1, 6), t), 0);
    });

    test('раз в 7 дней: закрытый с «да» — остальные дни интервала 1', () {
      final c = boolHabit(1, 7);
      final marks = <HabitMark>[mark(DateTime(2026, 1, 6), 2)];
      final t = DateTime(2026, 1, 20); // оба интервала закрыты
      // [05.01, 12.01): квота выполнена — соседние дни бледные.
      expect(habitDayLevel(c, created, marks, DateTime(2026, 1, 7), t), 1);
      expect(habitDayLevel(c, created, marks, DateTime(2026, 1, 11), t), 1);
      // [12.01, 19.01): закрыт, квоты нет — белые.
      expect(habitDayLevel(c, created, marks, DateTime(2026, 1, 13), t), 0);
      expect(habitDayLevel(c, created, marks, DateTime(2026, 1, 18), t), 0);
    });

    test('отметка раньше создания: её неделя бледная, соседние — белые',
        () {
      final c = boolHabit(1, 7);
      // Отметка 15.12.2025 — раньше создания 05.01.2026.
      final marks = <HabitMark>[mark(DateTime(2025, 12, 15), 2)];
      // Сетка от 15.12: интервал [15.12, 22.12) с «да» — квота есть.
      expect(
          habitDayLevel(c, created, marks, DateTime(2025, 12, 18), today), 1);
      // Сама отметка — чёрная.
      expect(
          habitDayLevel(c, created, marks, DateTime(2025, 12, 15), today), 3);
      // Раньше сетки и соседние недели без отметок — белые.
      expect(
          habitDayLevel(c, created, marks, DateTime(2025, 12, 10), today), 0);
      expect(
          habitDayLevel(c, created, marks, DateTime(2025, 12, 25), today), 0);
    });

    test('3 раза в 7 дней: 2 «да» мало, 3 хватает', () {
      final c = boolHabit(3, 7);
      final t = DateTime(2026, 1, 20);
      final two = <HabitMark>[
        mark(DateTime(2026, 1, 6), 2),
        mark(DateTime(2026, 1, 7), 2),
      ];
      expect(habitDayLevel(c, created, two, DateTime(2026, 1, 8), t), 0);
      final three = <HabitMark>[
        ...two,
        mark(DateTime(2026, 1, 8), 2),
      ];
      expect(habitDayLevel(c, created, three, DateTime(2026, 1, 9), t), 1);
    });

    test('числовая: закрытый интервал — бледная при сумме ≥ цели', () {
      const c = HabitConfig(
        type: HabitType.numeric,
        freqNum: 1,
        freqDen: 7,
        targetValue: 7,
        unit: '',
      );
      final t = DateTime(2026, 1, 20);
      final sum7 = <HabitMark>[
        mark(DateTime(2026, 1, 6), 3000),
        mark(DateTime(2026, 1, 7), 4000),
      ];
      expect(habitDayLevel(c, created, sum7, DateTime(2026, 1, 8), t), 1);
      final sum6 = <HabitMark>[
        mark(DateTime(2026, 1, 6), 3000),
        mark(DateTime(2026, 1, 7), 3000),
      ];
      expect(habitDayLevel(c, created, sum6, DateTime(2026, 1, 8), t), 0);
    });

    test('числовая: значение дня — 3 при ≥ цели, 2 при частичном', () {
      const c = HabitConfig(
        type: HabitType.numeric,
        freqNum: 1,
        freqDen: 1,
        targetValue: 8,
        unit: '',
      );
      final marks = <HabitMark>[
        mark(DateTime(2026, 1, 6), 8000),
        mark(DateTime(2026, 1, 7), 3000),
      ];
      expect(habitDayLevel(c, created, marks, DateTime(2026, 1, 6), today),
          3);
      expect(habitDayLevel(c, created, marks, DateTime(2026, 1, 7), today),
          2);
    });
  });

  group('nextBooleanMark', () {
    test('цикл: нет → «да» → «пропуск» → нет', () {
      expect(nextBooleanMark(null), 2);
      expect(nextBooleanMark(2), 1);
      expect(nextBooleanMark(1), null);
    });

    test('мусорное значение — как «нет», следующий шаг «да»', () {
      expect(nextBooleanMark(0), 2);
      expect(nextBooleanMark(999), 2);
    });
  });

group('hasMonthLabel — подпись над первой полной неделей месяца', () {
  test('1-е число — понедельник: неделя 1-го подписана (июнь 2026)', () {
    expect(hasMonthLabel(DateTime(2026, 6, 1)), isTrue); // 1–7 июня
  });

  test('1-е число — пятница: подписан первый понедельник (май 2026)', () {
    expect(hasMonthLabel(DateTime(2026, 4, 27)), isFalse); // 27.04–03.05, разрезана
    expect(hasMonthLabel(DateTime(2026, 5, 4)), isTrue); // 4–10 мая
  });

  test('1-е число — воскресенье: подписан понедельник 2-го (март 2026)', () {
    expect(hasMonthLabel(DateTime(2026, 2, 23)), isFalse); // 23.02–01.03, разрезана
    expect(hasMonthLabel(DateTime(2026, 3, 2)), isTrue); // 2–8 марта
  });

  test('1-е число — понедельник, месяц короткий (февраль 2027)', () {
    expect(hasMonthLabel(DateTime(2027, 2, 1)), isTrue); // 1–7 февраля
  });

  test('прочие недели месяца — без подписи', () {
    expect(hasMonthLabel(DateTime(2026, 6, 8)), isFalse);
    expect(hasMonthLabel(DateTime(2026, 6, 15)), isFalse);
    expect(hasMonthLabel(DateTime(2026, 6, 29)), isFalse); // 29.06–05.07 — июньская, но не первая
  });
});  
}