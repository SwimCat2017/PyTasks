// Проверки парсера импорта слоя и экспорта: формат 'ДД.ММ.ГГГГ [название]',
// опциональное название, пробелы, дубли дат, ошибки с номерами строк,
// быстрые выходные.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/calendar/import_parser.dart';

void main() {
  group('Разбор строк', () {
    test('дата без названия', () {
      final r = parseCalendarImport('01.01.2026');
      expect(r.entries.length, 1);
      expect(r.entries.first.date, '2026-01-01');
      expect(r.entries.first.title, isNull);
      expect(r.errors, isEmpty);
    });

    test('дата с названием', () {
      final r = parseCalendarImport('01.01.2026 Новый год');
      expect(r.entries.first.title, 'Новый год');
    });

    test('несколько пробелов и табуляция между датой и названием', () {
      final r = parseCalendarImport('01.01.2026     Новый год');
      expect(r.entries.first.title, 'Новый год');
      expect(r.errors, isEmpty);
    });

    test('название с пробелами сохраняется целиком', () {
      final r = parseCalendarImport('08.03.2026 Международный женский день');
      expect(r.entries.first.title, 'Международный женский день');
    });

    test('пробелы по краям строки игнорируются', () {
      final r = parseCalendarImport('   01.01.2026   Новый год   ');
      expect(r.entries.length, 1);
      expect(r.entries.first.date, '2026-01-01');
      expect(r.entries.first.title, 'Новый год');
    });

    test('дубли дат — не ошибка: это отдельные записи', () {
      final r = parseCalendarImport(
        '01.01.2026 Новый год\n'
        '01.01.2026 День отдыха',
      );
      expect(r.errors, isEmpty);
      expect(r.entries.length, 2);
      expect(r.entries[0].title, 'Новый год');
      expect(r.entries[1].title, 'День отдыха');
    });

    test('полностью одинаковые строки тоже две записи', () {
      final r = parseCalendarImport('01.01.2026 Праздник\n'
          '01.01.2026 Праздник');
      expect(r.entries.length, 2);
      expect(r.errors, isEmpty);
    });

    test('пустые строки и переводы строк разных видов пропускаются', () {
      final r = parseCalendarImport(
        '\r\n01.01.2026 Новый год\r\n\r\n07.01.2026 Рождество\r\n',
      );
      expect(r.entries.length, 2);
      expect(r.errors, isEmpty);
    });

    test('пустой текст — ни записей, ни ошибок', () {
      final r = parseCalendarImport('');
      expect(r.entries, isEmpty);
      expect(r.errors, isEmpty);
    });
  });

  group('Ошибки', () {
    test('неверный формат даты', () {
      final r = parseCalendarImport('1.1.2026 Новый год');
      expect(r.entries, isEmpty);
      expect(r.errors.length, 1);
      expect(r.errors.first.reason, importReasonBadFormat);
      expect(r.errors.first.line, 1);
    });

    test('несуществующая дата', () {
      final r = parseCalendarImport('30.02.2026 Не бывает');
      expect(r.entries, isEmpty);
      expect(r.errors.first.reason, importReasonBadDate);
    });

    test('мусор в начале строки', () {
      final r = parseCalendarImport('Праздники: 01.01.2026 Новый год');
      expect(r.errors.first.reason, importReasonGarbage);
    });

    test('дата слиплась с названием — неверный формат', () {
      final r = parseCalendarImport('01.01.2026Новый год');
      expect(r.errors.first.reason, importReasonBadFormat);
    });

    test('номер строки считается по исходному тексту (с пустыми)', () {
      final r = parseCalendarImport(
        '01.01.2026 Новый год\n' // 1 — ок
        '\n' // 2 — пусто
        'битая строка\n' // 3 — ошибка
        '07.01.2026 Рождество', // 4 — ок
      );
      expect(r.entries.length, 2);
      expect(r.errors.length, 1);
      expect(r.errors.first.line, 3);
    });

    test('ошибки и записи собираются вместе', () {
      final r = parseCalendarImport(
        '01.01.2026\n'
        '32.01.2026 Мусор\n'
        'x\n'
        '02.01.2026\n',
      );
      expect(r.entries.length, 2);
      expect(r.errors.length, 2);
    });
  });

  group('Диапазон загрузки', () {
    test('дата вне диапазона — ошибка, в записи не попадает', () {
      final r = parseCalendarImport(
        '01.01.2026 Новый год\n'
        '05.03.2027 Не из диапазона',
        from: '2026-01-01',
        to: '2026-12-01',
      );
      expect(r.entries.length, 1);
      expect(r.entries.first.date, '2026-01-01');
      expect(r.errors.length, 1);
      expect(r.errors.first.line, 2);
      expect(r.errors.first.reason, importReasonOutOfRange);
      expect(r.hasErrors, isTrue);
    });

    test('границы диапазона включительно', () {
      final r = parseCalendarImport(
        '01.01.2026 начало\n'
        '01.12.2026 конец\n'
        '31.12.2025 до\n'
        '02.12.2026 после',
        from: '2026-01-01',
        to: '2026-12-01',
      );
      expect(
        r.entries.map((e) => e.date).toList(),
        <String>['2026-01-01', '2026-12-01'],
      );
      expect(r.errors.length, 2);
      expect(r.errors[0].line, 3);
      expect(r.errors[1].line, 4);
    });

    test('без диапазона проверки нет — поведение прежнее', () {
      final r = parseCalendarImport('05.03.2027 Просто дата');
      expect(r.entries.length, 1);
      expect(r.errors, isEmpty);
    });

    test('неверный диапазон (одна граница) не проверяется', () {
      final r = parseCalendarImport(
        '05.03.2027 Просто дата',
        from: '2026-01-01',
      );
      expect(r.errors, isEmpty);
      expect(r.entries.length, 1);
    });

    test('ошибка формата и ошибка диапазона вместе', () {
      final r = parseCalendarImport(
        '31.02.2026 Нет такой даты\n'
        '05.03.2027 Не из диапазона\n'
        '02.02.2026 Нормальная',
        from: '2026-01-01',
        to: '2026-12-01',
      );
      expect(r.errors.length, 2);
      expect(r.errors[0].reason, importReasonBadDate);
      expect(r.errors[1].reason, importReasonOutOfRange);
      expect(r.entries.length, 1);
      expect(r.entries.first.date, '2026-02-02');
    });
  });

  group('Экспорт', () {
    test('формат как у импорта: дата и название', () {
      final text = exportCalendarText([
        (date: '2026-01-01', title: 'Новый год'),
        (date: '2026-01-02', title: null),
      ]);
      expect(text, '01.01.2026 Новый год\n02.01.2026');
    });

    test('записи идут по датам', () {
      final text = exportCalendarText([
        (date: '2026-05-01', title: 'Б'),
        (date: '2026-01-01', title: 'А'),
      ]);
      expect(text, '01.01.2026 А\n01.05.2026 Б');
    });

    test('пустой список — пустой текст', () {
      expect(exportCalendarText(const []), '');
    });

    test('экспорт → импорт возвращает те же записи', () {
      final source = <CalendarEntry>[
        (date: '2026-01-01', title: 'Новый год'),
        (date: '2026-01-01', title: null),
        (date: '2026-03-08', title: 'Женский день'),
      ];
      final parsed = parseCalendarImport(exportCalendarText(source));
      expect(parsed.errors, isEmpty);
      expect(parsed.entries, source);
    });
  });

  group('Быстрое действие «все субботы и воскресенья»', () {
    test('берёт только сб и вс, обе границы включены', () {
      // 2026-01-01 — четверг, 2026-01-11 — воскресенье.
      final entries = weekendEntries(from: '2026-01-01', to: '2026-01-11');
      expect(entries, isNotEmpty);
      for (final e in entries) {
        final day = DateTime.parse(e.date);
        expect(
          day.weekday == DateTime.saturday || day.weekday == DateTime.sunday,
          isTrue,
          reason: '${e.date} — ${day.weekday}',
        );
        expect(e.title, isNull);
      }
      expect(entries.first.date, '2026-01-03'); // первая суббота
      expect(entries.last.date, '2026-01-11'); // воскресенье, конец диапазона
    });

    test('неверные границы и перевёрнутый диапазон — пусто', () {
      expect(weekendEntries(from: 'x', to: '2026-01-11'), isEmpty);
      expect(weekendEntries(from: '2026-02-01', to: '2026-01-01'), isEmpty);
    });

    test('диапазон в один день-субботу', () {
      final entries = weekendEntries(from: '2026-01-03', to: '2026-01-03');
      expect(entries.length, 1);
      expect(entries.first.date, '2026-01-03');
    });
  });
}
