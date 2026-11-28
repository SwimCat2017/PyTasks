// Проверки дат календаря: ключ дня 'ГГГГ-ММ-ДД', разбор, неделя с
// понедельника, сдвиг на дни, формат 'ДД.ММ.ГГГГ'.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/calendar/date_key.dart';

void main() {
  group('Ключ дня', () {
    test('собирается из даты без времени', () {
      expect(dateKeyOf(DateTime(2026, 4, 1, 23, 59)), '2026-04-01');
      expect(dateKeyOf(DateTime(2026, 1, 9)), '2026-01-09');
    });

    test('разбирается обратно', () {
      final d = dateOfKey('2026-04-01');
      expect(d, isNotNull);
      expect(d!.year, 2026);
      expect(d.month, 4);
      expect(d.day, 1);
    });

    test('мусор и несуществующая дата — null', () {
      expect(dateOfKey(null), isNull);
      expect(dateOfKey(''), isNull);
      expect(dateOfKey('2026-4-1'), isNull);
      expect(dateOfKey('2026-02-30'), isNull); // 30 февраля не бывает
      expect(dateOfKey('2026-13-01'), isNull);
      expect(dateOfKey('abcd-ef-gh'), isNull);
    });

    test('isRealDate: високосный год помнит 29 февраля', () {
      expect(isRealDate(2026, 2, 29), isFalse);
      expect(isRealDate(2028, 2, 29), isTrue);
      expect(isRealDate(2026, 4, 31), isFalse);
    });

    test('неделя с понедельника', () {
      // 2026-04-01 — среда; понедельник этой недели — 30 марта.
      expect(mondayOf(DateTime(2026, 4, 1)), DateTime(2026, 3, 30));
      // Понедельник остаётся собой.
      expect(mondayOf(DateTime(2026, 3, 30)), DateTime(2026, 3, 30));
      // Воскресенье — в ту же неделю, что и его понедельник.
      expect(mondayOf(DateTime(2026, 4, 5)), DateTime(2026, 3, 30));
    });

    test('addDays переходит через месяц и год', () {
      expect(addDays(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 1));
      expect(addDays(DateTime(2026, 12, 31), 1), DateTime(2027, 1, 1));
      expect(addDays(DateTime(2026, 3, 1), -1), DateTime(2026, 2, 28));
    });

    test('sameDay не сравнивает время', () {
      expect(
        sameDay(DateTime(2026, 5, 1, 0, 1), DateTime(2026, 5, 1, 23, 59)),
        isTrue,
      );
      expect(sameDay(DateTime(2026, 5, 1), DateTime(2026, 5, 2)), isFalse);
    });
  });

  group('Формат ДД.ММ.ГГГГ', () {
    test('дата → текст', () {
      expect(dateTextRu(DateTime(2026, 1, 9)), '09.01.2026');
      expect(dateTextRu(DateTime(2026, 12, 31)), '31.12.2026');
    });

    test('текст → ключ', () {
      expect(keyFromDateText('01.01.2026'), '2026-01-01');
      expect(keyFromDateText('31.12.2027'), '2027-12-31');
      expect(keyFromDateText('1.1.2026'), '2026-01-01');
    });

    test('текст → ключ: мусор и несуществующая дата — null', () {
      expect(keyFromDateText(''), isNull);
      expect(keyFromDateText('01.01'), isNull);
      expect(keyFromDateText('30.02.2026'), isNull);
      expect(keyFromDateText('01/01/2026'), isNull);
    });

    test('ключ → текст и обратно — без потерь', () {
      const key = '2026-05-13';
      final back = keyFromDateText(dateTextRuFromKey(key));
      expect(back, key);
    });
  });

  group('Названия месяцев', () {
    test('заголовок блока месяца — с большой буквы', () {
      expect(monthTitleRu(2026, 5), 'Май 2026');
      expect(monthTitleRu(2026, 1), 'Январь 2026');
      expect(monthTitleRu(2027, 12), 'Декабрь 2027');
    });

    test('списки названий полные', () {
      expect(monthShortRu.length, 12);
      expect(monthFullRu.length, 12);
      expect(weekdayShortRu.length, 7);
      expect(weekdayShortRu.first, 'пн');
      expect(weekdayShortRu.last, 'вс');
    });
  });
}
