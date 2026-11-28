// Проверки фильтра списка обзоров: правило дат (кратности неделя/месяц/
// год, диапазоны «дней до/после», оба направления от сегодня) и разбор
// строки настроек settings.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/review/review_filter.dart';

void main() {
  // Суббота 28.11.2026 — день отсчёта кратностей во всех проверках.
  final today = DateTime(2026, 11, 28);

  ReviewFilter filter({
    bool enabled = true,
    Set<String> types = const <String>{},
    bool week = false,
    bool month = false,
    bool year = false,
    int daysBefore = 0,
    int daysAfter = 0,
  }) {
    return ReviewFilter(
      enabled: enabled,
      typeUuids: types,
      week: week,
      month: month,
      year: year,
      daysBefore: daysBefore,
      daysAfter: daysAfter,
    );
  }

  bool matches(DateTime date, ReviewFilter f, {DateTime? baseDay}) {
    return reviewDateMatchesFilter(
      date: date,
      today: baseDay ?? today,
      filter: f,
    );
  }

  group('Выключенный фильтр', () {
    test('пропускает любую дату', () {
      expect(
        matches(DateTime(2026, 11, 27), filter(enabled: false, week: true)),
        isTrue,
      );
      expect(matches(DateTime(1999, 1, 1), const ReviewFilter()), isTrue);
    });
  });

  group('Кратность неделям', () {
    test('каждые 7 дней — и в прошлое, и в будущее', () {
      final f = filter(week: true);
      expect(matches(DateTime(2026, 11, 21), f), isTrue); // −7
      expect(matches(DateTime(2026, 11, 14), f), isTrue); // −14
      expect(matches(DateTime(2026, 12, 5), f), isTrue); // +7
      expect(matches(DateTime(2026, 11, 28), f), isTrue); // сегодня
      expect(matches(DateTime(2026, 11, 27), f), isFalse);
      expect(matches(DateTime(2026, 11, 22), f), isFalse);
    });

    test('время суток не учитывается', () {
      final f = filter(week: true);
      expect(matches(DateTime(2026, 11, 21, 23, 59), f), isTrue);
    });

    test('дни до/после расширяют диапазон вокруг найденной даты', () {
      final f = filter(week: true, daysBefore: 2, daysAfter: 1);
      expect(matches(DateTime(2026, 11, 19), f), isTrue); // 21 − 2
      expect(matches(DateTime(2026, 11, 20), f), isTrue); // 21 − 1
      expect(matches(DateTime(2026, 11, 22), f), isTrue); // 21 + 1
      expect(matches(DateTime(2026, 11, 23), f), isFalse); // вне диапазонов
      expect(matches(DateTime(2026, 11, 26), f), isTrue); // 28 − 2
      expect(matches(DateTime(2026, 11, 25), f), isFalse); // 28 − 3
    });

    test('отрицательные дни считаются нулём', () {
      final f = filter(week: true, daysBefore: -5, daysAfter: -2);
      expect(matches(DateTime(2026, 11, 21), f), isTrue);
      expect(matches(DateTime(2026, 11, 27), f), isFalse);
    });
  });

  group('Кратность месяцу', () {
    test('то же число месяца, короткий месяц — его последний день', () {
      final f = filter(month: true);
      final lastDayOfJanuary = DateTime(2026, 1, 31);
      expect(
        matches(DateTime(2026, 2, 28), f, baseDay: lastDayOfJanuary),
        isTrue,
      );
      expect(
        matches(DateTime(2026, 2, 27), f, baseDay: lastDayOfJanuary),
        isFalse,
      );
      expect(
        matches(DateTime(2025, 12, 31), f, baseDay: lastDayOfJanuary),
        isTrue,
      );
      expect(
        matches(DateTime(2026, 3, 31), f, baseDay: lastDayOfJanuary),
        isTrue,
      );
      expect(
        matches(DateTime(2026, 4, 30), f, baseDay: lastDayOfJanuary),
        isTrue,
      );
      expect(
        matches(DateTime(2026, 1, 31), f, baseDay: lastDayOfJanuary),
        isTrue,
      );
    });

    test('дни до/после вокруг месячной даты', () {
      final base = DateTime(2026, 1, 15);
      final f = filter(month: true, daysBefore: 2, daysAfter: 2);
      expect(matches(DateTime(2026, 2, 13), f, baseDay: base), isTrue);
      expect(matches(DateTime(2026, 2, 17), f, baseDay: base), isTrue);
      expect(matches(DateTime(2026, 2, 12), f, baseDay: base), isFalse);
      expect(matches(DateTime(2025, 12, 16), f, baseDay: base), isTrue);
      expect(matches(DateTime(2025, 12, 12), f, baseDay: base), isFalse);
    });
  });

  group('Кратность году', () {
    test('то же число и месяц, в прошлое и в будущее', () {
      final f = filter(year: true);
      expect(matches(DateTime(2026, 11, 28), f), isTrue);
      expect(matches(DateTime(2025, 11, 28), f), isTrue);
      expect(matches(DateTime(2024, 11, 28), f), isTrue);
      expect(matches(DateTime(2027, 11, 28), f), isTrue);
      expect(matches(DateTime(2026, 11, 27), f), isFalse);
      expect(matches(DateTime(2025, 11, 21), f), isFalse);
    });

    test('29 февраля в невисокосный год — 28-е', () {
      final leapDay = DateTime(2028, 2, 29);
      final f = filter(year: true);
      expect(matches(DateTime(2027, 2, 28), f, baseDay: leapDay), isTrue);
      expect(matches(DateTime(2027, 3, 1), f, baseDay: leapDay), isFalse);
      expect(matches(DateTime(2024, 2, 29), f, baseDay: leapDay), isTrue);
    });
  });

  group('Несколько правил и без периодов', () {
    test('правила объединяются', () {
      final f = filter(week: true, year: true);
      expect(matches(DateTime(2026, 11, 21), f), isTrue); // неделя
      expect(matches(DateTime(2025, 11, 28), f), isTrue); // год
      expect(matches(DateTime(2025, 11, 21), f), isFalse); // ни то, ни то
    });

    test('ни один период не отмечен — дата подходит (фильтр по типам)', () {
      final f = filter();
      expect(matches(DateTime(2026, 1, 1), f), isTrue);
      expect(matches(DateTime(1999, 12, 31), f), isTrue);
    });
  });

  group('Строка настроек', () {
    test('сохраняется и читается обратно', () {
      final f = ReviewFilter(
        enabled: true,
        typeUuids: const {'b', 'a'},
      );
      final raw = f.toJsonString();
      final read = ReviewFilter.fromJsonString(raw)!;
      expect(read.enabled, isTrue);
      expect(read.typeUuids, {'a', 'b'});
      expect(raw.contains('"types":["a","b"]'), isTrue); // типы отсортированы
    });

    test('нет строки и мусор — null', () {
      expect(ReviewFilter.fromJsonString(null), isNull);
      expect(ReviewFilter.fromJsonString('  '), isNull);
      expect(ReviewFilter.fromJsonString('не json'), isNull);
      expect(ReviewFilter.fromJsonString('[1,2]'), isNull);
    });

    test('пропущенные поля — значения по умолчанию', () {
      final read = ReviewFilter.fromJsonString('{}')!;
      expect(read.enabled, isFalse);
      expect(read.typeUuids, isEmpty);
      expect(read.week, isFalse);
      expect(read.month, isFalse);
      expect(read.year, isFalse);
      expect(read.daysBefore, 0);
      expect(read.daysAfter, 0);
      // Галочка «По сроку «Прогноз»» появилась позже — по умолчанию
      // включена, в том числе в старой записи без поля.
      expect(read.forecast, isTrue);
    });

    test('галочка «По сроку «Прогноз»» сохраняется', () {
      const f = ReviewFilter(forecast: false);
      final read = ReviewFilter.fromJsonString(f.toJsonString())!;
      expect(read.forecast, isFalse);
      expect(f.copyWith().forecast, isFalse);
      expect(f.copyWith(forecast: true).forecast, isTrue);
    });

    test('неверный тип галочки — включена', () {
      expect(
        ReviewFilter.fromJsonString('{"forecast":"нет"}')!.forecast,
        isTrue,
      );
      expect(ReviewFilter.fromJsonString('{"forecast":null}')!.forecast, isTrue);
    });

    test('дни ограничены пределами, мусор в типах пропускается', () {
      final read = ReviewFilter.fromJsonString(
        '{"daysBefore":-3,"daysAfter":999999,"types":["a",5,"",null]}',
      )!;
      expect(read.daysBefore, 0);
      expect(read.daysAfter, reviewFilterMaxDays);
      expect(read.typeUuids, {'a'});
    });

    test('неверный тип поля не роняет разбор', () {
      final read = ReviewFilter.fromJsonString(
        '{"enabled":"да","week":1,"month":null,"daysBefore":"много"}',
      )!;
      expect(read.enabled, isFalse);
      expect(read.week, isFalse);
      expect(read.month, isFalse);
      expect(read.daysBefore, 0);
    });
  });
}
