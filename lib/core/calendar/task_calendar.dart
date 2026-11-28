// ─────────────────────────────────────────────────────────────────────────
// task_calendar.dart — настройки календаря ЗАДАЧИ (чистые данные)
//
// Живут одним параметром задачи (note_attributes, код 29): JSON-строка.
// Одно значение = одно действие пользователя = один Ctrl+Z (отмена
// настроек задачи подключается на уровне AppState.setTaskCalendar).
//
// В настройках задачи: включён ли показ, режим (недельно/месячно),
// сколько периодов назад и вперёд, какие слои программы применить и в
// каком порядке (верхний важнее). Ни стилей, ни импорта здесь нет —
// это настройки программы.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert';

/// Режим календаря в строке списка.
enum CalendarMode {
  week, // недели друг под другом, сдвиг — в неделях
  month, // блоки месяцев, сдвиг — в месяцах
}

/// Настройки календаря одной задачи. Поля не-null: мусор в базе читается
/// как дефолт, а не ломает строку списка.
class TaskCalendarSettings {
  const TaskCalendarSettings({
    this.enabled = false,
    this.mode = CalendarMode.week,
    this.periodsBack = defaultPeriods,
    this.periodsForward = defaultPeriods,
    this.layerUuids = const <String>[],
  });

  /// Сколько периодов назад/вперёд по умолчанию: 1+1 — три периода
  /// (в недельном это 3 недели, в месячном — 3 месяца). Значение одно
  /// на оба режима: перенастройка режима не «прыгает» в 50 недель.
  static const int defaultPeriods = 1;

  /// Пределы «периодов назад/вперёд» (план B.2): недели 0..52,
  /// месяцы 0..24.
  static const int maxWeekPeriods = 52;
  static const int maxMonthPeriods = 24;

  static int maxPeriodsFor(CalendarMode mode) =>
      mode == CalendarMode.month ? maxMonthPeriods : maxWeekPeriods;

  /// Настройки по умолчанию — календарь выключен (строки параметра нет).
  static const TaskCalendarSettings defaults = TaskCalendarSettings();

  final bool enabled;
  final CalendarMode mode;
  final int periodsBack;
  final int periodsForward;

  /// Слои программы в порядке приоритета (верхний первым). UUID в
  /// base32-виде; удалённые слои просто не находятся и пропускаются.
  final List<String> layerUuids;

  /// Значения в допустимых пределах: «назад/вперёд» клампятся,
  /// пустые/повторные идентификаторы слоёв выбрасываются.
  TaskCalendarSettings normalized() {
    final max = maxPeriodsFor(mode);
    final seen = <String>{};
    final layers = <String>[];
    for (final id in layerUuids) {
      if (id.isEmpty) continue;
      if (seen.add(id)) layers.add(id);
    }
    return TaskCalendarSettings(
      enabled: enabled,
      mode: mode,
      periodsBack: _clampPeriods(periodsBack, max),
      periodsForward: _clampPeriods(periodsForward, max),
      layerUuids: layers,
    );
  }

  static int _clampPeriods(int v, int max) {
    if (v < 0) return 0;
    if (v > max) return max;
    return v;
  }

  TaskCalendarSettings copyWith({
    bool? enabled,
    CalendarMode? mode,
    int? periodsBack,
    int? periodsForward,
    List<String>? layerUuids,
  }) {
    return TaskCalendarSettings(
      enabled: enabled ?? this.enabled,
      mode: mode ?? this.mode,
      periodsBack: periodsBack ?? this.periodsBack,
      periodsForward: periodsForward ?? this.periodsForward,
      layerUuids: layerUuids ?? this.layerUuids,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TaskCalendarSettings &&
      other.enabled == enabled &&
      other.mode == mode &&
      other.periodsBack == periodsBack &&
      other.periodsForward == periodsForward &&
      _sameLayers(other.layerUuids, layerUuids);

  static bool _sameLayers(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    enabled,
    mode,
    periodsBack,
    periodsForward,
    Object.hashAll(layerUuids),
  );
}

/// Прочитать настройки из параметра задачи. null (строки нет) и мусор —
/// null: календаря у задачи нет.
TaskCalendarSettings? taskCalendarFromJson(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return null; // битая строка — как будто настроек нет
  }
  if (decoded is! Map) return null;

  final enabled = decoded['on'];
  if (enabled is! bool) return null;
  final mode = decoded['mode'] == 'month' ? CalendarMode.month : CalendarMode.week;
  final back = decoded['back'];
  final forward = decoded['forward'];
  final layersRaw = decoded['layers'];
  final layers = <String>[];
  if (layersRaw is List) {
    for (final item in layersRaw) {
      if (item is String) layers.add(item);
    }
  }

  return TaskCalendarSettings(
    enabled: enabled,
    mode: mode,
    periodsBack: back is int ? back : TaskCalendarSettings.defaultPeriods,
    periodsForward:
        forward is int ? forward : TaskCalendarSettings.defaultPeriods,
    layerUuids: layers,
  ).normalized();
}

/// Записать настройки в JSON для note_attributes.
String taskCalendarToJson(TaskCalendarSettings settings) {
  final s = settings.normalized();
  return jsonEncode(<String, Object?>{
    'on': s.enabled,
    'mode': s.mode == CalendarMode.month ? 'month' : 'week',
    'back': s.periodsBack,
    'forward': s.periodsForward,
    'layers': s.layerUuids,
  });
}
