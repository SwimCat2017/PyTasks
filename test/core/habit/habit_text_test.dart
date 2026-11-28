// habit_text_test.dart — habitSummaryText: формат «голова · период»,
// склонения раз/день, дробные цели с запятой, краевые цели и единицы.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/habit/habit_config.dart';
import 'package:py_tasks2/core/habit/habit_text.dart';

HabitConfig boolCfg(int fn, int fd) => HabitConfig(
      type: HabitType.boolean,
      freqNum: fn,
      freqDen: fd,
    );

HabitConfig numCfg(
  int fd, {
  double target = 8,
  String unit = 'л',
}) =>
    HabitConfig(
      type: HabitType.numeric,
      freqNum: 1,
      freqDen: fd,
      targetValue: target,
      unit: unit,
    );

void main() {
  group('boolean', () {
    test('каждый день', () {
      expect(habitSummaryText(boolCfg(1, 1)), 'Да/Нет · каждый день');
    });

    test('раз в неделю', () {
      expect(habitSummaryText(boolCfg(1, 7)), 'Да/Нет · раз в неделю');
    });

    test('3 раза в неделю', () {
      expect(habitSummaryText(boolCfg(3, 7)), 'Да/Нет · 3 раза в неделю');
    });

    test('раз в месяц', () {
      expect(habitSummaryText(boolCfg(1, 30)), 'Да/Нет · раз в месяц');
    });

    test('10 раз в месяц', () {
      expect(habitSummaryText(boolCfg(10, 30)), 'Да/Нет · 10 раз в месяц');
    });

    test('свой вариант: 2 раза за 14 дней', () {
      expect(habitSummaryText(boolCfg(2, 14)), 'Да/Нет · 2 раза за 14 дней');
    });

    test('свой вариант: раз за 21 день', () {
      expect(habitSummaryText(boolCfg(1, 21)), 'Да/Нет · раз за 21 день');
    });

    test('свой вариант: 5 раз за 3 дня', () {
      expect(habitSummaryText(boolCfg(5, 3)), 'Да/Нет · 5 раз за 3 дня');
    });
  });

  group('numeric', () {
    test('каждый день', () {
      expect(habitSummaryText(numCfg(1)), '8 л · каждый день');
    });

    test('раз в неделю', () {
      expect(habitSummaryText(numCfg(7)), '8 л · раз в неделю');
    });

    test('раз в месяц', () {
      expect(habitSummaryText(numCfg(30)), '8 л · раз в месяц');
    });

    test('каждые 5 дней', () {
      expect(habitSummaryText(numCfg(5)), '8 л · каждые 5 дней');
    });

    test('дробная цель — с запятой', () {
      expect(
          habitSummaryText(numCfg(1, target: 2.5)), '2,5 л · каждый день');
    });

    test('цель 0 — прочерк, единица на месте', () {
      expect(habitSummaryText(numCfg(1, target: 0)), '— л · каждый день');
    });

    test('цель 0 и пустая единица — «ед.»', () {
      expect(
          habitSummaryText(numCfg(1, target: 0, unit: '')),
          '— ед. · каждый день');
    });

    test('пустая единица — «ед.»', () {
      expect(habitSummaryText(numCfg(1, unit: '')), '8 ед. · каждый день');
    });
  });

  group('склонения', () {
    test('11 раз за 11 дней — оба исключения', () {
      expect(
          habitSummaryText(boolCfg(11, 11)), 'Да/Нет · 11 раз за 11 дней');
    });

    test('21 раз в месяц', () {
      expect(habitSummaryText(boolCfg(21, 30)), 'Да/Нет · 21 раз в месяц');
    });

    test('22 раза в месяц', () {
      expect(habitSummaryText(boolCfg(22, 30)), 'Да/Нет · 22 раза в месяц');
    });

    test('25 раз в месяц', () {
      expect(habitSummaryText(boolCfg(25, 30)), 'Да/Нет · 25 раз в месяц');
    });

    test('каждые 21 день', () {
      expect(habitSummaryText(numCfg(21)), '8 л · каждые 21 день');
    });

    test('каждые 22 дня', () {
      expect(habitSummaryText(numCfg(22)), '8 л · каждые 22 дня');
    });
  });
}