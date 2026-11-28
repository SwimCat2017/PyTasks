// Проверки читаемого текста повторов: каждый режим, согласование
// рода («вторая суббота», «первое воскресенье»), русские формы чисел
// (2 дня, 5 дней, 11 дней, 21 день), недообъяснённые правила.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/recurrence/rule.dart';
import 'package:py_tasks2/core/recurrence/rule_text.dart';

void main() {
  group('Ежедневно', () {
    test('каждый день / каждый N-й день', () {
      const r1 = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
      );
      expect(ruleToText(r1), 'Каждый день');

      const r3 = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        n: 3,
      );
      expect(ruleToText(r3), 'Каждый 3-й день');

      const r21 = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        n: 21,
      );
      expect(ruleToText(r21), 'Каждый 21-й день');
    });

    test('будние дни', () {
      const r = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.weekdays,
      );
      expect(ruleToText(r), 'Каждый будний день (пн–пт)');
    });

    test('после завершения: формы слова «день»', () {
      String t(int n) => ruleToText(
        RecurrenceRule(
          type: RecurrenceType.daily,
          mode: RecurrenceMode.afterComplete,
          n: n,
        ),
      );
      expect(t(1), 'Вернуть через 1 день после завершения');
      expect(t(2), 'Вернуть через 2 дня после завершения');
      expect(t(5), 'Вернуть через 5 дней после завершения');
      expect(t(11), 'Вернуть через 11 дней после завершения');
      expect(t(21), 'Вернуть через 21 день после завершения');
    });
  });

  group('Еженедельно', () {
    test('дни недели через запятую с «и»', () {
      const r = RecurrenceRule(
        type: RecurrenceType.weekly,
        mode: RecurrenceMode.everyN,
        days: [1, 3, 5],
      );
      expect(ruleToText(r), 'Каждую неделю в пн, ср и пт');
    });

    test('каждую N-ю неделю', () {
      const r = RecurrenceRule(
        type: RecurrenceType.weekly,
        mode: RecurrenceMode.everyN,
        n: 2,
        days: [6, 7],
      );
      expect(ruleToText(r), 'Каждую 2-ю неделю в сб и вс');
    });

    test('все семь дней — «в любой день»', () {
      const r = RecurrenceRule(
        type: RecurrenceType.weekly,
        mode: RecurrenceMode.everyN,
        days: [1, 2, 3, 4, 5, 6, 7],
      );
      expect(ruleToText(r), 'Каждую неделю в любой день');
    });

    test('после завершения: формы слова «неделя»', () {
      String t(int n) => ruleToText(
        RecurrenceRule(
          type: RecurrenceType.weekly,
          mode: RecurrenceMode.afterComplete,
          n: n,
        ),
      );
      expect(t(1), 'Вернуть через 1 неделю после завершения');
      expect(t(2), 'Вернуть через 2 недели после завершения');
      expect(t(5), 'Вернуть через 5 недель после завершения');
    });
  });

  group('Ежемесячно', () {
    test('«4 и 25 числа марта и августа» — пример пользователя', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [25, 4], // порядок в JSON может быть любым
        months: [8, 3],
      );
      expect(ruleToText(r), '4 и 25 числа марта и августа');
    });

    test('одно число', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [1],
        months: [2],
      );
      expect(ruleToText(r), '1 числа февраля');
    });

    test('с конца: последний день', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [1],
        months: [2],
        fromEnd: true,
      );
      expect(ruleToText(r), 'В последний день февраля');
    });

    test('с конца: «N-й день с конца»', () {
      const r2 = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [2],
        months: [3],
        fromEnd: true,
      );
      expect(ruleToText(r2), '2-й день с конца марта');

      const r3 = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [3],
        months: [3, 8],
        fromEnd: true,
      );
      expect(ruleToText(r3), '3-й день с конца марта и августа');

      const r6 = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [6],
        months: [1],
        fromEnd: true,
      );
      expect(ruleToText(r6), '6-й день с конца января');
    });

    test('согласование рода: суббота/воскресенье/понедельник', () {
      const sat = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.nthWeekdayM,
        nth: Nth.second,
        weekday: 6,
        months: [1, 3],
      );
      expect(ruleToText(sat), 'Вторая суббота января и марта');

      const sun = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.nthWeekdayM,
        nth: Nth.first,
        weekday: 7,
        months: [9],
      );
      expect(ruleToText(sun), 'Первое воскресенье сентября');

      const mon = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.nthWeekdayM,
        nth: Nth.last,
        weekday: 1,
        months: [12],
      );
      expect(ruleToText(mon), 'Последний понедельник декабря');
    });

    test('все 12 месяцев — «каждого месяца»', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.nthWeekdayM,
        nth: Nth.third,
        weekday: 3,
        months: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
      );
      expect(ruleToText(r), 'Третья среда каждого месяца');
    });

    test('каждого 2 месяца (интервал)', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [1],
        n: 2,
      );
      expect(ruleToText(r), '1 числа каждого 2 месяца');
    });

    test('второй вторник каждого месяца (без списка месяцев)', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.nthWeekdayM,
        nth: Nth.second,
        weekday: 2,
      );
      expect(ruleToText(r), 'Второй вторник каждого месяца');
    });

    test('первая пятница каждого 3 месяца', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.nthWeekdayM,
        nth: Nth.first,
        weekday: 5,
        n: 3,
      );
      expect(ruleToText(r), 'Первая пятница каждого 3 месяца');
    });

    test('ежемесячно после завершения', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.afterComplete,
        n: 3,
      );
      expect(ruleToText(r), 'Вернуть через 3 месяца после завершения');
    });

    test('несколько дней недели: порядковый у каждого', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.nthWeekdayM,
        nth: Nth.second,
        days: [5, 2], // порядок в JSON любой
      );
      expect(ruleToText(r), 'Второй вторник и вторая пятница каждого месяца');
    });
  });

  group('Ежемесячно: неделя месяца (everyN)', () {
    test('второй недели, каждый месяц', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.everyN,
        nth: Nth.second,
        days: [2],
      );
      expect(ruleToText(r), 'Вт второй недели каждого месяца');
    });

    test('последней недели, с днями и месяцами', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.everyN,
        nth: Nth.last,
        days: [1, 3],
        months: [3, 8],
      );
      expect(ruleToText(r), 'Пн и ср последней недели марта и августа');
    });

    test('первой недели', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.everyN,
        nth: Nth.first,
        days: [7],
      );
      expect(ruleToText(r), 'Вс первой недели каждого месяца');
    });

    test('без номера недели — подпись типа', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.everyN,
        days: [2],
      );
      expect(ruleToText(r), 'Ежемесячно');
    });

    test('без дней недели — подпись типа', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.everyN,
        nth: Nth.second,
      );
      expect(ruleToText(r), 'Ежемесячно');
    });
  });

  group('Ежегодно', () {
    test('число месяца', () {
      const r = RecurrenceRule(
        type: RecurrenceType.yearly,
        mode: RecurrenceMode.dayOfMonth,
        days: [31],
        months: [12],
      );
      expect(ruleToText(r), 'Каждый год 31 декабря');
    });

    test('число месяца с конца', () {
      const r = RecurrenceRule(
        type: RecurrenceType.yearly,
        mode: RecurrenceMode.dayOfMonth,
        days: [1],
        months: [12],
        fromEnd: true,
      );
      expect(ruleToText(r), 'Каждый год в последний день декабря');
    });

    test('номер-день месяца', () {
      const r = RecurrenceRule(
        type: RecurrenceType.yearly,
        mode: RecurrenceMode.nthWeekday,
        nth: Nth.first,
        weekday: 1,
        months: [9],
      );
      expect(ruleToText(r), 'Первый понедельник сентября');
    });

    test('после завершения: формы слова «год»', () {
      String t(int n) => ruleToText(
        RecurrenceRule(
          type: RecurrenceType.yearly,
          mode: RecurrenceMode.afterComplete,
          n: n,
        ),
      );
      expect(t(1), 'Вернуть через 1 год после завершения');
      expect(t(2), 'Вернуть через 2 года после завершения');
      expect(t(5), 'Вернуть через 5 лет после завершения');
      expect(t(12), 'Вернуть через 12 лет после завершения');
    });

    test('несколько чисел и месяцев', () {
      const r = RecurrenceRule(
        type: RecurrenceType.yearly,
        mode: RecurrenceMode.dayOfMonth,
        days: [15, 31],
        months: [5, 9],
      );
      expect(ruleToText(r), 'Каждый год 15 и 31 мая и сентября');
    });

    test('номер-день: несколько месяцев', () {
      const r = RecurrenceRule(
        type: RecurrenceType.yearly,
        mode: RecurrenceMode.nthWeekday,
        nth: Nth.first,
        weekday: 1,
        months: [9, 10],
      );
      expect(ruleToText(r), 'Первый понедельник сентября и октября');
    });

    test('несколько дней недели', () {
      const r = RecurrenceRule(
        type: RecurrenceType.yearly,
        mode: RecurrenceMode.nthWeekday,
        nth: Nth.last,
        days: [6, 7],
        months: [12],
      );
      expect(
        ruleToText(r),
        'Последняя суббота и последнее воскресенье декабря',
      );
    });
  });

  group('Недообъяснённые и мусорные правила — подпись типа, без ошибок', () {
    test('еженедельно без дней', () {
      const r = RecurrenceRule(
        type: RecurrenceType.weekly,
        mode: RecurrenceMode.everyN,
      );
      expect(ruleToText(r), 'Еженедельно');
    });

    test('ежемесячно без месяцев — «каждого месяца»', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [4],
      );
      expect(ruleToText(r), '4 числа каждого месяца');
    });

    test('nth-режим без номера и дня недели', () {
      const r = RecurrenceRule(
        type: RecurrenceType.yearly,
        mode: RecurrenceMode.nthWeekday,
        months: [5],
      );
      expect(ruleToText(r), 'Ежегодно');
    });

    test('мусорные месяцы из JSON не роняют текст', () {
      const r = RecurrenceRule(
        type: RecurrenceType.monthly,
        mode: RecurrenceMode.dayNofM,
        days: [4],
        months: [99],
      );
      expect(ruleToText(r), 'Ежемесячно');
    });
  });

  group('Окончание в тексте', () {
    test('всего N раз (формы слова «раз»)', () {
      const r1 = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        end: RecurrenceEnd.after(1),
      );
      expect(ruleToText(r1), 'Каждый день, всего 1 раз');

      const r2 = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        end: RecurrenceEnd.after(2),
      );
      expect(ruleToText(r2), 'Каждый день, всего 2 раза');

      const r10 = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        end: RecurrenceEnd.after(10),
      );
      expect(ruleToText(r10), 'Каждый день, всего 10 раз');
    });

    test('до даты', () {
      final r = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        end: RecurrenceEnd.until(DateTime(2026, 12, 31)),
      );
      expect(ruleToText(r), 'Каждый день, до 31 декабря 2026');
    });

    test('к недообъяснённому правилу окончание не добавляется', () {
      const r = RecurrenceRule(
        type: RecurrenceType.weekly,
        mode: RecurrenceMode.everyN, // без дней
        end: RecurrenceEnd.after(5),
      );
      expect(ruleToText(r), 'Еженедельно');
    });


    test('прогресс серии: (выполнено N) — формы слова «раз»', () {
      const r1 = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        end: RecurrenceEnd.after(6),
        doneCount: 1,
      );
      expect(ruleToText(r1), 'Каждый день, всего 6 раз (выполнено 1 раз)');

      const r3 = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        end: RecurrenceEnd.after(6),
        doneCount: 3,
      );
      expect(ruleToText(r3), 'Каждый день, всего 6 раз (выполнено 3 раза)');

      const r6 = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        end: RecurrenceEnd.after(6),
        doneCount: 6,
      );
      expect(ruleToText(r6), 'Каждый день, всего 6 раз (выполнено 6 раз)');
    });

    test('без предела «после N раз» счётчик в тексте не показывается', () {
      const r = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        doneCount: 5,
      );
      expect(ruleToText(r), 'Каждый день');

      final u = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        end: RecurrenceEnd.until(DateTime(2026, 12, 31)),
        doneCount: 5,
      );
      expect(ruleToText(u), 'Каждый день, до 31 декабря 2026');
    });

    
  });  
}
