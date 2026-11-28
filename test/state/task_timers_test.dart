// Проверки живого отсчёта (state/task_timers.dart): прямой и обратный
// отсчёт, пауза, сброс, завершение со звуком ровно один раз, смена
// режима/значения сбрасывает состояние, выключение свойства забывает его.
//
// Часы подменённые, тикер выключен: тест сам двигает время через sync().

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/timer/task_timer.dart';
import 'package:py_tasks2/state/task_timers.dart';

/// Notifier со счётчиком сигналов: платформу в тестах не трогаем.
class _TestTaskTimers extends TaskTimers {
  int alerts = 0;

  @override
  void playAlert() {
    alerts++;
  }
}

void main() {
  late ProviderContainer container;
  late _TestTaskTimers timers;
  late DateTime now;

  setUp(() {
    now = DateTime(2026, 1, 1, 12);
    container = ProviderContainer(
      overrides: [
        taskTimerAutoTickProvider.overrideWithValue(false),
        taskTimerNowProvider.overrideWithValue(() => now),
        taskTimersProvider.overrideWith(_TestTaskTimers.new),
      ],
    );
    addTearDown(container.dispose);
    timers = container.read(taskTimersProvider.notifier) as _TestTaskTimers;
  });

  TaskTimerRuntime? rt(int noteId) => container.read(taskTimersProvider)[noteId];

  void advance(Duration d) {
    now = now.add(d);
    timers.sync(now);
  }

  const stopwatch = TaskTimerSettings(enabled: true);

  TaskTimerSettings timer(int seconds) => TaskTimerSettings(
    enabled: true,
    mode: TaskTimerMode.timer,
    targetSeconds: seconds,
  );

  group('Секундомер', () {
    test('до пуска — 00:00:00, кнопка сброса не видна', () {
      timers.applySettings(1, stopwatch);
      final r = rt(1)!;
      expect(r.running, isFalse);
      expect(r.started, isFalse);
      expect(r.canReset, isFalse);
      expect(r.displaySeconds, 0);
    });

    test('идёт вверх по секундам', () {
      timers.applySettings(1, stopwatch);
      timers.start(1);
      expect(rt(1)!.running, isTrue);

      advance(const Duration(milliseconds: 2500));
      expect(rt(1)!.displaySeconds, 2);

      advance(const Duration(milliseconds: 1000));
      expect(rt(1)!.displaySeconds, 3);
    });

    test('пауза сохраняет значение, пуск продолжает', () {
      timers.applySettings(1, stopwatch);
      timers.start(1);
      advance(const Duration(milliseconds: 3500));
      timers.pause(1);
      expect(rt(1)!.running, isFalse);
      expect(rt(1)!.canReset, isTrue);
      expect(rt(1)!.displaySeconds, 3);

      advance(const Duration(seconds: 10));
      expect(rt(1)!.displaySeconds, 3); // пауза не тикает

      timers.start(1);
      advance(const Duration(seconds: 2));
      expect(rt(1)!.displaySeconds, 5);
    });

    test('сброс возвращает 00:00:00 и прячет кнопку сброса', () {
      timers.applySettings(1, stopwatch);
      timers.start(1);
      advance(const Duration(seconds: 4));
      timers.reset(1);

      final r = rt(1)!;
      expect(r.displaySeconds, 0);
      expect(r.running, isFalse);
      expect(r.started, isFalse);
      expect(r.canReset, isFalse);
    });

    test('сутками не ограничен и сам не завершается', () {
      timers.applySettings(1, stopwatch);
      timers.start(1);
      advance(const Duration(hours: 25));
      expect(rt(1)!.finished, isFalse);
      expect(rt(1)!.displaySeconds, 25 * 3600);
      expect(timers.alerts, 0);
    });

    test('toggle: пуск/пауза одной кнопкой', () {
      timers.applySettings(1, stopwatch);
      timers.toggle(1);
      expect(rt(1)!.running, isTrue);
      timers.toggle(1);
      expect(rt(1)!.running, isFalse);
    });
  });

  group('Таймер (обратный отсчёт)', () {
    test('до пуска показывает установленное значение', () {
      timers.applySettings(7, timer(5));
      expect(rt(7)!.displaySeconds, 5);
      expect(rt(7)!.canReset, isFalse);
    });

    test('обратный отсчёт и завершение с одним звуком', () {
      timers.applySettings(7, timer(5));
      timers.start(7);

      advance(const Duration(milliseconds: 1200));
      expect(rt(7)!.displaySeconds, 4);

      advance(const Duration(milliseconds: 1900)); // всего 3.1 с
      expect(rt(7)!.displaySeconds, 2);

      advance(const Duration(milliseconds: 1900)); // всего 5.0 с
      final r = rt(7)!;
      expect(r.finished, isTrue);
      expect(r.running, isFalse);
      expect(r.canReset, isTrue); // мигание гасится кнопкой «Сброс»
      expect(r.displaySeconds, 0);
      expect(timers.alerts, 1);

      // Дальше не тикает и не звучит повторно.
      advance(const Duration(seconds: 10));
      expect(timers.alerts, 1);
      expect(rt(7)!.finished, isTrue);
    });

    test('сброс возвращает установленное значение', () {
      timers.applySettings(7, timer(5));
      timers.start(7);
      advance(const Duration(seconds: 5));
      expect(rt(7)!.finished, isTrue);

      timers.reset(7);
      final r = rt(7)!;
      expect(r.finished, isFalse);
      expect(r.running, isFalse);
      expect(r.started, isFalse);
      expect(r.displaySeconds, 5);
      expect(timers.alerts, 1); // звук не повторяется
    });

    test('пуск после завершения — заново от установленного значения', () {
      timers.applySettings(7, timer(5));
      timers.start(7);
      advance(const Duration(seconds: 5));
      expect(rt(7)!.finished, isTrue);

      timers.start(7);
      expect(rt(7)!.finished, isFalse);
      expect(rt(7)!.running, isTrue);
      expect(rt(7)!.displaySeconds, 5);

      advance(const Duration(seconds: 1));
      expect(rt(7)!.displaySeconds, 4);
    });

    test('пауза и продолжение обратного отсчёта', () {
      timers.applySettings(7, timer(10));
      timers.start(7);
      advance(const Duration(seconds: 3));
      timers.pause(7);
      expect(rt(7)!.displaySeconds, 7);

      advance(const Duration(seconds: 5)); // пауза не тикает
      expect(rt(7)!.displaySeconds, 7);

      timers.start(7);
      advance(const Duration(seconds: 2));
      expect(rt(7)!.displaySeconds, 5);
    });

    test('целевое значение 0 — завершение сразу и один звук', () {
      timers.applySettings(7, timer(0));
      timers.start(7);
      timers.sync(now);
      expect(rt(7)!.finished, isTrue);
      expect(timers.alerts, 1);
    });
  });

  group('Настройки и сеансовое состояние', () {
    test('переключение режима сбрасывает отсчёт', () {
      timers.applySettings(1, stopwatch);
      timers.start(1);
      advance(const Duration(seconds: 2));
      expect(rt(1)!.displaySeconds, 2);

      timers.applySettings(1, timer(10));
      final r = rt(1)!;
      expect(r.mode, TaskTimerMode.timer);
      expect(r.running, isFalse);
      expect(r.started, isFalse);
      expect(r.displaySeconds, 10);
    });

    test('смена целевого значения сбрасывает отсчёт', () {
      timers.applySettings(7, timer(10));
      timers.start(7);
      advance(const Duration(seconds: 3));

      timers.applySettings(7, timer(20));
      expect(rt(7)!.running, isFalse);
      expect(rt(7)!.displaySeconds, 20);
    });

    test('те же настройки не сбивают идущий отсчёт', () {
      timers.applySettings(7, timer(10));
      timers.start(7);
      advance(const Duration(seconds: 3));

      timers.applySettings(7, timer(10));
      expect(rt(7)!.running, isTrue);
      expect(rt(7)!.displaySeconds, 7);
    });

    test('выключение свойства забывает отсчёт', () {
      timers.applySettings(1, stopwatch);
      timers.start(1);
      timers.applySettings(1, const TaskTimerSettings(enabled: false));
      expect(rt(1), isNull);
    });

    test('несколько задач тикают независимо, звук — у своей', () {
      timers.applySettings(1, stopwatch);
      timers.applySettings(2, timer(10));
      timers.start(1);
      timers.start(2);
      advance(const Duration(seconds: 2));
      expect(rt(1)!.displaySeconds, 2);
      expect(rt(2)!.displaySeconds, 8);

      advance(const Duration(seconds: 8)); // задача 2 дошла до нуля
      expect(rt(2)!.finished, isTrue);
      expect(rt(1)!.displaySeconds, 10);
      expect(rt(1)!.finished, isFalse);
      expect(timers.alerts, 1);
    });
  });
}
