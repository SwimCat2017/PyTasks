// Проверки «Действия по умолчанию» задачи (код 36): разбор значения из
// базы, запись и мусор. Строки в базе нет — «ничего»: кнопки быстрого
// действия у задачи нет.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/view/task_default_action.dart';

void main() {
  group('Значение из базы', () {
    test('строки нет — «ничего»', () {
      expect(taskDefaultActionFromValue(null), TaskDefaultAction.none);
    });

    test('мусор — «ничего», чтение не ломается', () {
      expect(taskDefaultActionFromValue(''), TaskDefaultAction.none);
      expect(taskDefaultActionFromValue('openpinned'), TaskDefaultAction.none);
      expect(taskDefaultActionFromValue('1'), TaskDefaultAction.none);
    });

    test('сохранённые значения читаются', () {
      expect(
        taskDefaultActionFromValue('openPinned'),
        TaskDefaultAction.openPinned,
      );
      expect(taskDefaultActionFromValue('timer'), TaskDefaultAction.timer);
    });
  });

  group('Запись в базу', () {
    test('«ничего» строки не имеет', () {
      expect(taskDefaultActionToValue(TaskDefaultAction.none), isNull);
    });

    test('остальные значения — стабильные коды', () {
      expect(
        taskDefaultActionToValue(TaskDefaultAction.openPinned),
        'openPinned',
      );
      expect(taskDefaultActionToValue(TaskDefaultAction.timer), 'timer');
    });

    test('чтение и запись — обратные друг другу', () {
      for (final a in TaskDefaultAction.values) {
        expect(taskDefaultActionFromValue(taskDefaultActionToValue(a)), a);
      }
    });
  });
}
