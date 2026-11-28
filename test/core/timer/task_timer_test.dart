// Проверки чистых данных секундомера/таймера задачи: формат HH:MM:SS
// (часы без предела суток), разбор инлайн-полей с клампами и JSON-кодек
// параметра задачи (код 30).

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/timer/task_timer.dart';

void main() {
  group('Формат HH:MM:SS', () {
    test('нули и секунды', () {
      expect(formatTaskTimer(0), '00:00:00');
      expect(formatTaskTimer(1), '00:00:01');
      expect(formatTaskTimer(59), '00:00:59');
    });

    test('минуты и часы', () {
      expect(formatTaskTimer(60), '00:01:00');
      expect(formatTaskTimer(3661), '01:01:01');
      expect(formatTaskTimer(86399), '23:59:59');
    });

    test('часы без предела суток', () {
      expect(formatTaskTimer(24 * 3600), '24:00:00');
      expect(formatTaskTimer(120 * 3600), '120:00:00');
      expect(formatTaskTimer(120 * 3600 + 61), '120:01:01');
    });

    test('отрицательное — как ноль', () {
      expect(formatTaskTimer(-5), '00:00:00');
    });
  });

  group('Разбор инлайн-полей HH/MM/SS', () {
    test('части и обратно', () {
      final p = timerPartsOf(3723);
      expect(p.hours, 1);
      expect(p.minutes, 2);
      expect(p.seconds, 3);
      expect(
        timerSecondsFromParts(
          hours: p.hours,
          minutes: p.minutes,
          seconds: p.seconds,
        ),
        3723,
      );
    });

    test('минуты и секунды клампятся в 0..59', () {
      expect(timerSecondsFromParts(hours: 0, minutes: 99, seconds: 99), 3599);
      expect(timerSecondsFromParts(hours: 0, minutes: -3, seconds: -1), 0);
      // 60 минут — это час, но поле минут само больше 59 не бывает:
      // обрезаем до 59, а не переносим в часы.
      expect(timerSecondsFromParts(hours: 2, minutes: 60, seconds: 0), 10740);
    });

    test('часы — любое неотрицательное число', () {
      expect(timerSecondsFromParts(hours: 120, minutes: 0, seconds: 0), 432000);
      expect(formatTaskTimer(timerSecondsFromParts(
        hours: 120,
        minutes: 0,
        seconds: 0,
      )), '120:00:00');
    });

    test('отрицательные часы — ноль', () {
      expect(timerSecondsFromParts(hours: -2, minutes: 5, seconds: 3), 303);
    });

    test('timerPartsOf отрицательного — нули', () {
      final p = timerPartsOf(-1);
      expect((p.hours, p.minutes, p.seconds), (0, 0, 0));
    });  });

  group('JSON параметра задачи', () {
    test('туда-обратно', () {
      const s = TaskTimerSettings(
        enabled: true,
        mode: TaskTimerMode.timer,
        targetSeconds: 90,
      );
      expect(taskTimerFromJson(taskTimerToJson(s)), s);
    });

    test('пусто и мусор — настроек нет', () {
      expect(taskTimerFromJson(null), isNull);
      expect(taskTimerFromJson(''), isNull);
      expect(taskTimerFromJson('не json'), isNull);
      expect(taskTimerFromJson('[]'), isNull);
      expect(taskTimerFromJson('{"mode":"timer"}'), isNull); // нет 'on'
    });

    test('неизвестный режим читается как секундомер', () {
      final s = taskTimerFromJson('{"on":true,"mode":"unknown","target":5}');
      expect(s!.mode, TaskTimerMode.stopwatch);
      expect(s.targetSeconds, 5);
    });

    test('отрицательное целевое значение нормализуется в ноль', () {
      final s = taskTimerFromJson('{"on":true,"mode":"timer","target":-7}');
      expect(s!.targetSeconds, 0);
    });

    test('битый target — ноль', () {
      final s = taskTimerFromJson('{"on":true,"mode":"timer","target":"5"}');
      expect(s!.targetSeconds, 0);
    });

    test('copyWith и равенство', () {
      const base = TaskTimerSettings(enabled: true);
      final t = base.copyWith(mode: TaskTimerMode.timer, targetSeconds: 10);
      expect(t.mode, TaskTimerMode.timer);
      expect(t.targetSeconds, 10);
      expect(t.enabled, isTrue);
      expect(t, isNot(base));
      expect(t.copyWith(), t);
    });
  });
}
