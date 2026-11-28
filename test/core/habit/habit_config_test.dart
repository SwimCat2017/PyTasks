// Проверки привычек: кодек конфига, шаг формулы силы (computeScore),
// декодирование значений, heatmap. Сила, серии, интервалы — в
// habit_score_test.dart и habit_streaks_test.dart (новый слой Loop).

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/habit/habit_config.dart';

void main() {
  final created = DateTime(2025, 6, 1); // якорь heatmap/createdOrToday

  // Помощник: отметка за день месяца (DateTime не бывает const).
  HabitMark m(int day, int value, {int month = 6}) =>
      HabitMark(date: DateTime(2025, month, day), value: value);

  group('Кодек конфига', () {
    test('boolean туда-обратно', () {
      const c = HabitConfig(
        type: HabitType.boolean,
        freqNum: 5,
        freqDen: 7,
      );
      final back = habitConfigFromJson(habitConfigToJson(c));
      expect(back!.type, HabitType.boolean);
      expect(back.freqNum, 5);
      expect(back.freqDen, 7);
      expect(back.targetValue, 0);
      expect(back.targetEncoded, 5);
    });

    test('numeric с единицей туда-обратно', () {
      const c = HabitConfig(
        type: HabitType.numeric,
        freqNum: 1,
        freqDen: 1,
        targetValue: 15,
        unit: 'км',
      );
      final back = habitConfigFromJson(habitConfigToJson(c));
      expect(back!.type, HabitType.numeric);
      expect(back.targetValue, 15);
      expect(back.unit, 'км');
      expect(back.targetEncoded, 15000);
    });

    test('мусор → null', () {
      expect(habitConfigFromJson('{ерунда'), isNull);
      expect(habitConfigFromJson('[]'), isNull);
    });
  });

  group('Формула силы (computeScore)', () {
    test('мультипликатор ежедневной ≈ 0.948, шаг ≈ 0.052', () {
      final s1 = HabitConfig.computeScore(0, 1, 1);
      expect(s1, closeTo(0.0521, 0.001));
      var s = 0.0;
      for (var i = 0; i < 10; i++) {
        s = HabitConfig.computeScore(s, 1, 1);
      }
      expect(s, greaterThan(0.4));
      expect(s, lessThan(0.5));
    });
  });

  group('Декодирование значений', () {
    test('boolean', () {
      const c = HabitConfig(type: HabitType.boolean, freqNum: 1, freqDen: 1);
      expect(decodeValue(c, 2).isDone, isTrue);
      expect(decodeValue(c, 1).isSkip, isTrue);
      expect(decodeValue(c, 2).isSkip, isFalse);
    });

    test('numeric: 1500 → 1.5', () {
      const c = HabitConfig(
        type: HabitType.numeric,
        freqNum: 1,
        freqDen: 1,
        targetValue: 15,
      );
      expect(decodeValue(c, 1500).numericValue, 1.5);
      expect(decodeValue(c, 15000).isDone, isTrue);
      expect(decodeValue(c, 9000).isDone, isFalse);
    });
  });

  group('Статистика (фаза 2)', () {
    test('heatmap: каждый день жизни, пустые дни — 0', () {
      final data = heatmapData(
        created,
        [m(1, 2), m(3, 1)],
        now: DateTime(2025, 6, 5),
      );
      expect(data.length, 5); // 1..5 июня
      expect(data.first.day, DateTime(2025, 6, 1));
      expect(data.first.value, 2);
      expect(data[1].value, 0); // 2 июня — отметки нет
      expect(data[2].value, 1); // 3 июня — пропуск
      expect(data.last.day, DateTime(2025, 6, 5));
      expect(data.last.value, 0);
    });

    test('heatmap: дни после «сейчас» не входят', () {
      final data = heatmapData(
        created,
        [m(10, 2)], // отметка из будущего относительно «сейчас»
        now: DateTime(2025, 6, 5),
      );
      expect(data.length, 5);
      expect(data.any((e) => e.value == 2), isFalse);
    });

    test('createdOrToday: зажим в [создание, сегодня]', () {
      // Раньше создания → создание.
      expect(
        createdOrToday(created, DateTime(2025, 5, 20)),
        DateTime(2025, 6, 1),
      );
      // Позже сегодня → сегодня.
      expect(
        createdOrToday(created, DateTime(2025, 6, 15),
            now: DateTime(2025, 6, 10)),
        DateTime(2025, 6, 10),
      );
      // Внутри диапазона — как есть, время отбрасывается.
      expect(
        createdOrToday(created, DateTime(2025, 6, 5, 23, 59)),
        DateTime(2025, 6, 5),
      );
    });
  });
}