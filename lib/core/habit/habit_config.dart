// ─────────────────────────────────────────────────────────────────────────
// habit_config.dart — конфиг привычки, отметки истории и заливка ленты
//
// Привычка — обычная задача с JSON-конфигом в note_attributes (код 18).
// Расписания привычки и календарные повторы задач — несмешиваемые
// механизмы: у привычки блока «Повтор» нет (согласовано).
//
// Значения отметок (таблица note_completions, колонка value):
//   boolean:  1 = пропуск (явно отмечен), 2 = «да»; пустая ячейка =
//             отметки нет (строки в базе нет, value=0 не пишется).
//   numeric:  значение × 1000 (1.5 → 1500) — целые, без дробных
//             искажений.
//
// СИЛА И СЕРИИ — новый слой (порт Loop): habit_score.dart (сила
// скользящим окном по вычисленным записям; шаг формулы —
// HabitConfig.computeScore здесь) и habit_streaks.dart (серии из
// прогонов completed). Расчёты интервалами от даты создания удалены.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert';
import 'dart:math' as math;

/// Тип привычки.
enum HabitType { boolean, numeric }

/// Подпись месяца над этой неделей-колонкой ленты истории? Колонка —
/// первая ПОЛНАЯ неделя месяца: её понедельник — первое понедельничное
/// число месяца (1–7). Включает случай «1-е число — понедельник»: над
/// неделей 1–7 июня 2026 стоит «июн». Неделя с понедельником 1–7 всегда
/// целиком в месяце (даже в феврале: 1 + 6 = 7 ≤ 28), поэтому отдельная
/// проверка полноты не нужна. Аргумент — понедельник недели.
bool hasMonthLabel(DateTime monday) => monday.day <= 7;

/// Конфиг привычки. Immutable; JSON-кодек — как у правил повтора:
/// ошибки чтения — никогда, мусор → null.
class HabitConfig {
  const HabitConfig({
    required this.type,
    required this.freqNum,
    required this.freqDen,
    this.targetValue = 0,
    this.unit = '',
  });

  final HabitType type;

  /// Числитель частоты: сколько раз за период (boolean) или
  /// периодичность (numeric, всегда 1).
  final int freqNum;

  /// Знаменатель — период в днях (7 = неделя, 30 = месяц).
  final int freqDen;

  /// Целевое значение для numeric (0 для boolean).
  final double targetValue;

  /// Единица измерения (км, раз, минут...), для numeric.
  final String unit;

  /// Цель интервала в закодированных единицах (value).
  /// boolean — число «да»; numeric — targetValue × 1000.
  int get targetEncoded =>
      type == HabitType.boolean ? freqNum : (targetValue * 1000).round();

  /// Сила привычки — шаг формулы. [previousScore] 0..1.
  static double computeScore(
    double previousScore,
    double frequency,
    double intervalValue,
  ) {
    final multiplier = math.pow(0.5, math.sqrt(frequency) / 13.0) as double;
    var score = previousScore * multiplier + intervalValue * (1 - multiplier);
    return score.clamp(0.0, 1.0);
  }

  HabitConfig copyWith({
    HabitType? type,
    int? freqNum,
    int? freqDen,
    double? targetValue,
    String? unit,
  }) =>
      HabitConfig(
        type: type ?? this.type,
        freqNum: freqNum ?? this.freqNum,
        freqDen: freqDen ?? this.freqDen,
        targetValue: targetValue ?? this.targetValue,
        unit: unit ?? this.unit,
      );
}

// ── JSON-кодек ────────────────────────────────────────────────────────────

Map<String, Object?> _configToMap(HabitConfig c) => {
  'type': c.type.name,
  'fn': c.freqNum,
  'fd': c.freqDen,
  if (c.type == HabitType.numeric) ...{
    'tv': c.targetValue,
    if (c.unit.isNotEmpty) 'unit': c.unit,
  },
};

HabitConfig? habitConfigFromJson(String json) {
  try {
    final m = jsonDecode(json) as Map<String, dynamic>;
    return HabitConfig(
      type: m['type'] == 'numeric'
          ? HabitType.numeric
          : HabitType.boolean,
      freqNum: (m['fn'] as num).toInt(),
      freqDen: (m['fd'] as num).toInt(),
      targetValue: (m['tv'] as num?)?.toDouble() ?? 0,
      unit: m['unit'] as String? ?? '',
    );
  } catch (_) {
    return null;
  }
}

String habitConfigToJson(HabitConfig c) => jsonEncode(_configToMap(c));

// ── Расчёты из истории ────────────────────────────────────────────────────

/// Одна отметка истории в расчётах: дата, ЗА которую отметка (без
/// времени), закодированное значение.
class HabitMark {
  const HabitMark({required this.date, required this.value});

  final DateTime date; // только год/месяц/день
  final int value; // 1 = пропуск, 2 = да, numeric ×1000
}

/// Расшифровка value для показа: boolean — null/да/пропуск;
/// numeric — исходное число (1500 → 1.5).
({bool isDone, bool isSkip, double numericValue}) decodeValue(
  HabitConfig c,
  int value,
) {
  if (c.type == HabitType.boolean) {
    return (isDone: value == 2, isSkip: value == 1, numericValue: 0);
  }
  return (
    isDone: value >= c.targetEncoded && c.targetEncoded > 0,
    isSkip: false,
    numericValue: value / 1000.0,
  );
}

// ── Данные для статистики (фаза 2) ───────────────────────────────────────

/// Дата, зажатая в жизнь привычки: раньше создания — создание, позже
/// сегодня — сегодня. Границы окон heatmap и графиков не выпадают за
/// пределы существующих дней; время отбрасывается.
DateTime createdOrToday(DateTime createdAt, DateTime day, {DateTime? now}) {
  now ??= DateTime.now();
  final d = DateTime(day.year, day.month, day.day);
  final lo = DateTime(createdAt.year, createdAt.month, createdAt.day);
  final hi = DateTime(now.year, now.month, now.day);
  if (d.isBefore(lo)) return lo;
  if (d.isAfter(hi)) return hi;
  return d;
}

/// Данные heatmap: по элементу на КАЖДЫЙ день жизни привычки — от
/// создания до сегодня включительно. value — закодированная отметка
/// дня: 0 = отметки нет, 1 = пропуск, 2 = «да», numeric × 1000.
/// Конфиг не нужен: значение дня самодостаточно, расшифровка —
/// decodeValue. Отметки раньше создания и позже «сейчас» — не входят.
List<({DateTime day, int value})> heatmapData(
  DateTime createdAt,
  List<HabitMark> marks, {
  DateTime? now,
}) {
  now ??= DateTime.now();
  final byDay = <DateTime, int>{
    for (final mk in marks)
      DateTime(mk.date.year, mk.date.month, mk.date.day): mk.value,
  };
  final start = DateTime(createdAt.year, createdAt.month, createdAt.day);
  final today = DateTime(now.year, now.month, now.day);
  final count = today.difference(start).inDays;
  final result = <({DateTime day, int value})>[];
  for (var i = 0; i <= count; i++) {
    final day = start.add(Duration(days: i));
    result.add((day: day, value: byDay[day] ?? 0));
  }
  return result;
}

// ── Индекс отметок для быстрой заливки ленты ─────────────────────────────

/// Индекс истории отметок: одним проходом строит всё, что нужно для
/// уровня клетки, — чтобы лента не ходила по всей истории на каждую
/// клетку. До индекса уровень клетки (квота интервала) пересчитывал
/// все отметки: ~50 видимых клеток × тысячи отметок на каждый кадр
/// перетаскивания — многолетние привычки тормозили.
///
/// Даты нормализуются (без времени, UI_RULES §2):
///  - byDay: день → значение отметки (при дубле дня побеждает
///    последняя — как было в habitDayLevel);
///  - gridStart: сетка интервалов — min(дата создания, самая ранняя
///    отметка): отметка задним числом раньше создания расширяет
///    историю назад (согласовано 2026-10-25);
///  - doneCounts / sumsEncoded: номер интервала → квота (boolean —
///    число «да»; numeric — сумма значений ×1000).
class HabitMarksIndex {
  /// День (без времени) → значение отметки; нет записи — нет отметки.
  final Map<DateTime, int> byDay;

  /// Сетка интервалов: min(дата создания, самая ранняя отметка).
  final DateTime gridStart;

  /// Номер интервала → число «да» (boolean, value == 2).
  final Map<int, int> doneCounts;

  /// Номер интервала → сумма значений ×1000 (numeric, value > 1).
  final Map<int, int> sumsEncoded;

  HabitMarksIndex._({
    required this.byDay,
    required this.gridStart,
    required this.doneCounts,
    required this.sumsEncoded,
  });

  /// Построение одним проходом по отметкам. Конфиг нужен для вида
  /// квот (boolean/numeric) и длины интервала freqDen.
  factory HabitMarksIndex.build(
    HabitConfig config,
    DateTime createdAt,
    List<HabitMark> marks,
  ) {
    final Map<DateTime, int> byDay = <DateTime, int>{};
    DateTime? earliest;
    for (final HabitMark m in marks) {
      final DateTime md = DateTime(m.date.year, m.date.month, m.date.day);
      byDay[md] = m.value;
      if (earliest == null || md.isBefore(earliest)) earliest = md;
    }
    DateTime start = DateTime(createdAt.year, createdAt.month, createdAt.day);
    if (earliest != null && earliest.isBefore(start)) start = earliest;

    final bool numeric = config.type == HabitType.numeric;
    final int freqDen = config.freqDen;
    final Map<int, int> doneCounts = <int, int>{};
    final Map<int, int> sumsEncoded = <int, int>{};
    // Дни отметок не бывают левее start (он — минимум создания и самой
    // ранней отметки), поэтому номера интервалов неотрицательны.
    for (final MapEntry<DateTime, int> e in byDay.entries) {
      final int idx = e.key.difference(start).inDays ~/ freqDen;
      if (numeric) {
        if (e.value > 1) {
          sumsEncoded[idx] = (sumsEncoded[idx] ?? 0) + e.value;
        }
      } else if (e.value == 2) {
        doneCounts[idx] = (doneCounts[idx] ?? 0) + 1;
      }
    }
    return HabitMarksIndex._(
      byDay: byDay,
      gridStart: start,
      doneCounts: doneCounts,
      sumsEncoded: sumsEncoded,
    );
  }
}

/// Уровень клетки по готовому индексу — O(1), без прохода по истории.
/// Поведение дословно как у habitDayLevel — он и написан через эту
/// версию, поэтому существующие тесты habitDayLevel покрывают и её.
int habitDayLevelFast(
  HabitConfig config,
  HabitMarksIndex index,
  DateTime day,
  DateTime today,
) {
  final DateTime d = DateTime(day.year, day.month, day.day);
  final DateTime today0 = DateTime(today.year, today.month, today.day);

  // Выполнено / частично — по значению самого дня.
  final int? value = index.byDay[d];
  if (value == 2 && config.type != HabitType.numeric) return 3;
  if (config.type == HabitType.numeric && value != null && value > 1) {
    return value >= config.targetValue * 1000 ? 3 : 2;
  }

  // Отметки нет (или «пропуск» = «нет отметки»): решает периодичность.
  if (config.freqNum >= config.freqDen) return 0;

  // Сетка интервалов: от создания или самой ранней отметки — что раньше.
  final DateTime start = index.gridStart;
  if (d.isBefore(start)) return 0;

  final int freqDen = config.freqDen;
  final int idx = d.difference(start).inDays ~/ freqDen;
  final DateTime pEnd =
      DateTime(start.year, start.month, start.day + (idx + 1) * freqDen);

  // Интервал ещё открыт — пропуск пока разрешён.
  if (pEnd.isAfter(today0)) return 1;

  // Интервал закрыт: бледная только при выполненной квоте интервала.
  if (config.type == HabitType.numeric) {
    if (config.targetValue <= 0) return 0;
    final int sum = index.sumsEncoded[idx] ?? 0;
    return sum >= config.targetValue * 1000 ? 1 : 0;
  }
  if (config.freqNum <= 0) return 0;
  final int done = index.doneCounts[idx] ?? 0;
  return done >= config.freqNum ? 1 : 0;
}

/// Уровень заливки клетки истории за один день (UI_RULES §3).
///
///   3 — выполнено: boolean «да» или числовое значение ≥ цели (план
///       интервала можно закрыть и одним днём);
///   2 — частично: числовое 0 < значение < цели — только у числовых;
///   1 — «периодичность позволяет пропуск»: отметки нет («не выполнил» =
///       «нет отметки», без исключений), и либо интервал ещё ОТКРЫТ
///       («7 дней не прошло»), либо его квота уже ВЫПОЛНЕНА («1 раз в
///       неделю сделали» — остальные дни можно пропустить); и freqNum <
///       freqDen (ежедневная бледных не имеет);
///   0 — пусто: интервал закрыт, квота не выполнена (или ежедневная).
///
/// Сетка интервалов — от min(дата создания, самая ранняя отметка):
/// отметка задним числом раньше создания расширяет историю назад, её
/// интервал тоже получает бледную заливку. «Пропуск» (value 1) в квоту
/// не идёт и на заливку не влияет. На силу/серии не влияет — только
/// отображение (согласовано 2026-10-25).
int habitDayLevel(
  HabitConfig config,
  DateTime createdAt,
  List<HabitMark> marks,
  DateTime day,
  DateTime today,
) {
  // Тот же уровень, что и раньше, — через индекс и быструю версию:
  // один проход по отметкам вместо прохода на каждую клетку. Лента
  // истории вызывает habitDayLevelFast напрямую и строит индекс один
  // раз при смене отметок/конфига, а не на каждый кадр. Поведение
  // дословно прежнее (формально: дубли отметок одного дня — в базе
  // невозможны, одна строка на день, — индекс их дедуплицирует).
  return habitDayLevelFast(
    config,
    HabitMarksIndex.build(config, createdAt, marks),
    day,
    today,
  );
}

/// Следующее значение boolean-отметки по тапу в СПИСКЕ задач:
/// нет → «да» → «пропуск» → нет. Мини-история в строке показывает
/// символы ✓/−/пусто — цикл удобнее диалога. В редакторе тот же тап
/// открывает диалог (habit_history.editHabitMark): клетка ленты
/// показывает число месяца, состояний не видно. Согласовано 2026-10-25.
int? nextBooleanMark(int? value) {
  if (value == 2) return 1; // «да» → «пропуск»
  if (value == 1) return null; // «пропуск» → нет
  return 2; // нет (и любое мусорное) → «да»
}