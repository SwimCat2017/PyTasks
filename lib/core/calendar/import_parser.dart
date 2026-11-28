// ─────────────────────────────────────────────────────────────────────────
// import_parser.dart — импорт и экспорт содержимого слоя календаря
//
// ФОРМАТ СТРОКИ: 'ДД.ММ.ГГГГ [название]'.
//   • дата строго 'ДД.ММ.ГГГГ';
//   • название опционально, отделяется одним или несколькими пробелами,
//     может само содержать пробелы;
//   • пробелы по краям строки игнорируются;
//   • пустые строки пропускаются (не ошибка);
//   • дубли дат — не ошибка: это отдельные записи (два праздника в день).
//
// Ошибка строки: мусор в начале, битая дата, несуществующая дата, а при
// заданном диапазоне загрузки — ещё и дата вне диапазона.
// Ошибки собираются с НОМЕРАМИ СТРОК (1 — первая строка текста).
//
// Экспорт — тот же формат, чтобы «скопировал → вставил» работало.
// ─────────────────────────────────────────────────────────────────────────

import 'date_key.dart';

/// Одна запись содержимого слоя: дата (ключ 'ГГГГ-ММ-ДД') + название.
typedef CalendarEntry = ({String date, String? title});

/// Ошибка одной строки импорта.
class CalendarImportError {
  const CalendarImportError({required this.line, required this.reason});

  /// Номер строки в исходном тексте (с 1).
  final int line;

  /// Причина короткой фразой — её видно в списке ошибок.
  final String reason;

  @override
  String toString() => 'строка $line: $reason';
}

/// Итог разбора: записи и ошибки. Ошибок нет — [errors] пуст.
class CalendarImportResult {
  const CalendarImportResult({required this.entries, required this.errors});

  final List<CalendarEntry> entries;
  final List<CalendarImportError> errors;

  int get errorCount => errors.length;
  int get entryCount => entries.length;

  bool get hasErrors => errors.isNotEmpty;

  static const CalendarImportResult empty = CalendarImportResult(
    entries: <CalendarEntry>[],
    errors: <CalendarImportError>[],
  );
}

/// Причина: строка начинается не с даты (например, «Примечание: ...»).
const String importReasonGarbage = 'мусор в начале строки';

/// Причина: дата не в формате ДД.ММ.ГГГГ.
const String importReasonBadFormat = 'неверный формат даты (ДД.ММ.ГГГГ)';

/// Причина: формат верный, но такой даты нет (например, 30.02.2026).
const String importReasonBadDate = 'такой даты не существует';

/// Причина: дата не попала в указанный диапазон [from; to].
const String importReasonOutOfRange = 'дата вне диапазона';

/// Регулярка строки: дата + необязательное название через пробелы.
final RegExp _entryPattern = RegExp(
  r'^(\d{2})\.(\d{2})\.(\d{4})(?:\s+(.*))?$',
);

/// Разобрать текст импорта. Лимита на число строк нет.
///
/// [from]/[to] — диапазон загрузки (ключи дней, включительно). Если оба
/// заданы, строка с датой вне диапазона — ОШИБКА (номер строки и причина
/// «дата вне диапазона»): «Вставить из буфера» показывает такие ошибки
/// диалогом и ничего не меняет. null — диапазон не проверяем.
CalendarImportResult parseCalendarImport(
  String text, {
  String? from,
  String? to,
}) {
  final entries = <CalendarEntry>[];
  final errors = <CalendarImportError>[];
  final bool checkRange = from != null && to != null;

  // Делим по любым переводам строк: Windows, Unix, старый Mac.
  final lines = text.split(RegExp(r'\r\n|\r|\n'));
  for (var i = 0; i < lines.length; i++) {
    final lineNumber = i + 1;
    final line = lines[i].trim();
    if (line.isEmpty) continue; // пустая строка — не ошибка

    final match = _entryPattern.firstMatch(line);
    if (match == null) {
      // Строка, которая начинается с цифры, — «почти дата»: говорим про
      // формат. Всё остальное — мусор в начале строки.
      final startsWithDigit = RegExp(r'^\d').hasMatch(line);
      errors.add(
        CalendarImportError(
          line: lineNumber,
          reason: startsWithDigit ? importReasonBadFormat : importReasonGarbage,
        ),
      );
      continue;
    }

    final day = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final year = int.parse(match.group(3)!);
    if (!isRealDate(year, month, day)) {
      errors.add(
        CalendarImportError(line: lineNumber, reason: importReasonBadDate),
      );
      continue;
    }

    final key = dateKeyOf(DateTime(year, month, day));
    if (checkRange &&
        (key.compareTo(from) < 0 || key.compareTo(to) > 0)) {
      errors.add(
        CalendarImportError(line: lineNumber, reason: importReasonOutOfRange),
      );
      continue;
    }

    final rawTitle = match.group(4)?.trim();
    entries.add((
      date: key,
      title: (rawTitle == null || rawTitle.isEmpty) ? null : rawTitle,
    ));
  }

  return CalendarImportResult(entries: entries, errors: errors);
}

/// Текст слоя в формате импорта: 'ДД.ММ.ГГГГ [название]', по одной
/// записи на строку, в порядке дат (внутри одной даты — порядок записей).
String exportCalendarText(List<CalendarEntry> entries) {
  final indexed = <({int index, CalendarEntry entry})>[
    for (var i = 0; i < entries.length; i++) (index: i, entry: entries[i]),
  ];
  indexed.sort((a, b) {
    final byDate = a.entry.date.compareTo(b.entry.date);
    return byDate != 0 ? byDate : a.index.compareTo(b.index);
  });

  final buffer = StringBuffer();
  for (final item in indexed) {
    final entry = item.entry;
    final day = dateOfKey(entry.date);
    if (day == null) continue; // битый ключ в базу не попадает, но не падаем
    buffer.write(dateTextRu(day));
    final title = entry.title;
    if (title != null && title.isNotEmpty) {
      buffer.write(' ');
      buffer.write(title);
    }
    buffer.write('\n');
  }
  // Последний перевод строки не нужен: его добавит вставка в поле.
  final text = buffer.toString();
  return text.isEmpty ? '' : text.substring(0, text.length - 1);
}

/// Быстрое действие «все субботы и воскресенья за диапазон»: записи без
/// названия (title = null) на каждый сб/вс, включая границы диапазона.
/// Неверные границы — пустой список (вызывающий обязан проверить).
List<CalendarEntry> weekendEntries({required String from, required String to}) {
  final fromDay = dateOfKey(from);
  final toDay = dateOfKey(to);
  if (fromDay == null || toDay == null) return const <CalendarEntry>[];
  if (fromDay.isAfter(toDay)) return const <CalendarEntry>[];

  final out = <CalendarEntry>[];
  var day = fromDay;
  while (!day.isAfter(toDay)) {
    // DateTime.weekday: 6 — суббота, 7 — воскресенье.
    if (day.weekday == DateTime.saturday || day.weekday == DateTime.sunday) {
      out.add((date: dateKeyOf(day), title: null));
    }
    day = addDays(day, 1);
  }
  return out;
}
