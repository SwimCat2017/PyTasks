// Проверки принудительной видимости таймера (state/timer_quick_visibility):
// кнопка быстрого действия показывает скрытый в «Вид» таймер, пока он идёт
// или стоит на паузе; сброс и выключение свойства возвращают скрытость.

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/timer/task_timer.dart';
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/state/task_timers.dart';
import 'package:py_tasks2/state/timer_quick_visibility.dart';

/// Notifier без звука: платформу в тестах не трогаем.
class _TestTaskTimers extends TaskTimers {
  @override
  void playAlert() {}
}

void main() {
  group('Флаг видимости', () {
    test('по умолчанию пусто, show/hide не двоятся', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final visibility = container.read(timerQuickVisibilityProvider.notifier);

      expect(visibility.visible(1), isFalse);
      visibility.show(1);
      visibility.show(1);
      expect(visibility.visible(1), isTrue);
      visibility.hide(1);
      visibility.hide(1);
      expect(visibility.visible(1), isFalse);
    });
  });

  group('Связка с живым отсчётом', () {
    late ProviderContainer container;
    late _TestTaskTimers timers;
    late TimerQuickVisibility visibility;

    setUp(() {
      container = ProviderContainer(
        overrides: [
          taskTimerAutoTickProvider.overrideWithValue(false),
          taskTimerNowProvider.overrideWithValue(() => DateTime(2026, 1, 1, 12)),
          taskTimersProvider.overrideWith(_TestTaskTimers.new),
        ],
      );
      addTearDown(container.dispose);
      timers = container.read(taskTimersProvider.notifier) as _TestTaskTimers;
      visibility = container.read(timerQuickVisibilityProvider.notifier);
    });

    const stopwatch = TaskTimerSettings(enabled: true);

    test('пуск — показать, пауза видимость сохраняет', () {
      timers.applySettings(1, stopwatch);
      visibility.show(1);
      timers.start(1);
      timers.pause(1);

      expect(visibility.visible(1), isTrue);
      expect(container.read(taskTimersProvider)[1]!.running, isFalse);
    });

    test('сброс возвращает скрытость', () {
      timers.applySettings(1, stopwatch);
      timers.start(1);
      visibility.show(1);

      timers.reset(1);
      expect(visibility.visible(1), isFalse);
    });

    test('выключение свойства возвращает скрытость', () {
      timers.applySettings(1, stopwatch);
      timers.start(1);
      visibility.show(1);

      timers.applySettings(1, const TaskTimerSettings());
      expect(visibility.visible(1), isFalse);
      expect(container.read(taskTimersProvider), isEmpty);
    });

    test('забыть отсчёт — тоже скрыть', () {
      timers.applySettings(1, stopwatch);
      visibility.show(1);

      timers.forget(1);
      expect(visibility.visible(1), isFalse);
    });
  });

  group('Отмена настройки свойства (код 30)', () {
    late AppDatabase db;
    late ProviderContainer container;
    late AppState state;

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase(NativeDatabase.memory());
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          taskTimerAutoTickProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(
        () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false,
      );
      state = container.read(appStateProvider.notifier);
      await state.init();
    });

    tearDown(() async {
      await db.close();
    });

    test('Ctrl+Z убирает свойство — таймер снова скрыт', () async {
      await state.createNote();
      state.updateDraft('X');
      await state.commitEditing();
      final id = state.state.rows.first.note.id;
      await state.setTaskTimer(id, const TaskTimerSettings(enabled: true));

      // Слушатель состояния уже стоит: сверка увидит смену свойства.
      expect(container.read(taskTimersProvider).containsKey(id), isTrue);
      final visibility = container.read(timerQuickVisibilityProvider.notifier);
      visibility.show(id);

      await state.undo();

      expect(container.read(taskTimersProvider).containsKey(id), isFalse);
      expect(visibility.visible(id), isFalse);
    });
  });
}
