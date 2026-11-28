// Проверки реестра и решателя вида. Реестр тоже проверяем: коды не
// столкнулись, дефолты — как договорились, опечатки ловятся громко.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/view/view_elements.dart';
import 'package:py_tasks2/core/view/view_resolver.dart';

void main() {
  group('Реестр элементов', () {
    test('у всех элементов разные коды', () {
      final codes = <String>[
        for (final e in ViewRegistry.globals) e.code,
        for (final e in ViewRegistry.rowOverrides) e.code,
        ViewRegistry.preview.code,
      ];
      expect(codes.toSet().length, codes.length);
    });

    test('у элементов строк разные коды полей — не столкнутся в базе', () {
      final fields = <int>[
        for (final e in ViewRegistry.rowOverrides) e.fieldCode,
        ViewRegistry.preview.fieldCode,
      ];
      expect(fields.toSet().length, fields.length);
    });

    test('дефолты «из коробки» — как договорились', () {
      expect(ViewRegistry.global('undoRedoButtons').defaultOn, true);
      expect(ViewRegistry.global('deleteConfirm').defaultOn, true);
      expect(ViewRegistry.global('reviewsButton').defaultOn, false);
      expect(ViewRegistry.rowBool('checkbox').defaultOn, true);
      expect(ViewRegistry.rowBool('deadline').defaultOn, true);
      expect(ViewRegistry.rowBool('progress').defaultOn, true);
      expect(ViewRegistry.rowBool('title').defaultOn, true);
      // Разделы задачи: показывать, пока задача не сказала иначе.
      for (final e in ViewRegistry.rowSections) {
        expect(e.defaultOn, true, reason: 'раздел ${e.code}');
      }
      // Текст заметки: по умолчанию — полностью, без ограничений.
      expect(ViewRegistry.preview.defaultLines, previewFull);
    });

    test('разделы задачи не попадают в список строковых элементов', () {
      // Экран «Настройки → Вид» перебирает rowBools: глобальных дефолтов
      // у разделов задачи пока нет.
      final rowCodes = {for (final e in ViewRegistry.rowBools) e.code};
      final sectionCodes = {
        for (final e in ViewRegistry.rowSections) e.code,
      };
      expect(rowCodes.intersection(sectionCodes), isEmpty);
    });

    test('опечатка в коде элемента — громкая ошибка', () {
      expect(() => ViewRegistry.global('undoButons'), throwsArgumentError);
      expect(() => ViewRegistry.rowBool('chekbox'), throwsArgumentError);
    });
  });

  group('Глобальные переключатели', () {
    test('настроек нет — действует дефолт из кода', () {
      expect(ViewResolver().globalOn('undoRedoButtons'), true);
    });

    test('сохранённое отклонение побеждает дефолт', () {
      final r = ViewResolver(overrides: {'view.reviewsButton': viewOn});
      expect(r.globalOn('reviewsButton'), true);
    });

    test('мусорное значение в базе — тихо берём дефолт', () {
      final r = ViewResolver(overrides: {'view.reviewsButton': 'да'});
      expect(r.globalOn('reviewsButton'), false);
    });
  });

  group('Трёхпозиция — таблица из нашей переписки, дословно', () {
    test('программа показывает, задача молчит → показываем', () {
      expect(ViewResolver().rowBoolOn('deadline', null), true);
    });

    test('программа показывает, задача «скрыть» → скрываем', () {
      expect(ViewResolver().rowBoolOn('deadline', viewOff), false);
    });

    test('программа скрывает, задача молчит → скрываем', () {
      final r = ViewResolver(overrides: {'view.deadline': viewOff});
      expect(r.rowBoolOn('deadline', null), false);
    });

    test('программа скрывает, задача «показывать» → показываем', () {
      final r = ViewResolver(overrides: {'view.deadline': viewOff});
      expect(r.rowBoolOn('deadline', viewOn), true);
    });

    test('параметр задачи убрали — снова действует программа', () {
      final r = ViewResolver(overrides: {'view.deadline': viewOff});
      expect(r.rowBoolOn('deadline', viewOn), true); // было «показывать»
      expect(r.rowBoolOn('deadline', null), false); // убрали → наследуем
    });
  });

  group('Текст заметки в списке', () {
    test('по умолчанию — весь текст полностью', () {
      expect(ViewResolver().previewLines(null), previewFull);
    });

    test('программа: три строки', () {
      final r = ViewResolver(overrides: {'view.preview': '3'});
      expect(r.previewLines(null), 3);
    });

    test('программа скрывает, задача просит полностью', () {
      final r = ViewResolver(overrides: {'view.preview': '0'});
      expect(r.previewLines(null), previewHide);
      expect(r.previewLines('-1'), previewFull);
    });

    test('задача: две строки поверх «полностью»', () {
      expect(ViewResolver().previewLines('2'), 2);
    });

    test('мусорное значение у задачи — наследуем программу', () {
      final r = ViewResolver(overrides: {'view.preview': '3'});
      expect(r.previewLines('много'), 3);
    });
  });

  group('Разделы задачи — та же трёхпозиция', () {
    test('по умолчанию все разделы показываются', () {
      final r = ViewResolver();
      for (final code in ['drawing', 'pinned', 'media', 'calendar', 'timer']) {
        expect(r.rowBoolOn(code, null), true, reason: 'раздел $code');
      }
    });

    test('задача сказала «скрыть» — раздел скрыт', () {
      final r = ViewResolver();
      expect(r.rowBoolOn('timer', viewOff), false);
      expect(r.rowBoolOn('pinned', viewOff), false);
      expect(r.rowBoolOn('media', viewOff), false);
      expect(r.rowBoolOn('drawing', viewOff), false);
      expect(r.rowBoolOn('calendar', viewOff), false);
    });

    test('убрали мнение задачи — снова показываем', () {
      expect(ViewResolver().rowBoolOn('media', null), true);
    });
  });

  group('Полный расчёт строки задачи', () {
    test('решения собираются из карты параметров задачи', () {
      final r = ViewResolver(overrides: {
        'view.deadline': viewOff, // программа срок прячет
      });
      final row = r.resolveRow({
        ViewFieldCodes.showCheckbox: viewOff, // этой задаче чекбокс не нужен
        ViewFieldCodes.showPreview: '2', // и только две строки текста
      });

      expect(row.checkbox, false); // параметр задачи
      expect(row.deadline, false); // программа прячет, задача молчит
      expect(row.progress, true);
      expect(row.title, true);
      expect(row.previewLines, 2);
    });

    test('разделы задачи читаются из параметров задачи', () {
      final row = ViewResolver().resolveRow({
        ViewFieldCodes.showDrawing: viewOff,
        ViewFieldCodes.showPinned: viewOff,
        ViewFieldCodes.showMedia: viewOff,
        ViewFieldCodes.showCalendar: viewOff,
        ViewFieldCodes.showTimer: viewOff,
      });

      expect(row.drawing, false);
      expect(row.pinned, false);
      expect(row.media, false);
      expect(row.calendar, false);
      expect(row.timer, false);
    });

    test('параметров нет вообще — чистые дефолты', () {
      final row = ViewResolver().resolveRow(null);
      expect(row.checkbox, true);
      expect(row.title, true);
      expect(row.previewLines, previewFull);
      // Разделы задачи показываются по умолчанию.
      expect(row.drawing, true);
      expect(row.pinned, true);
      expect(row.media, true);
      expect(row.calendar, true);
      expect(row.timer, true);
    });
  });
}