// habit_entries_test.dart — вычисленные записи: интервалы «от отметок»
// и YES_AUTO (ежедневная/недельная/3-в-неделю/месячная с реальной
// длиной), сдвиг наложений, пропуск, числовые периоды (день/неделя
// пн/календарный месяц), урезание цели пропусками, границы, якорь.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/habit/habit_config.dart';
import 'package:py_tasks2/core/habit/habit_entries.dart';

HabitMark mark(int y, int m, int d, int v) =>
    HabitMark(date: DateTime(y, m, d), value: v);

DateTime d(int y, int m, int dd) => DateTime(y, m, dd);

HabitConfig daily() => const HabitConfig(
      type: HabitType.boolean,
      freqNum: 1,
      freqDen: 1,
    );

HabitConfig weekly() => const HabitConfig(
      type: HabitType.boolean,
      freqNum: 1,
      freqDen: 7,
    );

HabitConfig thrice() => const HabitConfig(
      type: HabitType.boolean,
      freqNum: 3,
      freqDen: 7,
    );

HabitConfig monthly() => const HabitConfig(
      type: HabitType.boolean,
      freqNum: 1,
      freqDen: 30,
    );

HabitConfig numDaily() => const HabitConfig(
      type: HabitType.numeric,
      freqNum: 1,
      freqDen: 1,
      targetValue: 2,
      unit: 'л',
    );

HabitConfig numWeekly() => const HabitConfig(
      type: HabitType.numeric,
      freqNum: 1,
      freqDen: 7,
      targetValue: 8,
      unit: 'л',
    );

HabitConfig numMonthly() => const HabitConfig(
      type: HabitType.numeric,
      freqNum: 1,
      freqDen: 30,
      targetValue: 40,
      unit: 'л',
    );

void main() {
  // Октябрь 2026: 1-е — четверг → 5, 12, 19, 26 — понедельники.

  group('ежедневная булева', () {
    test('одиночное «да»: день выполнен, соседи неизвестны', () {
      final e = computeHabitEntries(daily(), d(2026, 10, 1),
          [mark(2026, 10, 7, 2)],
          now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 7)).value, EntryValues.yesManual);
      expect(e.entryAt(d(2026, 10, 7)).completed, isTrue);
      expect(e.entryAt(d(2026, 10, 6)).value, EntryValues.unknown);
      expect(e.entryAt(d(2026, 10, 6)).completed, isFalse);
      expect(e.entryAt(d(2026, 10, 8)).value, EntryValues.unknown);
    });

    test('пропуск: выполнен, интервала не создаёт', () {
      final e = computeHabitEntries(daily(), d(2026, 10, 1),
          [mark(2026, 10, 7, 1)],
          now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 7)).value, EntryValues.skip);
      expect(e.entryAt(d(2026, 10, 7)).completed, isTrue);
      expect(e.byDay.length, 1);
    });

    test('время отметки и now отбрасывается', () {
      final e = computeHabitEntries(
        daily(),
        d(2026, 10, 1),
        [HabitMark(date: DateTime(2026, 10, 7, 23, 59), value: 2)],
        now: DateTime(2026, 10, 28, 15, 30),
      );
      expect(e.entryAt(d(2026, 10, 7)).value, EntryValues.yesManual);
    });

    test('дубль дня — побеждает последняя отметка', () {
      final e = computeHabitEntries(daily(), d(2026, 10, 1),
          [mark(2026, 10, 7, 2), mark(2026, 10, 7, 1)],
          now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 7)).value, EntryValues.skip);
    });

    test('отметка позже сегодня не учитывается', () {
      final e = computeHabitEntries(daily(), d(2026, 10, 1),
          [mark(2026, 10, 29, 2)],
          now: d(2026, 10, 28));
      expect(e.byDay, isEmpty);
      expect(e.entryAt(d(2026, 10, 29)).value, EntryValues.unknown);
    });

    test('отметка раньше создания расширяет историю (якорь)', () {
      final e = computeHabitEntries(daily(), d(2026, 10, 10),
          [mark(2026, 10, 1, 2)],
          now: d(2026, 10, 28));
      expect(e.anchor, d(2026, 10, 1));
      expect(e.entryAt(d(2026, 10, 1)).value, EntryValues.yesManual);
    });

    test('создание в будущем — записей нет', () {
      final e = computeHabitEntries(
          daily(), d(2026, 11, 5), const [],
          now: d(2026, 10, 28));
      expect(e.byDay, isEmpty);
      expect(e.entryAt(d(2026, 10, 20)).value, EntryValues.unknown);
    });
  });

  group('недельная (1/7): YES_AUTO', () {
    test('одно «да» красит неделю вперёд', () {
      final e = computeHabitEntries(weekly(), d(2026, 10, 1),
          [mark(2026, 10, 5, 2)],
          now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 4)).value, EntryValues.unknown);
      expect(e.entryAt(d(2026, 10, 5)).value, EntryValues.yesManual);
      expect(e.entryAt(d(2026, 10, 6)).value, EntryValues.yesAuto);
      expect(e.entryAt(d(2026, 10, 6)).completed, isTrue);
      expect(e.entryAt(d(2026, 10, 11)).value, EntryValues.yesAuto);
      expect(e.entryAt(d(2026, 10, 12)).value, EntryValues.unknown);
    });

    test('пропуск внутри недели остаётся пропуском (и выполнен)', () {
      final e = computeHabitEntries(weekly(), d(2026, 10, 1),
          [mark(2026, 10, 5, 2), mark(2026, 10, 8, 1)],
          now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 8)).value, EntryValues.skip);
      expect(e.entryAt(d(2026, 10, 8)).completed, isTrue);
      expect(e.entryAt(d(2026, 10, 11)).value, EntryValues.yesAuto);
    });

    test('наложение придвигается назад: ср 07 + пн 12 → 05..18 без дыр', () {
      final e = computeHabitEntries(weekly(), d(2026, 10, 1),
          [mark(2026, 10, 7, 2), mark(2026, 10, 12, 2)],
          now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 5)).value, EntryValues.yesAuto); // сдвиг
      expect(e.entryAt(d(2026, 10, 7)).value, EntryValues.yesManual);
      expect(e.entryAt(d(2026, 10, 11)).value, EntryValues.yesAuto);
      expect(e.entryAt(d(2026, 10, 12)).value, EntryValues.yesManual);
      expect(e.entryAt(d(2026, 10, 18)).value, EntryValues.yesAuto);
      expect(e.entryAt(d(2026, 10, 19)).value, EntryValues.unknown);
      for (var i = 5; i <= 18; i++) {
        expect(e.entryAt(d(2026, 10, i)).completed, isTrue,
            reason: '10.$i');
      }
    });

    test('«да» каждый понедельник — вся серия недель непрерывна', () {
      final e = computeHabitEntries(weekly(), d(2026, 10, 1),
          [mark(2026, 10, 5, 2), mark(2026, 10, 12, 2), mark(2026, 10, 19, 2)],
          now: d(2026, 10, 28));
      for (var i = 5; i <= 25; i++) {
        expect(e.entryAt(d(2026, 10, i)).completed, isTrue,
            reason: '10.$i');
      }
      expect(e.entryAt(d(2026, 10, 26)).completed, isFalse);
    });
  });

  group('3 раза в неделю', () {
    test('три «да» подряд — окно красит неделю', () {
      final e = computeHabitEntries(thrice(), d(2026, 10, 1),
          [mark(2026, 10, 5, 2), mark(2026, 10, 6, 2), mark(2026, 10, 7, 2)],
          now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 5)).value, EntryValues.yesManual);
      expect(e.entryAt(d(2026, 10, 7)).value, EntryValues.yesManual);
      expect(e.entryAt(d(2026, 10, 8)).value, EntryValues.yesAuto);
      expect(e.entryAt(d(2026, 10, 8)).completed, isTrue);
      expect(e.entryAt(d(2026, 10, 11)).value, EntryValues.yesAuto);
      expect(e.entryAt(d(2026, 10, 12)).value, EntryValues.unknown);
    });

    test('«да» реже тройки — интервалов нет, дни между неизвестны', () {
      final e = computeHabitEntries(thrice(), d(2026, 10, 1),
          [mark(2026, 10, 5, 2), mark(2026, 10, 6, 2), mark(2026, 10, 20, 2)],
          now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 5)).value, EntryValues.yesManual);
      expect(e.entryAt(d(2026, 10, 5)).completed, isTrue);
      expect(e.entryAt(d(2026, 10, 7)).value, EntryValues.unknown);
      expect(e.entryAt(d(2026, 10, 7)).completed, isFalse);
      expect(e.entryAt(d(2026, 10, 20)).value, EntryValues.yesManual);
    });
  });

  group('месячная (1/30): реальная длина месяца', () {
    test('интервал — 31 день октября', () {
      final e = computeHabitEntries(monthly(), d(2026, 10, 1),
          [mark(2026, 10, 5, 2)],
          now: d(2026, 11, 10));
      expect(e.entryAt(d(2026, 10, 5)).value, EntryValues.yesManual);
      expect(e.entryAt(d(2026, 11, 4)).value, EntryValues.yesAuto); // +30
      expect(e.entryAt(d(2026, 11, 5)).value, EntryValues.unknown);
    });

    test('«да» в последний день месяца — длина следующего месяца', () {
      final e = computeHabitEntries(monthly(), d(2026, 10, 1),
          [mark(2026, 10, 31, 2)],
          now: d(2026, 12, 5));
      expect(e.entryAt(d(2026, 11, 29)).value, EntryValues.yesAuto); // +29
      expect(e.entryAt(d(2026, 11, 30)).value, EntryValues.unknown);
    });
  });

  group('нормализация частоты', () {
    test('num = den → ежедневная', () {
      final cfg = const HabitConfig(
          type: HabitType.boolean, freqNum: 7, freqDen: 7);
      final e = computeHabitEntries(cfg, d(2026, 10, 1),
          [mark(2026, 10, 5, 2), mark(2026, 10, 7, 2)],
          now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 5)).value, EntryValues.yesManual);
      expect(e.entryAt(d(2026, 10, 6)).value, EntryValues.unknown);
      expect(e.entryAt(d(2026, 10, 7)).value, EntryValues.yesManual);
    });
  });

  group('числовая: completed по периоду', () {
    test('дневная: цель 2 л — 1,5 нет, 2 и 3 да', () {
      final e = computeHabitEntries(numDaily(), d(2026, 10, 1), [
        mark(2026, 10, 26, 1500),
        mark(2026, 10, 27, 2000),
        mark(2026, 10, 28, 3000),
      ], now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 26)).value, 1500);
      expect(e.entryAt(d(2026, 10, 26)).completed, isFalse);
      expect(e.entryAt(d(2026, 10, 27)).completed, isTrue);
      expect(e.entryAt(d(2026, 10, 28)).completed, isTrue);
    });

    test('дневная: день без отметки — не выполнен', () {
      final e = computeHabitEntries(numDaily(), d(2026, 10, 1),
          [mark(2026, 10, 27, 2000)],
          now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 26)).value, EntryValues.unknown);
      expect(e.entryAt(d(2026, 10, 26)).completed, isFalse);
      expect(e.entryAt(d(2026, 10, 28)).completed, isFalse);
    });

    test('недельная: сумма календарной недели (пн) ≥ 8 — вся неделя выполнена', () {
      final e = computeHabitEntries(numWeekly(), d(2026, 10, 1),
          [mark(2026, 10, 5, 3000), mark(2026, 10, 7, 5000)],
          now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 5)).value, 3000);
      expect(e.entryAt(d(2026, 10, 5)).completed, isTrue);
      expect(e.entryAt(d(2026, 10, 6)).value, EntryValues.unknown);
      expect(e.entryAt(d(2026, 10, 6)).completed, isTrue); // дни периода
      expect(e.entryAt(d(2026, 10, 11)).completed, isTrue);
      expect(e.entryAt(d(2026, 10, 12)).completed, isFalse); // след. неделя
      expect(e.entryAt(d(2026, 10, 4)).completed, isFalse); // прошлая неделя
    });

    test('недельная: сумма 7 из 8 — не выполнена', () {
      final e = computeHabitEntries(numWeekly(), d(2026, 10, 1),
          [mark(2026, 10, 7, 5000), mark(2026, 10, 8, 2000)],
          now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 6)).completed, isFalse);
      expect(e.entryAt(d(2026, 10, 7)).completed, isFalse);
    });

    test('пропуск снижает цель: 7 из 8 с одним пропуском — выполнено', () {
      final e = computeHabitEntries(numWeekly(), d(2026, 10, 1), [
        mark(2026, 10, 5, 1),
        mark(2026, 10, 7, 5000),
        mark(2026, 10, 8, 2000),
      ], now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 5)).value, EntryValues.skip);
      expect(e.entryAt(d(2026, 10, 6)).completed, isTrue); // 7 ≥ 8 − 8/7
    });

    test('месячная: календарный месяц, сентябрь не выполнен', () {
      final e = computeHabitEntries(numMonthly(), d(2026, 9, 20),
          [mark(2026, 10, 10, 25000), mark(2026, 10, 20, 15000)],
          now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 10)).value, 25000);
      expect(e.entryAt(d(2026, 10, 10)).completed, isTrue);
      expect(e.entryAt(d(2026, 10, 5)).completed, isTrue); // плотнённый день
      expect(e.entryAt(d(2026, 9, 25)).completed, isFalse);
    });

    test('без отметок — дни неизвестны и не выполнены', () {
      final e = computeHabitEntries(
          numDaily(), d(2026, 10, 1), const [],
          now: d(2026, 10, 28));
      expect(e.entryAt(d(2026, 10, 15)).value, EntryValues.unknown);
      expect(e.entryAt(d(2026, 10, 15)).completed, isFalse);
      expect(e.entryAt(d(2026, 10, 28)).completed, isFalse);
    });

    test('отметка раньше создания — входит и выполняет свой день', () {
      final e = computeHabitEntries(numDaily(), d(2026, 10, 10),
          [mark(2026, 10, 1, 2500)],
          now: d(2026, 10, 28));
      expect(e.anchor, d(2026, 10, 1));
      expect(e.entryAt(d(2026, 10, 1)).value, 2500);
      expect(e.entryAt(d(2026, 10, 1)).completed, isTrue);
      expect(e.entryAt(d(2026, 10, 2)).completed, isFalse);
    });
  });
}