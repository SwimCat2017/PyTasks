// ─────────────────────────────────────────────────────────────────────────
// task_timers.dart — ЖИВОЙ отсчёт таймеров задач (сеансовое состояние)
//
// В базе живут только НАСТРОЙКИ свойства (note_attributes, код 30) —
// включён ли таймер, режим и целевое значение. Здесь — «сколько прошло,
// идёт ли отсчёт, дошёл ли до нуля»: это сеансовое состояние, его не
// отменяют и в дневник не пишут (иначе одна запись в секунду).
//
// Один общий тикер 100 мс на всё приложение: отсчёт продолжается, даже
// когда редактор закрыт или строка уехала за пределы экрана. Время
// считается по DateTime (тикер лишь «будит»), поэтому неточность тика не
// накапливается.
//
// Настройки (включён/режим/значение) приходят из AppState: слушатель
// сверяет их после каждого изменения состояния — в том числе после
// Ctrl+Z, когда виджета свойства на экране уже нет.
//
// Провайдеры taskTimerNowProvider/taskTimerAutoTickProvider существуют
// ради тестов: часы подменяются, а тикер выключается — тест сам двигает
// время через sync().
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async' show Timer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart' show FieldCodes;
import '../core/timer/task_timer.dart';
import '../core/timer/timer_sound.dart';
import 'app_state.dart' show appStateProvider, UiTask;
import 'timer_quick_visibility.dart' show timerQuickVisibilityProvider;

/// Часы приложения. В тестах подменяются управляемыми.
final taskTimerNowProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Идёт ли боевой тикер. Тесты выключают его и двигают время вручную.
final taskTimerAutoTickProvider = Provider<bool>((ref) => true);

/// Отсчёт одной задачи.
///
/// [elapsedMs] — НАКОПЛЕННОЕ время с последнего сброса (для таймера —
/// сколько уже прошло от целевого значения). Пока идёт отсчёт, это
/// значение «опорное»: живое время сверху считается по [startedAt].
class TaskTimerRuntime {
  const TaskTimerRuntime({
    required this.mode,
    required this.targetSeconds,
    this.elapsedMs = 0,
    this.running = false,
    this.started = false,
    this.finished = false,
    this.startedAt,
  });

  final TaskTimerMode mode;
  final int targetSeconds;
  final int elapsedMs;

  /// Отсчёт идёт.
  final bool running;

  /// Был ли пуск после последнего сброса: пауза и завершение — «начатое»
  /// состояние, в нём видна кнопка «Сброс» (ТЗ).
  final bool started;

  /// Обратный отсчёт дошёл до 00:00:00 — табло мигает.
  final bool finished;

  /// Момент пуска (или последней сверки) — только пока [running].
  final DateTime? startedAt;

  /// Секунды на табло. Секундомер — снизу вверх; таймер — остаток,
  /// округлённый вверх (пока осталось 0,1 с, показываем 00:00:01).
  int get displaySeconds {
    if (mode == TaskTimerMode.stopwatch) return elapsedMs ~/ 1000;
    final left = targetSeconds * 1000 - elapsedMs;
    if (left <= 0) return 0;
    return (left + 999) ~/ 1000;
  }

  /// Кнопка «Сброс» видна, если отсчёт идёт, стоит на паузе или завершён.
  bool get canReset => started;

  TaskTimerRuntime copyWith({
    TaskTimerMode? mode,
    int? targetSeconds,
    int? elapsedMs,
    bool? running,
    bool? started,
    bool? finished,
    DateTime? startedAt,
    bool clearStartedAt = false,
  }) {
    return TaskTimerRuntime(
      mode: mode ?? this.mode,
      targetSeconds: targetSeconds ?? this.targetSeconds,
      elapsedMs: elapsedMs ?? this.elapsedMs,
      running: running ?? this.running,
      started: started ?? this.started,
      finished: finished ?? this.finished,
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
    );
  }
}

/// Все живые отсчёты, ключ — id заметки.
class TaskTimers extends Notifier<Map<int, TaskTimerRuntime>> {
  Timer? _ticker;

  @override
  Map<int, TaskTimerRuntime> build() {
    // Настройки таймеров живут в параметрах задач (код 30): любое
    // изменение состояния — включение/выключение свойства, смена режима
    // или значения, отмена (Ctrl+Z) — сверяем с живыми отсчётами. Это же
    // ловит выключение свойства, когда виджета на экране уже нет.
    ref.listen(appStateProvider, (_, next) => _reconcile(next.rows));
    ref.onDispose(_stopTicker);
    return _fromRows(ref.read(appStateProvider).rows);
  }

  /// Исходные отсчёты: по одному на каждое включённое свойство задачи.
  Map<int, TaskTimerRuntime> _fromRows(List<UiTask> rows) {
    final map = <int, TaskTimerRuntime>{};
    for (final row in rows) {
      final settings = taskTimerFromJson(row.attrs[FieldCodes.timer]);
      if (settings == null || !settings.enabled) continue;
      map[row.note.id] = TaskTimerRuntime(
        mode: settings.mode,
        targetSeconds: settings.targetSeconds,
      );
    }
    return map;
  }

  /// Сверить живые отсчёты с параметрами задач: сменились режим или
  /// целевое значение — отсчёт начинается заново (ТЗ), свойство
  /// выключили — отсчёт забывается, включили — создаётся.
  ///
  /// Сверяем только ВИДИМЫЕ строки (AppStateData.rows): задача, скрытая
  /// свёрнутой папкой или фильтром выполненных, из состояния пропадает,
  /// но это не повод обнулять её отсчёт.
  void _reconcile(List<UiTask> rows) {
    final settingsById = <int, TaskTimerSettings>{};
    final presentIds = <int>{};
    for (final row in rows) {
      presentIds.add(row.note.id);
      final settings = taskTimerFromJson(row.attrs[FieldCodes.timer]);
      if (settings != null && settings.enabled) {
        settingsById[row.note.id] = settings;
      }
    }

    final next = Map<int, TaskTimerRuntime>.of(state);
    var changed = false;

    // 1. Уже живущие отсчёты: выключенные забыть, изменённые — заново.
    for (final entry in state.entries) {
      if (!presentIds.contains(entry.key)) continue; // строка скрыта — не трогаем
      final settings = settingsById[entry.key];
      if (settings == null) {
        next.remove(entry.key);
        changed = true;
        // Свойство выключили — принудительная видимость тоже гаснет
        // (таймеру больше нечего показывать).
        ref.read(timerQuickVisibilityProvider.notifier).hide(entry.key);
        continue;
      }
      final current = entry.value;
      if (current.mode != settings.mode ||
          current.targetSeconds != settings.targetSeconds) {
        next[entry.key] = TaskTimerRuntime(
          mode: settings.mode,
          targetSeconds: settings.targetSeconds,
        );
        changed = true;
      }
    }

    // 2. Включённые свойства без отсчёта (только что включили) — создать.
    for (final entry in settingsById.entries) {
      if (!next.containsKey(entry.key)) {
        next[entry.key] = TaskTimerRuntime(
          mode: entry.value.mode,
          targetSeconds: entry.value.targetSeconds,
        );
        changed = true;
      }
    }

    if (!changed) return;
    state = next;
    _stopTickerIfIdle();
  }

  DateTime _now() => ref.read(taskTimerNowProvider)();

  /// Сверить настройки задачи с живым состоянием. Вызывают виджеты
  /// свойства (строка списка и блок настроек): если режим или целевое
  /// значение сменились — отсчёт начинается заново (ТЗ); выключенное
  /// свойство забывается совсем.
  void applySettings(int noteId, TaskTimerSettings settings) {
    if (!settings.enabled) {
      forget(noteId);
      return;
    }
    final current = state[noteId];
    if (current == null) {
      state = {
        ...state,
        noteId: TaskTimerRuntime(
          mode: settings.mode,
          targetSeconds: settings.targetSeconds,
        ),
      };
      return;
    }
    if (current.mode != settings.mode ||
        current.targetSeconds != settings.targetSeconds) {
      state = {
        ...state,
        noteId: TaskTimerRuntime(
          mode: settings.mode,
          targetSeconds: settings.targetSeconds,
        ),
      };
      _stopTickerIfIdle();
    }
  }

  /// Пуск: после паузы — продолжение, после завершения — заново от
  /// целевого значения.
  void start(int noteId) {
    final current = state[noteId];
    if (current == null || current.running) return;
    final base = current.finished
        ? current.copyWith(elapsedMs: 0, finished: false, started: false)
        : current;
    state = {
      ...state,
      noteId: base.copyWith(
        running: true,
        started: true,
        finished: false,
        startedAt: _now(),
      ),
    };
    _ensureTicker();
  }

  /// Пауза: текущее значение сохраняется.
  void pause(int noteId) {
    final current = state[noteId];
    if (current == null || !current.running) return;
    final startedAt = current.startedAt;
    final liveMs = startedAt == null
        ? current.elapsedMs
        : current.elapsedMs + _now().difference(startedAt).inMilliseconds;
    state = {
      ...state,
      noteId: current.copyWith(
        elapsedMs: liveMs < 0 ? current.elapsedMs : liveMs,
        running: false,
        started: true,
        clearStartedAt: true,
      ),
    };
    _stopTickerIfIdle();
  }

  /// Пуск/пауза одной кнопкой.
  void toggle(int noteId) {
    final current = state[noteId];
    if (current == null) return;
    if (current.running) {
      pause(noteId);
    } else {
      start(noteId);
    }
  }

  /// Сброс: секундомер — в 00:00:00, таймер — в установленное значение;
  /// отсчёт останавливается, мигание прекращается. Сброшенный таймер,
  /// показанный кнопкой быстрого действия, снова прячется в дереве (ТЗ).
  void reset(int noteId) {
    final current = state[noteId];
    if (current == null) return;
    state = {
      ...state,
      noteId: TaskTimerRuntime(
        mode: current.mode,
        targetSeconds: current.targetSeconds,
      ),
    };
    ref.read(timerQuickVisibilityProvider.notifier).hide(noteId);
    _stopTickerIfIdle();
  }

  /// Свойство выключили/задачу убрали: отсчёт забывается и не тикает.
  void forget(int noteId) {
    ref.read(timerQuickVisibilityProvider.notifier).hide(noteId);
    if (!state.containsKey(noteId)) return;
    final next = Map<int, TaskTimerRuntime>.of(state)..remove(noteId);
    state = next;
    _stopTickerIfIdle();
  }

  /// Пересчёт по часам. В бою вызывается тикером, в тестах — напрямую.
  void sync(DateTime now) {
    final next = <int, TaskTimerRuntime>{};
    var changed = false;
    for (final entry in state.entries) {
      final current = entry.value;
      final startedAt = current.startedAt;
      if (!current.running || startedAt == null) {
        next[entry.key] = current;
        continue;
      }
      var liveMs =
          current.elapsedMs + now.difference(startedAt).inMilliseconds;
      if (liveMs < current.elapsedMs) liveMs = current.elapsedMs; // часы назад

      if (current.mode == TaskTimerMode.timer &&
          liveMs >= current.targetSeconds * 1000) {
        // Обратный отсчёт кончился: дальше не тикаем, звучим ОДИН раз —
        // переход running → finished случается ровно однажды.
        next[entry.key] = current.copyWith(
          elapsedMs: current.targetSeconds * 1000,
          running: false,
          started: true,
          finished: true,
          clearStartedAt: true,
        );
        changed = true;
        playAlert();
        continue;
      }

      if (liveMs ~/ 1000 != current.elapsedMs ~/ 1000) {
        // Видимая секунда сменилась: пересобираем снимок и переносим
        // опорную точку — потеря точности от переноса не копится.
        next[entry.key] = current.copyWith(
          elapsedMs: liveMs,
          startedAt: now,
        );
        changed = true;
      } else {
        next[entry.key] = current;
      }
    }
    if (changed) state = next;
    _stopTickerIfIdle();
  }

  /// Стандартный системный сигнал завершения. Отдельный метод — тесты
  /// переопределяют его, чтобы проверить «звук ровно один раз».
  void playAlert() {
    // ignore: discarded_futures
    playTaskTimerAlert();
  }

  void _ensureTicker() {
    if (!ref.read(taskTimerAutoTickProvider)) return;
    _ticker ??= Timer.periodic(const Duration(milliseconds: 100), (_) {
      sync(_now());
    });
  }

  void _stopTickerIfIdle() {
    if (!state.values.any((r) => r.running)) _stopTicker();
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }
}

final taskTimersProvider =
    NotifierProvider<TaskTimers, Map<int, TaskTimerRuntime>>(TaskTimers.new);
