// Проверки настроек календаря задачи: JSON-кодек, пределы «периодов
// назад/вперёд» (0..52 недель / 0..24 месяцев), «наследование» при мусоре.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/calendar/task_calendar.dart';

void main() {
  group('Значения по умолчанию', () {
    test('календарь выключен, недельный режим', () {
      const s = TaskCalendarSettings.defaults;
      expect(s.enabled, isFalse);
      expect(s.mode, CalendarMode.week);
      expect(s.periodsBack, TaskCalendarSettings.defaultPeriods);
      expect(s.periodsForward, TaskCalendarSettings.defaultPeriods);
      expect(s.layerUuids, isEmpty);
    });

    test('пределы зависят от режима', () {
      expect(
        TaskCalendarSettings.maxPeriodsFor(CalendarMode.week),
        TaskCalendarSettings.maxWeekPeriods,
      );
      expect(
        TaskCalendarSettings.maxPeriodsFor(CalendarMode.month),
        TaskCalendarSettings.maxMonthPeriods,
      );
      expect(TaskCalendarSettings.maxWeekPeriods, 52);
      expect(TaskCalendarSettings.maxMonthPeriods, 24);
    });
  });

  group('Валидация', () {
    test('недели: назад/вперёд клампятся в 0..52', () {
      const s = TaskCalendarSettings(periodsBack: 100, periodsForward: -5);
      final n = s.normalized();
      expect(n.periodsBack, 52);
      expect(n.periodsForward, 0);
    });

    test('месяцы: назад/вперёд клампятся в 0..24', () {
      const s = TaskCalendarSettings(
        mode: CalendarMode.month,
        periodsBack: 100,
        periodsForward: 30,
      );
      final n = s.normalized();
      expect(n.periodsBack, 24);
      expect(n.periodsForward, 24);
    });

    test('пустые и повторные слои выбрасываются, порядок сохраняется', () {
      const s = TaskCalendarSettings(
        layerUuids: ['b', '', 'a', 'b', 'c'],
      );
      expect(s.normalized().layerUuids, <String>['b', 'a', 'c']);
    });
  });

  group('JSON', () {
    test('туда и обратно без потерь', () {
      const s = TaskCalendarSettings(
        enabled: true,
        mode: CalendarMode.month,
        periodsBack: 2,
        periodsForward: 3,
        layerUuids: ['layer-1', 'layer-2'],
      );
      final raw = taskCalendarToJson(s);
      final back = taskCalendarFromJson(raw);
      expect(back, s);
      expect(raw, contains('"on":true'));
      expect(raw, contains('"mode":"month"'));
      expect(raw, contains('"back":2'));
      expect(raw, contains('"forward":3'));
      expect(raw, contains('"layers":["layer-1","layer-2"]'));
    });

    test('нет строки или мусор — null (календаря у задачи нет)', () {
      expect(taskCalendarFromJson(null), isNull);
      expect(taskCalendarFromJson(''), isNull);
      expect(taskCalendarFromJson('не json'), isNull);
      expect(taskCalendarFromJson('[1,2,3]'), isNull);
      expect(taskCalendarFromJson('{"mode":"week"}'), isNull); // нет "on"
    });

    test('битые поля читаются как дефолт', () {
      final s = taskCalendarFromJson(
        '{"on":true,"mode":"год","back":"много","forward":-1,'
        '"layers":[1,"ok",null]}',
      );
      expect(s, isNotNull);
      expect(s!.enabled, isTrue);
      expect(s.mode, CalendarMode.week); // незнакомый режим — недельный
      expect(s.periodsBack, TaskCalendarSettings.defaultPeriods);
      expect(s.periodsForward, 0); // отрицательное подрезано
      expect(s.layerUuids, <String>['ok']); // не-строки выброшены
    });

    test('значения вне пределов нормализуются при чтении', () {
      final s = taskCalendarFromJson(
        '{"on":true,"mode":"month","back":999,"forward":999,"layers":[]}',
      );
      expect(s!.periodsBack, 24);
      expect(s.periodsForward, 24);
    });
  });

  group('copyWith и равенство', () {
    test('copyWith меняет только указанное', () {
      const s = TaskCalendarSettings(
        enabled: true,
        layerUuids: ['a'],
        periodsBack: 3,
      );
      final n = s.copyWith(layerUuids: ['b']);
      expect(n.enabled, isTrue);
      expect(n.periodsBack, 3);
      expect(n.layerUuids, <String>['b']);
      expect(n, isNot(s));
    });

    test('одинаковые настройки равны (и по hashCode)', () {
      const a = TaskCalendarSettings(
        enabled: true,
        layerUuids: ['x', 'y'],
        periodsForward: 2,
      );
      const b = TaskCalendarSettings(
        enabled: true,
        layerUuids: ['x', 'y'],
        periodsForward: 2,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(a.copyWith(layerUuids: ['y', 'x'])));
    });
  });
}
