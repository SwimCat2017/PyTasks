// ─────────────────────────────────────────────────────────────────────────
// task_timer.dart — секундомер/таймер ЗАДАЧИ (чистые данные)
//
// Живёт одним параметром задачи (note_attributes, код 30): JSON-строка.
// Здесь только НАСТРОЙКИ свойства: включено ли оно, режим и целевое
// значение таймера. Сам отсчёт (запущен/пауза/сколько прошло) —
// сеансовое состояние (state/task_timers.dart): в базу каждую секунду
// не пишем и в дневник отмены его не тянем.
//
// Часы на табло не ограничены сутками: «120:00:00» — норма (ТЗ).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert';

/// Режим таймера задачи.
enum TaskTimerMode {
  /// Прямой отсчёт от 00:00:00 вверх.
  stopwatch,

  /// Обратный отсчёт от заданного значения до 00:00:00.
  timer,
}

/// Настройки таймера одной задачи. Поля не-null: мусор в базе читается
/// как дефолт, а не ломает строку списка (как у календаря задачи).
class TaskTimerSettings {
  const TaskTimerSettings({
    this.enabled = false,
    this.mode = TaskTimerMode.stopwatch,
    this.targetSeconds = 0,
  });

  /// Пределы минут и секунд при вводе (часы — любое неотрицательное).
  static const int maxMinutes = 59;
  static const int maxSeconds = 59;

  /// Свойство включено кнопкой внизу настроек задачи.
  final bool enabled;

  final TaskTimerMode mode;

  /// Целевое значение обратного отсчёта, секунды (>= 0).
  final int targetSeconds;

  /// Значения в допустимых пределах: отрицательное целевое — ноль.
  TaskTimerSettings normalized() {
    return TaskTimerSettings(
      enabled: enabled,
      mode: mode,
      targetSeconds: targetSeconds < 0 ? 0 : targetSeconds,
    );
  }

  TaskTimerSettings copyWith({
    bool? enabled,
    TaskTimerMode? mode,
    int? targetSeconds,
  }) {
    return TaskTimerSettings(
      enabled: enabled ?? this.enabled,
      mode: mode ?? this.mode,
      targetSeconds: targetSeconds ?? this.targetSeconds,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TaskTimerSettings &&
      other.enabled == enabled &&
      other.mode == mode &&
      other.targetSeconds == targetSeconds;

  @override
  int get hashCode => Object.hash(enabled, mode, targetSeconds);
}

/// Прочитать настройки из параметра задачи. null (строки нет) и мусор —
/// null: таймера у задачи нет.
TaskTimerSettings? taskTimerFromJson(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return null; // битая строка — как будто настроек нет
  }
  if (decoded is! Map) return null;

  final on = decoded['on'];
  if (on is! bool) return null;
  final mode = decoded['mode'] == 'timer'
      ? TaskTimerMode.timer
      : TaskTimerMode.stopwatch;
  final target = decoded['target'];
  return TaskTimerSettings(
    enabled: on,
    mode: mode,
    targetSeconds: target is int ? target : 0,
  ).normalized();
}

/// Записать настройки в JSON для note_attributes.
String taskTimerToJson(TaskTimerSettings settings) {
  final s = settings.normalized();
  return jsonEncode(<String, Object?>{
    'on': s.enabled,
    'mode': s.mode == TaskTimerMode.timer ? 'timer' : 'stopwatch',
    'target': s.targetSeconds,
  });
}

/// Собрать секунды из инлайн-полей HH/MM/SS. Часы — любое неотрицательное
/// число, минуты и секунды клампятся в 0..59 (вне диапазона — обрезка,
/// как у «периодов» календаря: мусор не ломает значение).
int timerSecondsFromParts({
  required int hours,
  required int minutes,
  required int seconds,
}) {
  final h = hours < 0 ? 0 : hours;
  final m = minutes < 0 ? 0 : (minutes > TaskTimerSettings.maxMinutes
      ? TaskTimerSettings.maxMinutes
      : minutes);
  final s = seconds < 0 ? 0 : (seconds > TaskTimerSettings.maxSeconds
      ? TaskTimerSettings.maxSeconds
      : seconds);
  return h * 3600 + m * 60 + s;
}

/// Разложить секунды на части для полей ввода.
({int hours, int minutes, int seconds}) timerPartsOf(int totalSeconds) {
  final t = totalSeconds < 0 ? 0 : totalSeconds;
  return (hours: t ~/ 3600, minutes: (t % 3600) ~/ 60, seconds: t % 60);
}

/// Время на табло: строго `HH:MM:SS`, часы — минимум две цифры и без
/// верхнего предела (120:00:00). Отрицательное — 00:00:00.
String formatTaskTimer(int totalSeconds) {
  final t = totalSeconds < 0 ? 0 : totalSeconds;
  final parts = timerPartsOf(t);
  return '${_two(parts.hours)}:${_two(parts.minutes)}:${_two(parts.seconds)}';
}

String _two(int n) => n.toString().padLeft(2, '0');
