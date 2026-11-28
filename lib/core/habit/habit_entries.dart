// ─────────────────────────────────────────────────────────────────────────
// habit_entries.dart — вычисленные записи привычки (порт EntryList из
// Loop Habit Tracker): интервалы «да», YES_AUTO и флаги выполнения
//
// СМЕНА СЕМАНТИКИ «ВЫПОЛНЕН/НЕ ВЫПОЛНЕН» (согласовано — «как в Loop»):
//  - булевы: интервалы частоты строятся ОТ ОТМЕТОК, а не сеткой freqDen
//    дней от создания. Окно: i-е «да» (список новее-раньше) назад до
//    (numerator)-го «да»; окно короче размера частоты → интервал
//    [begin, begin + size − 1]. Затем наложившиеся интервалы
//    придвигаются к прошлому (snapIntervalsTogether) — дыры убираются,
//    непрерывность «выполненных» дней максимизируется. Дни внутри
//    удовлетворённого интервала без отметки получают YES_AUTO («не
//    делал, но и не требовалось»). День выполнен ⇔ значение — не NO и
//    не UNKNOWN: «да», YES_AUTO и «пропуск» считаются выполнением.
//    Месячная частота (den 30/31) — интервал длиной РЕАЛЬНОГО месяца
//    (закончился — следующего), не «30 дней»;
//  - числовые: копия отметок + плотнение UNKNOWN от якоря;
//    «выполнен» — по КАЛЕНДАРНОМУ периоду (den ≤ 1 — день, den ≤ 7 —
//    неделя с понедельника, иначе месяц): сумма значений ≥ цель,
//    уменьшенная на дневную долю за каждый «пропуск» (max(0, …)).
//    Флаг ставится всем записям периода — дням без отметки тоже.
//
// Слой НЕ ХРАНИТСЯ: чистая функция из хранимых отметок, пересчёт при
// каждом обращении (правки задним числом и отмена бесплатны, БД и
// старые данные не меняются). Коды значений — как Entry в Loop:
// unknown −1, no 0, yesAuto 1, yesManual 2, skip 3. НЕ путать с
// ХРАНИМЫМИ отметками (1 = пропуск, 2 = «да», numeric ×1000) — перевод
// на границе: хранимый 1 → skip(3), 2 → yesManual(2), числовое
// значение проходит как есть.
//
// Отличия от оригинала (смысл не меняют):
//  - записи не старше сегодня: интервалы Loop заглядывают в будущее,
//    но серии и карточки читают только ≤ сегодня; чистый пересчёт
//    продлит интервал сам, когда день наступит;
//  - плотнение числовых — от якоря min(создание, ранняя отметка), не
//    от первой записи: периоды раньше первой отметки дают ту же сумму
//    0 < цели (расхождение лишь при вырожденной цели 0 — у Loop
//    «выполнено» тогда получал только сегодняшний день);
//  - AT_MOST не портируем (согласовано) — только AT_LEAST.
//
// ПОТРЕБИТЕЛИ СЛОЯ: сила — dailyStrength (habit_score.dart, скользящее
// окно по этим записям), серии — habit_streaks.dart (прогоны
// completed), кольцо строки задачи — habitStrengthToday.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'habit_config.dart';

DateTime _day(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

/// Дата + k дней арифметикой конструктора — нормализует переполнение
/// месяца/года и не зависит от перевода часов.
DateTime _plusDays(DateTime d, int k) => DateTime(d.year, d.month, d.day + k);

/// Число дней месяца этой даты.
int _monthLength(DateTime d) => DateTime(d.year, d.month + 1, 0).day;

/// Коды значений ВЫЧИСЛЕННОЙ записи — порт Entry из Loop Habit Tracker.
class EntryValues {
  EntryValues._();

  /// Данных нет: день без записи.
  static const int unknown = -1;

  /// «Не сделал» (у нас не хранится — день без отметки).
  static const int no = 0;

  /// «Не делал, но и не требовалось» — день внутри удовлетворённого
  /// интервала частоты (только булевы; вычисляется, не хранится).
  static const int yesAuto = 1;

  /// «Да» — хранимая отметка (в базе value = 2).
  static const int yesManual = 2;

  /// «Пропуск» — хранимая отметка (в базе value = 1).
  static const int skip = 3;
}

/// Одна вычисленная запись: день, значение (EntryValues) и флаг
/// «день/период выполнен» — его читают серии (A3) и UI (B).
class HabitEntry {
  const HabitEntry({
    required this.day,
    required this.value,
    required this.completed,
  });

  final DateTime day;

  final int value;

  final bool completed;
}

/// Вычисленные записи: карта известных дней + якорь истории.
class HabitEntries {
  HabitEntries._({required this.byDay, required this.anchor});

  /// Известные дни (UNKNOWN не хранится — неизвестность видна через
  /// entryAt). Ключи нормализованы (год/месяц/день, без времени).
  final Map<DateTime, HabitEntry> byDay;

  /// Якорь истории: min(дата создания, ранняя отметка) — как у ленты,
  /// «Истории» и «Частоты».
  final DateTime anchor;

  /// Запись дня — O(1); неизвестный день → (unknown, completed=false).
  HabitEntry entryAt(DateTime day) =>
      byDay[_day(day)] ??
      HabitEntry(
        day: _day(day),
        value: EntryValues.unknown,
        completed: false,
      );
}

/// Вычисленные записи привычки — порт EntryList.recomputeFrom +
/// recomputeCompletion (Habit.recompute) из Loop Habit Tracker.
/// Частота нормализуется как Frequency.init в Loop: num = den → 1/1.
HabitEntries computeHabitEntries(
  HabitConfig config,
  DateTime createdAt,
  List<HabitMark> marks, {
  DateTime? now,
}) {
  final DateTime today = _day(now ?? DateTime.now());

  // Хранимые отметки → слой оригинала (коды Loop); дубль дня —
  // побеждает последняя (как везде в проекте).
  final Map<DateTime, int> original = <DateTime, int>{};
  final bool numeric = config.type == HabitType.numeric;
  for (final HabitMark m in marks) {
    final DateTime d = _day(m.date);
    if (numeric) {
      original[d] = m.value == 1 ? EntryValues.skip : m.value;
    } else {
      original[d] = m.value == 1 ? EntryValues.skip : EntryValues.yesManual;
    }
  }

  // Частота: нормализация + защита от мусора (диалог такого не пишет).
  int numerator = config.freqNum;
  int denominator = config.freqDen;
  if (numerator == denominator || denominator < 1) {
    numerator = 1;
    denominator = 1;
  }
  if (numerator < 1) numerator = 1;

  // Якорь истории; создание «в будущем» (перевёрнутые часы) — данных нет.
  DateTime anchor = _day(createdAt);
  for (final DateTime d in original.keys) {
    if (d.isBefore(anchor)) anchor = d;
  }
  if (today.isBefore(anchor)) {
    return HabitEntries._(byDay: <DateTime, HabitEntry>{}, anchor: anchor);
  }

  final Map<DateTime, HabitEntry> computed = <DateTime, HabitEntry>{};
  if (numeric) {
    _computeNumeric(computed, original, config, denominator, anchor, today);
  } else {
    _computeBoolean(computed, original, numerator, denominator, today);
  }
  return HabitEntries._(byDay: computed, anchor: anchor);
}

// ── Булевы: интервалы «от отметок» + YES_AUTO ────────────────────────────

void _computeBoolean(
  Map<DateTime, HabitEntry> computed,
  Map<DateTime, int> original,
  int numerator,
  int denominator,
  DateTime today,
) {
  // «Да» новее-раньше — как getKnown() в Loop: порядок нужен
  // buildIntervals и snapIntervalsTogether.
  final List<DateTime> yesDays = <DateTime>[
    for (final MapEntry<DateTime, int> e in original.entries)
      if (e.value == EntryValues.yesManual) e.key,
  ]..sort((DateTime a, DateTime b) => b.compareTo(a));

  final List<_Interval> intervals =
      _buildIntervals(numerator, denominator, yesDays);
  _snapIntervalsTogether(intervals);
  final Map<DateTime, int> values =
      _buildEntriesFromIntervals(original, intervals);

  for (final MapEntry<DateTime, int> e in values.entries) {
    if (e.key.isAfter(today)) continue; // будущее не вычисляем
    if (e.value == EntryValues.unknown) continue; // UNKNOWN не храним
    computed[e.key] = HabitEntry(
      day: e.key,
      value: e.value,
      // «да», YES_AUTO и «пропуск» — выполнены (как в Loop).
      completed:
          e.value != EntryValues.no && e.value != EntryValues.unknown,
    );
  }
}

/// Порт EntryList.Interval: [begin, end] — дни YES_AUTO; center —
/// «да», замыкающее окно из numerator отметок.
class _Interval {
  _Interval(this.begin, this.center, this.end);

  DateTime begin;
  DateTime center;
  DateTime end;
}

/// Порт EntryList.buildIntervals: окно от i-го «да» (новее-раньше)
/// назад до (numerator)-го; окно короче размера частоты → интервал от
/// старшего края окна вперёд на size дней. Месячная частота — длина
/// реального месяца (begin — последний день → следующего месяца).
List<_Interval> _buildIntervals(
  int numerator,
  int denominator,
  List<DateTime> yesDays,
) {
  final List<_Interval> intervals = <_Interval>[];
  for (var i = numerator - 1; i < yesDays.length; i++) {
    final DateTime begin = yesDays[i];
    final DateTime center = yesDays[i - numerator + 1];
    var size = denominator;
    if (denominator == 30 || denominator == 31) {
      size = begin.day == _monthLength(begin)
          ? _monthLength(DateTime(begin.year, begin.month + 1, 1))
          : _monthLength(begin);
    }
    if (center.difference(begin).inDays < size) {
      intervals.add(_Interval(begin, center, _plusDays(begin, size - 1)));
    }
  }
  return intervals;
}

/// Порт EntryList.snapIntervalsTogether: со второго по новизне
/// интервала старшие придвигаются назад (begin/end скользят, center
/// неподвижен), убирая наложения и максимизируя непрерывность.
/// Список — новее-раньше; мутируется.
void _snapIntervalsTogether(List<_Interval> intervals) {
  for (var i = 1; i < intervals.length; i++) {
    final _Interval curr = intervals[i]; // старше
    final _Interval next = intervals[i - 1]; // новее
    // curr.end не раньше next.begin (наложение) → сдвиг назад.
    final int gapNextToCurrent = curr.end.difference(next.begin).inDays;
    final int gapCenterToEnd = curr.end.difference(curr.center).inDays;
    if (gapNextToCurrent >= 0) {
      final int shift = math.min(gapCenterToEnd, gapNextToCurrent + 1);
      intervals[i] = _Interval(
        _plusDays(curr.begin, -shift),
        curr.center,
        _plusDays(curr.end, -shift),
      );
    }
  }
}

/// Порт EntryList.buildEntriesFromInterval: диапазон = отметки ∪
/// интервалы; всем дням unknown, дням интервалов yesAuto, поверх —
/// оригинал (побеждает, если день был unknown или значение skip /
/// yesManual; иначе остаётся yesAuto).
Map<DateTime, int> _buildEntriesFromIntervals(
  Map<DateTime, int> original,
  List<_Interval> intervals,
) {
  if (original.isEmpty) return <DateTime, int>{};
  DateTime from = original.keys.first;
  DateTime to = original.keys.first;
  for (final DateTime d in original.keys) {
    if (d.isBefore(from)) from = d;
    if (d.isAfter(to)) to = d;
  }
  for (final _Interval iv in intervals) {
    if (iv.begin.isBefore(from)) from = iv.begin;
    if (iv.end.isAfter(to)) to = iv.end;
  }
  final Map<DateTime, int> result = <DateTime, int>{};
  for (DateTime d = from; !d.isAfter(to); d = _plusDays(d, 1)) {
    result[d] = EntryValues.unknown;
  }
  for (final _Interval iv in intervals) {
    for (DateTime d = iv.begin; !d.isAfter(iv.end); d = _plusDays(d, 1)) {
      result[d] = EntryValues.yesAuto;
    }
  }
  for (final MapEntry<DateTime, int> e in original.entries) {
    result[e.key] =
        (result[e.key] == EntryValues.unknown ||
                e.value == EntryValues.skip ||
                e.value == EntryValues.yesManual)
            ? e.value
            : EntryValues.yesAuto;
  }
  return result;
}

// ── Числовые: completed по календарному периоду ───────────────────────────

void _computeNumeric(
  Map<DateTime, HabitEntry> computed,
  Map<DateTime, int> original,
  HabitConfig config,
  int denominator,
  DateTime anchor,
  DateTime today,
) {
  // Копия отметок (будущее — мимо) + плотнение UNKNOWN от якоря до
  // сегодня: каждый день ряда известен, completed ставится по периоду.
  for (final MapEntry<DateTime, int> e in original.entries) {
    if (e.key.isAfter(today)) continue;
    computed[e.key] =
        HabitEntry(day: e.key, value: e.value, completed: false);
  }
  for (DateTime d = anchor; !d.isAfter(today); d = _plusDays(d, 1)) {
    computed.putIfAbsent(
      d,
      () => HabitEntry(day: d, value: EntryValues.unknown, completed: false),
    );
  }

  // Период выполнимости (periodStart в Loop): den ≤ 1 — день,
  // den ≤ 7 — календарная неделя с понедельника, иначе — месяц.
  final int periodLength =
      denominator <= 1 ? 1 : (denominator <= 7 ? 7 : 30);
  final double dailyTarget = config.targetValue / denominator;
  final double baseTarget = denominator == periodLength
      ? config.targetValue
      : dailyTarget * periodLength;

  final Map<DateTime, List<HabitEntry>> periods =
      <DateTime, List<HabitEntry>>{};
  for (final HabitEntry e in computed.values) {
    (periods[_periodStart(e.day, denominator)] ??= <HabitEntry>[]).add(e);
  }

  for (final MapEntry<DateTime, List<HabitEntry>> pe in periods.entries) {
    double sum = 0;
    int skipped = 0;
    for (final HabitEntry e in pe.value) {
      if (e.value == EntryValues.skip) {
        skipped++; // пропуск: вклад 0, но снимает дневную долю с цели
      } else {
        sum += math.max(0, e.value); // UNKNOWN(−1) → 0
      }
    }
    final double target =
        math.max(0.0, baseTarget - dailyTarget * skipped);
    final bool met = sum / 1000.0 >= target; // AT_LEAST
    for (final HabitEntry e in pe.value) {
      computed[e.day] =
          HabitEntry(day: e.day, value: e.value, completed: met);
    }
  }
}

DateTime _periodStart(DateTime day, int denominator) {
  if (denominator <= 1) return _day(day);
  if (denominator <= 7) {
    // Календарная неделя с понедельника (UI_RULES §2).
    return DateTime(day.year, day.month, day.day - (day.weekday - 1));
  }
  return DateTime(day.year, day.month, 1);
}