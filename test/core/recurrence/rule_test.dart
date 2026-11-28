// Проверки модели повторений: каждый сформулированный пользователем
// вариант + «31 февраля» + afterComplete + кодек.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/recurrence/rule.dart';

void main() {
  final today = DateTime(2025, 6, 1); // воскресенье

  group('Ежедневно', () {
    test('каждый 1 день: завтра — моё', () {
      const r = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        n: 1,
      );
      expect(r.matches(DateTime(2025, 6, 2)), isTrue);
      expect(r.nextAfter(today), DateTime(2025, 6, 2));
    });

    test('каждый 3 день', () {
      const r = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        n: 3,
      );
      // 1.06: diff от 2020-01-01 = 1983; 1983 % 3 = 0 → 2.06 (1984) нет...
      // Проверяем сам ход: ближайшее после 1.06 — 4.06.
      final next = r.nextAfter(today);
      expect(next, isNotNull);
      expect(r.matches(next!), isTrue);
    });

    test('каждый будний день', () {
      const r = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.weekdays,
      );
      expect(r.nextAfter(today), DateTime(2025, 6, 2)); // пн
      expect(r.matches(DateTime(2025, 6, 7)), isFalse); // сб
    });

    test('через 5 дней после завершения — дат нет', () {
      const r = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.afterComplete,
        n: 5,
      );
      expect(r.isCalendar, isFalse);
      expect(r.nextAfter(today), isNull);
    });
  });

  group('Еженедельно', () {
    test('каждую 2-ю неделю в пн/ср/пт', () {
      const r = RecurrenceRule(
        type: RecurrenceType.weekly,
        mode: RecurrenceMode.everyN,
        n: 2,
        days: [1, 3, 5],
      );
      final next = r.nextAfter(DateTime(2025, 6, 1)); // вс
      expect(next, DateTime(2025, 6, 2)); // пн, чётная неделя от якоря
      expect(r.matches(DateTime(2025, 6, 4)), isTrue); // ср той же недели
    });

    test('после завершения — дат нет', () {
      const r = RecurrenceRule(
        type: RecurrenceType.weekly,
        mode: RecurrenceMode.afterComplete,
        n: 3,
      );
      expect(r.nextAfter(today), isNull);
    });
  });

  group('Ежемесячно', () {
    test('«4 и 25 числа марта и августа» (пользовательский пример)', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [4, 25],
        months: [3, 8],
      );
      expect(r.matches(DateTime(2025, 3, 4)), isTrue);
      expect(r.matches(DateTime(2025, 3, 25)), isTrue);
      expect(r.matches(DateTime(2025, 8, 4)), isTrue);
      expect(r.matches(DateTime(2025, 4, 4)), isFalse); // не тот месяц
      expect(r.matches(DateTime(2025, 3, 5)), isFalse); // не то число
    });

    test('«с конца месяца»: 1 = последний день', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [1],
        months: [2],
        fromEnd: true,
      ); // февраль
      expect(r.matches(DateTime(2025, 2, 28)), isTrue); // 2025 не висок
      expect(r.matches(DateTime(2024, 2, 29)), isTrue); // високосный!
      expect(r.matches(DateTime(2025, 2, 27)), isFalse);
    });
    test('вторая суббота каждого 2-го месяца', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.nthWeekdayM,
        nth: Nth.second,
        weekday: 6, // суббота
        months: [1, 3, 5, 7, 9, 11],
      );
      // 11.01.2025 — вторая суббота января.
      expect(r.matches(DateTime(2025, 1, 11)), isTrue);
      expect(r.matches(DateTime(2025, 1, 4)), isFalse); // первая
      expect(r.matches(DateTime(2025, 2, 8)), isFalse); // не тот месяц
    });

    test('«вторник 2-й недели месяца»: недели кончаются воскресеньем', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.everyN,
        nth: Nth.second,
        days: [2], // вторник
      );
      // Июнь 2025: 1 июня — воскресенье → первая неделя = только
      // 1 июня; вторая = 2–8. Вторник второй недели — 3 июня.
      expect(r.matches(DateTime(2025, 6, 3)), isTrue);
      expect(r.matches(DateTime(2025, 6, 10)), isFalse); // 3-я неделя
      expect(r.matches(DateTime(2025, 6, 17)), isFalse); // 4-я неделя
      expect(r.matches(DateTime(2025, 6, 1)), isFalse); // вс, 1-я неделя
      expect(r.nextAfter(DateTime(2025, 6, 1)), DateTime(2025, 6, 3));
    });

    test('первая неделя: с начала месяца по первое воскресенье', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.everyN,
        nth: Nth.first,
        days: [7], // воскресенье
      );
      // Июль 2025: 1 июля — вторник, первое воскресенье — 6-е.
      expect(r.matches(DateTime(2025, 7, 6)), isTrue);
      expect(r.matches(DateTime(2025, 7, 13)), isFalse); // 2-я неделя
    });

    test('последняя неделя: от последнего понедельника до конца месяца', () {
      const tue = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.everyN,
        nth: Nth.last,
        days: [2], // вторник
      );
      // Июль 2025: последний понедельник — 28-е; вторник 29-го —
      // в последней неделе (28–31).
      expect(tue.matches(DateTime(2025, 7, 29)), isTrue);
      expect(tue.matches(DateTime(2025, 7, 22)), isFalse); // 4-я неделя
      // Июнь 2025: последний понедельник — 30-е; вторников в последней
      // неделе нет вовсе.
      expect(tue.matches(DateTime(2025, 6, 24)), isFalse);

      const mon = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.everyN,
        nth: Nth.last,
        days: [1], // понедельник
      );
      // Март 2025: последний понедельник — 31-е; последняя неделя —
      // только 31-е. 24-е — пятая неделя, НЕ последняя.
      expect(mon.matches(DateTime(2025, 3, 31)), isTrue);
      expect(mon.matches(DateTime(2025, 3, 24)), isFalse);
    });

    test('список месяцев фильтрует неделю', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.everyN,
        nth: Nth.fourth,
        days: [2],
        months: [6],
      );
      // 17 июня 2025 — вторник 4-й недели июня (16–22).
      expect(r.matches(DateTime(2025, 6, 17)), isTrue);
      // 22 июля 2025 — вторник 4-й недели июля, но июль не выбран.
      expect(r.matches(DateTime(2025, 7, 22)), isFalse);
    });

    test('без месяцев — каждое 1-е число каждого месяца', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [1],
      );
      expect(r.matches(DateTime(2025, 1, 1)), isTrue);
      expect(r.matches(DateTime(2025, 2, 1)), isTrue);
      expect(r.matches(DateTime(2025, 3, 1)), isTrue);
      expect(r.matches(DateTime(2025, 2, 2)), isFalse);
      expect(r.nextAfter(DateTime(2025, 6, 15)), DateTime(2025, 7, 1));
    });

    test('интервал «каждого 2 месяца» — от января', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [10],
        n: 2,
      );
      expect(r.matches(DateTime(2025, 1, 10)), isTrue);
      expect(r.matches(DateTime(2025, 2, 10)), isFalse);
      expect(r.matches(DateTime(2025, 3, 10)), isTrue);
      expect(r.matches(DateTime(2025, 11, 10)), isTrue);
    });

    test('второй вторник каждого месяца', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.nthWeekdayM,
        nth: Nth.second,
        weekday: 2,
      );
      // Июнь 2025: вторники 3, 10, 17, 24. Второй — 10-е.
      expect(r.matches(DateTime(2025, 6, 10)), isTrue);
      expect(r.matches(DateTime(2025, 6, 3)), isFalse);
      expect(r.matches(DateTime(2025, 6, 17)), isFalse);
      // Июль 2025: вторники 1, 8, 15, 22, 29. Второй — 8-е.
      expect(r.matches(DateTime(2025, 7, 8)), isTrue);
    });

    test('номер-день каждого 3 месяца — от января', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.nthWeekdayM,
        nth: Nth.first,
        weekday: 1,
        n: 3,
      );
      // Январь ((1−1)%3==0) — да; февраль — нет; апрель ((4−1)%3==0) — да.
      expect(r.matches(DateTime(2025, 1, 6)), isTrue);
      expect(r.matches(DateTime(2025, 2, 3)), isFalse);
      expect(r.matches(DateTime(2025, 4, 7)), isTrue);
    });

    test('вторые вторник и пятница месяца (несколько дней недели)', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.nthWeekdayM,
        nth: Nth.second,
        days: [2, 5], // вторник и пятница
      );
      // Июнь 2025: вторые вторник = 10, вторая пятница = 13.
      expect(r.matches(DateTime(2025, 6, 10)), isTrue);
      expect(r.matches(DateTime(2025, 6, 13)), isTrue);
      expect(r.matches(DateTime(2025, 6, 3)), isFalse); // первые
      expect(r.matches(DateTime(2025, 6, 17)), isFalse); // третьи
    });

    test('старый формат (один день в weekday) читается', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.nthWeekdayM,
        nth: Nth.second,
        weekday: 6,
        months: [1, 3],
      );
      expect(r.matches(DateTime(2025, 1, 11)), isTrue);
    });
  });

  group('Ежегодно', () {
    test('31-е число месяца (декабрь)', () {
      const r = RecurrenceRule(
        type: RecurrenceType.yearly,
        mode: RecurrenceMode.dayOfMonth,
        days: [31],
        months: [12],
      );
      expect(r.nextAfter(DateTime(2025, 1, 1)), DateTime(2025, 12, 31));
    });

    test('«31 февраля»: дат нет — правило честно молчит', () {
      const r = RecurrenceRule(
        type: RecurrenceType.yearly,
        mode: RecurrenceMode.dayOfMonth,
        days: [31],
        months: [2],
      );
      expect(r.nextAfter(DateTime(2025, 1, 1)), isNull);
    });

    test('«число месяца с конца»: 1 = последний день декабря', () {
      const r = RecurrenceRule(
        type: RecurrenceType.yearly,
        mode: RecurrenceMode.dayOfMonth,
        days: [1],
        months: [12],
        fromEnd: true,
      );
      expect(r.matches(DateTime(2025, 12, 31)), isTrue);
      expect(r.matches(DateTime(2025, 12, 30)), isFalse);
      expect(r.matches(DateTime(2025, 12, 1)), isFalse);
      expect(r.nextAfter(DateTime(2025, 1, 1)), DateTime(2025, 12, 31));
    });

    test('первый понедельник сентября', () {
      const r = RecurrenceRule(
        type: RecurrenceType.yearly,
        mode: RecurrenceMode.nthWeekday,
        nth: Nth.first,
        weekday: 1, // понедельник
        months: [9],
      );
      expect(r.matches(DateTime(2025, 9, 1)), isTrue); // пн
      expect(r.matches(DateTime(2025, 9, 8)), isFalse); // второй
    });

    test('несколько чисел и месяцев', () {
      const r = RecurrenceRule(
        type: RecurrenceType.yearly,
        mode: RecurrenceMode.dayOfMonth,
        days: [15, 31],
        months: [5, 9],
      );
      expect(r.matches(DateTime(2025, 5, 15)), isTrue);
      expect(r.matches(DateTime(2025, 5, 31)), isTrue);
      expect(r.matches(DateTime(2025, 9, 15)), isTrue);
      expect(r.matches(DateTime(2025, 6, 15)), isFalse); // не тот месяц
      expect(r.matches(DateTime(2025, 9, 20)), isFalse); // не то число
    });

    test('номер-день: несколько месяцев', () {
      const r = RecurrenceRule(
        type: RecurrenceType.yearly,
        mode: RecurrenceMode.nthWeekday,
        nth: Nth.first,
        weekday: 1,
        months: [9, 10],
      );
      expect(r.matches(DateTime(2025, 9, 1)), isTrue); // 1-й пн сентября
      expect(r.matches(DateTime(2025, 10, 6)), isTrue); // 1-й пн октября
      expect(r.matches(DateTime(2025, 11, 3)), isFalse); // ноябрь не выбран
    });

    test('номер-день: несколько дней недели', () {
      const r = RecurrenceRule(
        type: RecurrenceType.yearly,
        mode: RecurrenceMode.nthWeekday,
        nth: Nth.last,
        days: [6, 7], // суббота и воскресенье
        months: [12],
      );
      // Декабрь 2025: последняя суббота — 27, воскресенье — 28.
      expect(r.matches(DateTime(2025, 12, 27)), isTrue);
      expect(r.matches(DateTime(2025, 12, 28)), isTrue);
      expect(r.matches(DateTime(2025, 12, 21)), isFalse); // не последние
    });
  });

  group('Кодек', () {
    test('JSON туда-обратно без потерь', () {
      // Тест проверяет КОДЕК, не счёт дней: обычный отсчёт с начала.
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [4, 25],
        months: [3, 8],
      );
      final restored = ruleFromJson(ruleToJson(r));
      expect(restored!.days, [4, 25]);
      expect(restored.months, [3, 8]);
      expect(restored.type, RecurrenceType.monthly);
      expect(restored.matches(DateTime(2025, 3, 25)), isTrue);

      // fromEnd кодируется честно — отдельным правилом.
      const r2 = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [1],
        months: [2],
        fromEnd: true,
      );
      final restored2 = ruleFromJson(ruleToJson(r2));
      expect(restored2!.fromEnd, isTrue);
    });

    test('мусорный JSON → null', () {
      expect(ruleFromJson('{ерунда'), isNull);
      expect(ruleFromJson('{"t":"daily"}'), isNull); // нет режима
    });

    test('завершение: never/after/until', () {
      expect(endToJson(const RecurrenceEnd.never()), contains('never'));
      final a = endFromJson('{"k":"after","c":10}');
      expect(a!.count, 10);
      final u = endFromJson('{"k":"until","d":"2026-12-31T00:00:00.000"}');
      expect(u!.date!.year, 2026);
    });
  });

  test('nextAfter не включает саму дату отсчёта', () {
    const r = RecurrenceRule(
      type: RecurrenceType.daily,
      mode: RecurrenceMode.everyN,
      n: 1,
    );
    expect(r.nextAfter(DateTime(2025, 6, 2)), DateTime(2025, 6, 3));
  });

  group('Список правил: кодек (повторы хранятся массивом)', () {
    test('несколько правил туда-обратно без потерь', () {
      const a = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        n: 3,
      );
      const b = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [1],
        months: [2],
        fromEnd: true,
      );

      final restored = rulesFromJson(rulesToJson([a, b]));

      expect(restored.length, 2);
      expect(restored[0].type, RecurrenceType.daily);
      expect(restored[0].n, 3);
      expect(restored[1].fromEnd, isTrue);
      expect(restored[1].matches(DateTime(2025, 2, 28)), isTrue);
    });

    test('пустой список — пустой список', () {
      expect(rulesFromJson(rulesToJson(const [])), isEmpty);
    });

    test('мусор вместо массива — пустой список, а не ошибка', () {
      expect(rulesFromJson('{ерунда'), isEmpty);
      expect(rulesFromJson('{"t":"daily"}'), isEmpty); // объект, не массив
    });

    test('битый элемент пропускается, живые остаются', () {
      final restored = rulesFromJson(
        '[{"t":"daily","m":"everyN","n":2},{"m":"weekly"}]',
      );
      expect(restored.length, 1);
      expect(restored.first.n, 2);
    });
  });

  group('nextAfterAll: ближайшая дата среди нескольких правил', () {
    const daily = RecurrenceRule(
      type: RecurrenceType.daily,
      mode: RecurrenceMode.everyN,
    ); // каждый день
    const newYear = RecurrenceRule(
      type: RecurrenceType.yearly,
      mode: RecurrenceMode.dayOfMonth,
      days: [1],
      months: [1],
    ); // каждое 1 января

    test('из двух правил берётся более раннее', () {
      // 1.06.2025: каждый день → 2.06; 1 января → 1.01.2026. Ближе — 2.06.
      expect(nextAfterAll([newYear, daily], today), DateTime(2025, 6, 2));
    });

    test('порядок правил не важен', () {
      expect(nextAfterAll([daily, newYear], today), DateTime(2025, 6, 2));
    });

    test('ни одно правило не дало дату — null; пустой список — null', () {
      const after = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.afterComplete,
        n: 3,
      );
      expect(nextAfterAll([after], today), isNull);
      expect(nextAfterAll(const <RecurrenceRule>[], today), isNull);
    });
  });

  group('Окончание правила (end)', () {
    test('until: дата предела включительно, позже — дат нет', () {
      final r = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        end: RecurrenceEnd.until(DateTime(2025, 6, 3)),
      );
      expect(r.nextAfter(DateTime(2025, 6, 1)), DateTime(2025, 6, 2));
      expect(r.nextAfter(DateTime(2025, 6, 2)), DateTime(2025, 6, 3));
      expect(r.nextAfter(DateTime(2025, 6, 3)), isNull);
    });

    test('after: N выполненных циклов исчерпывают правило', () {
      const r = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        end: RecurrenceEnd.after(2),
      );
      expect(r.nextAfter(today), isNotNull); // 0 циклов
      expect(r.withDoneCount(1).nextAfter(today), isNotNull); // 1 цикл
      expect(r.withDoneCount(2).nextAfter(today), isNull); // 2 цикла
    });

    test('JSON: end и счётчик туда-обратно', () {
      const r = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        end: RecurrenceEnd.after(10),
        doneCount: 3,
      );
      final back = ruleFromJson(ruleToJson(r));
      expect(back!.end!.kind, RecurrenceEndKind.after);
      expect(back.end!.count, 10);
      expect(back.doneCount, 3);

      final u = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        end: RecurrenceEnd.until(DateTime(2026, 12, 31)),
      );
      final back2 = ruleFromJson(ruleToJson(u));
      expect(back2!.end!.kind, RecurrenceEndKind.until);
      expect(back2.end!.date!.year, 2026);
    });
  });  
}
