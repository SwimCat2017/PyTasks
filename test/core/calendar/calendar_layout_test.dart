// Проверки раскладки календаря:
//   • weekly: метки месяцев (первый видимый — с годом, январь — всегда,
//     месяц подписывается один раз), сдвиг в неделях;
//   • monthly: блоки «ММММ ГГГГ», 42 дня, дни другого месяца, сдвиг
//     в месяцах, переход через год.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/calendar/calendar_layout.dart';

void main() {
  group('Weekly: метки месяцев', () {
    test('первый видимый месяц — с годом, следующий — без', () {
      final weeks = weeklyWeeks(
        today: DateTime(2026, 4, 15),
        shift: 0,
        back: 2,
        forward: 0,
      );
      expect(weeks.length, 3);
      expect(weeks[0].monday, DateTime(2026, 3, 30));
      expect(weeks[0].monthLabel, 'мар 2026');
      expect(weeks[1].monday, DateTime(2026, 4, 6));
      expect(weeks[1].monthLabel, 'апр');
      expect(weeks[2].monthLabel, isNull); // апрель уже подписан
    });

    test('январь подписан с годом, даже если он не первый видимый', () {
      final weeks = weeklyWeeks(
        today: DateTime(2027, 2, 10),
        shift: 0,
        back: 3,
        forward: 0,
      );
      expect(weeks[0].monday, DateTime(2027, 1, 18));
      expect(weeks[0].monthLabel, 'янв 2027');
      expect(weeks[2].monday, DateTime(2027, 2, 1));
      expect(weeks[2].monthLabel, 'фев');
    });

    test('переход через год: декабрь с годом, январь со своим годом', () {
      final weeks = weeklyWeeks(
        today: DateTime(2026, 12, 30),
        shift: 0,
        back: 0,
        forward: 2,
      );
      expect(weeks[0].monday, DateTime(2026, 12, 28));
      expect(weeks[0].monthLabel, 'дек 2026');
      expect(weeks[1].monday, DateTime(2027, 1, 4));
      expect(weeks[1].monthLabel, 'янв 2027');
      expect(weeks[2].monthLabel, isNull);
    });

    test('месяц не подписывается дважды', () {
      final weeks = weeklyWeeks(
        today: DateTime(2026, 5, 13),
        shift: 0,
        back: 2,
        forward: 2,
      );
      final labels = weeks.map((w) => w.monthLabel).toList();
      expect(labels.where((l) => l != null).length, 2); // апрель и май
      expect(labels.first, 'апр 2026');
      expect(labels[1], 'май');
    });
  });

  group('Weekly: диапазон и сдвиг', () {
    test('без периодов — одна текущая неделя', () {
      final weeks = weeklyWeeks(
        today: DateTime(2026, 5, 13),
        shift: 0,
        back: 0,
        forward: 0,
      );
      expect(weeks.length, 1);
      expect(weeks.first.monday, DateTime(2026, 5, 11));
      expect(weeks.first.days.length, 7);
      expect(weeks.first.days.first, DateTime(2026, 5, 11));
      expect(weeks.first.days.last, DateTime(2026, 5, 17));
    });

    test('сдвиг — в неделях от текущей', () {
      final forward = weeklyWeeks(
        today: DateTime(2026, 5, 13),
        shift: 2,
        back: 0,
        forward: 0,
      );
      expect(forward.first.monday, DateTime(2026, 5, 25));

      final backward = weeklyWeeks(
        today: DateTime(2026, 5, 13),
        shift: -3,
        back: 0,
        forward: 0,
      );
      expect(backward.first.monday, DateTime(2026, 4, 20));
    });

    test('all 7 days lay under one week (никаких «дней другого месяца»)', () {
      final weeks = weeklyWeeks(
        today: DateTime(2026, 4, 1),
        shift: 0,
        back: 0,
        forward: 0,
      );
      // Понедельник 30 марта: 30, 31 марта и 1..5 апреля — одна неделя.
      expect(weeks.first.days, [
        DateTime(2026, 3, 30),
        DateTime(2026, 3, 31),
        DateTime(2026, 4, 1),
        DateTime(2026, 4, 2),
        DateTime(2026, 4, 3),
        DateTime(2026, 4, 4),
        DateTime(2026, 4, 5),
      ]);
      expect(weeks.first.monthLabel, 'мар 2026');
    });

    test('отрицательные периоды считаются нулём', () {
      final weeks = weeklyWeeks(
        today: DateTime(2026, 5, 13),
        shift: 0,
        back: -3,
        forward: -1,
      );
      expect(weeks.length, 1);
    });
  });

  group('Monthly: блоки месяцев', () {
    test('заголовок «ММММ ГГГГ» и 42 дня', () {
      final blocks = monthlyBlocks(
        today: DateTime(2026, 5, 13),
        shift: 0,
        back: 0,
        forward: 1,
      );
      expect(blocks.length, 2);
      expect(blocks[0].title, 'Май 2026');
      expect(blocks[1].title, 'Июнь 2026');
      expect(blocks[0].days.length, 42);
      expect(blocks[1].days.length, 42);
    });

    test('сетка начинается с понедельника недели, где 1-е число', () {
      final blocks = monthlyBlocks(
        today: DateTime(2026, 5, 13),
        shift: 0,
        back: 0,
        forward: 0,
      );
      final may = blocks.single;
      expect(may.days.first, DateTime(2026, 4, 27)); // понедельник
      expect(may.days[4], DateTime(2026, 5, 1)); // 1 мая — пятница
      expect(may.isInMonth(DateTime(2026, 5, 31)), isTrue);
      expect(may.isInMonth(DateTime(2026, 4, 27)), isFalse); // другой месяц
      expect(may.isInMonth(DateTime(2026, 6, 1)), isFalse);
    });

    test('июнь 2026 начинается с понедельника 1-го числа', () {
      final blocks = monthlyBlocks(
        today: DateTime(2026, 6, 10),
        shift: 0,
        back: 0,
        forward: 0,
      );
      expect(blocks.single.days.first, DateTime(2026, 6, 1));
      expect(blocks.single.days[29], DateTime(2026, 6, 30));
      expect(blocks.single.days[30], DateTime(2026, 7, 1));
    });

    test('сдвиг — в месяцах от текущего', () {
      final next = monthlyBlocks(
        today: DateTime(2026, 5, 13),
        shift: 1,
        back: 0,
        forward: 0,
      );
      expect(next.single.title, 'Июнь 2026');

      final prev = monthlyBlocks(
        today: DateTime(2026, 5, 13),
        shift: -2,
        back: 0,
        forward: 0,
      );
      expect(prev.single.title, 'Март 2026');
    });

    test('переход через границу года', () {
      final forward = monthlyBlocks(
        today: DateTime(2026, 12, 15),
        shift: 1,
        back: 0,
        forward: 0,
      );
      expect(forward.single.title, 'Январь 2027');

      final backward = monthlyBlocks(
        today: DateTime(2026, 1, 15),
        shift: 0,
        back: 1,
        forward: 0,
      );
      expect(backward.first.title, 'Декабрь 2025');
    });

    test('диапазон назад/вперёд', () {
      final blocks = monthlyBlocks(
        today: DateTime(2026, 5, 13),
        shift: 0,
        back: 1,
        forward: 2,
      );
      expect(
        blocks.map((b) => b.title).toList(),
        <String>['Апрель 2026', 'Май 2026', 'Июнь 2026', 'Июль 2026'],
      );
    });
  });

  group('Monthly: сколько месяцев влезает в ряд', () {
    const double minWidth = 190;
    const double gap = 24;

    int fit(double width) =>
        monthColumnsFit(width: width, minBlockWidth: minWidth, gap: gap);

    test('меньше одного не бывает', () {
      expect(fit(0), 1);
      expect(fit(50), 1);
      expect(fit(minWidth), 1);
      expect(fit(double.infinity), 1);
      expect(fit(double.negativeInfinity), 1);
    });

    test('зазор входит в ширину: два блока — ровно два', () {
      expect(fit(2 * minWidth + gap), 2);
      expect(fit(2 * minWidth + gap - 1), 1);
    });

    test('три блока: два зазора', () {
      expect(fit(3 * minWidth + 2 * gap), 3);
      expect(fit(3 * minWidth + 2 * gap - 1), 2);
    });

    test('широкий экран — несколько месяцев', () {
      // (1200 + 24) / (190 + 24) = 5.7
      expect(fit(1200), 5);
    });

    test('нулевая минимальная ширина не ломает формулу', () {
      expect(monthColumnsFit(width: 200, minBlockWidth: 0, gap: 0), 200);
    });
  });
}
