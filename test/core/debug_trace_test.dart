// Проверки категорий трассировки: включаются/выключаются по отдельности,
// независимы от общего потока kTraceGeneralOn, при выключенной категории
// строки не собираются вовсе. Значение по умолчанию читается из
// kTraceCategoriesOn при каждой проверке (копия не кэшируется).

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/debug_trace.dart';

void main() {
  // Каждый тест начинает с выключенной категорией; после теста — тоже.
  setUp(() => setTraceCategory(TraceCategory.drag, on: false));
  tearDown(() => setTraceCategory(TraceCategory.drag, on: false));

  test('выключенная категория: ни строки, ни сборки сообщения', () {
    var built = 0;
    final out = capture(() {
      traceCategory(TraceCategory.drag, 'start', () {
        built++;
        return 'id=1';
      });
    });
    expect(out, isEmpty);
    expect(built, 0);
  });

  test('включённая категория: строка в общем выводе с полями', () {
    setTraceCategory(TraceCategory.drag, on: true);
    expect(traceCategoryOn(TraceCategory.drag), isTrue);

    final out = capture(() {
      traceCategory(TraceCategory.drag, 'preview', () => 'dy=1.0 dx=2.0');
    });
    expect(out, hasLength(1));
    expect(out.single, startsWith('[trace '));
    expect(out.single, contains('drag:preview | dy=1.0 dx=2.0'));
  });

  test('по умолчанию действует kTraceCategoriesOn, а не копия набора', () {
    // Состояние по умолчанию — ровно то, что записано в константе:
    // никакого снимка, сделанного при старте изолята.
    expect(traceCategoryOn(TraceCategory.drag),
        kTraceCategoriesOn.contains(TraceCategory.drag));

    // Выключили в работе — категория молчит, и это именно переключение
    // в работе, а не переписанная константа.
    setTraceCategory(TraceCategory.drag, on: false);
    expect(traceCategoryOn(TraceCategory.drag), isFalse);

    // Включили в работе — категория говорит, хотя в константе её нет:
    // значит, работает отличие, а не копия набора.
    setTraceCategory(TraceCategory.drag, on: true);
    expect(traceCategoryOn(TraceCategory.drag), isTrue);

    // Вернули в выключенное — снова значение по умолчанию из константы.
    setTraceCategory(TraceCategory.drag, on: false);
    expect(traceCategoryOn(TraceCategory.drag),
        kTraceCategoriesOn.contains(TraceCategory.drag));
  });

  test('выключение категории возвращает тишину', () {
    setTraceCategory(TraceCategory.drag, on: true);
    setTraceCategory(TraceCategory.drag, on: false);
    expect(traceCategoryOn(TraceCategory.drag), isFalse);

    final out = capture(() {
      traceCategory(TraceCategory.drag, 'commit', () => 'id=1');
    });
    expect(out, isEmpty);
  });
}

/// Собрать вывод print, сделанный внутри [body].
List<String> capture(void Function() body) {
  final out = <String>[];
  runZoned(
    body,
    zoneSpecification: ZoneSpecification(
      print: (self, parent, zone, line) => out.add(line),
    ),
  );
  return out;
}
