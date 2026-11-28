// ─────────────────────────────────────────────────────────────────────────
// habit_score.dart — данные графика «Результат»: средняя сила привычки
// по календарным бакетам (день / неделя / месяц / квартал / год)
//
// СИЛА — СКОЛЬЗЯЩЕЕ ОКНО ПО ВЫЧИСЛЕННЫМ ЗАПИСЯМ: порт ScoreList.recompute
// из Loop Habit Tracker (согласовано: «как в Loop», расчётные цифры
// меняются — старая семантика интервалов уходит):
//  - по-дневный проход от якоря min(создание, ранняя отметка) до сегодня;
//    окно последних den НЕ-пропускных записей; вклад окна:
//      boolean — число «да» (YES_MANUAL) в окне / num,
//      numeric — сумма значений (÷1000) / цель,
//    pct = min(1, …) → шаг формулы score = prev·mult + pct·(1−mult),
//    mult = 0.5^(√freq/13) — тот же, что всегда;
//  - сглаживание расписаний (Loop): не-ежедневная БУЛЕВА — окно и цель
//    удваиваются: у 1/7 два «да» в 14 днях дают 100 %, одно «да» — 50 %;
//    частота в mult — исходная (1/7), не удвоенная; числовые НЕ удваиваются;
//  - «пропуск» (skip) НЕ шагает формулу и НЕ занимает слот окна — сила
//    переносится на день пропуска без затухания;
//  - UNKNOWN и YES_AUTO занимают слот с нулевым вкладом и вытесняют
//    старые записи из окна — редкие «да» постепенно вымываются;
//  - числовые: цель ≤ 0 — pct 1 (вырожденный конфиг; диалог такого не
//    пишет; поведение AT_LEAST из Loop).
//
// Отличия от оригинала (на числа после якоря не влияют):
//  - ряд — от ЯКОРЯ, не от старейшей записи: дни левее якоря (сдвиг
//    интервалов назад) дали бы те же числа — вклад окна на них нулевой;
//    зато график стартует с общей для ленты и «Истории» границы;
//  - записи не новее сегодня: Loop считает на 30 дней вперёд, но
//    прочитываются значения ≤ сегодня (как в habit_entries.dart).
//
// БАКЕТЫ — КАЛЕНДАРНЫЕ, те же, что у столбиков «Истории»
// (bucketStartOf / nextBucketStart, неделя с понедельника, UI_RULES §2);
// значение — СРЕДНЕЕ силы по дням (как average() в оригинале), текущий
// неполный бакет — по имеющимся дням. Ряд сплошной, пустых бакетов нет.
//
// ШАГ B сделан: кольцо силы в строке задачи читает
// habitStrengthToday — последнюю точку этой серии (dailyStrength);
// старой habitStrength из habit_config.dart больше нет.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'habit_bars.dart' show HabitBarPeriod, bucketStartOf, nextBucketStart;
import 'habit_config.dart';
import 'habit_entries.dart';

DateTime _day(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

/// Дата + k дней арифметикой конструктора — нормализует переполнение
/// месяца/года и не зависит от перевода часов.
DateTime _plusDays(DateTime d, int k) => DateTime(d.year, d.month, d.day + k);

/// По-дневная серия силы: скользящее окно по вычисленным записям —
/// порт ScoreList.recompute (Loop Habit Tracker). Ряд сплошной, от
/// якоря до [now] включительно; время отбрасывается. Создание «в
/// будущем» (перевёрнутые часы) — пустой ряд.
List<({DateTime day, double score})> dailyStrength(
  HabitConfig c,
  DateTime createdAt,
  List<HabitMark> marks, {
  DateTime? now,
}) {
  now ??= DateTime.now();

  // Записи — вычисленный слой (habit_entries.dart): булевым он
  // достраивает YES_AUTO, числовым — плотнит UNKNOWN и ставит completed.
  final HabitEntries entries =
      computeHabitEntries(c, createdAt, marks, now: now);
  final DateTime today = _day(now);
  final DateTime anchor = entries.anchor;
  if (today.isBefore(anchor)) {
    return const <({DateTime day, double score})>[];
  }

  // Частота: нормализация как в computeHabitEntries (Frequency.init:
  // num = den → 1/1) — защита от мусора там же.
  int numerator = c.freqNum;
  int denominator = c.freqDen;
  if (numerator == denominator || denominator < 1) {
    numerator = 1;
    denominator = 1;
  }
  if (numerator < 1) numerator = 1;
  final double freq = numerator / denominator;

  // Сглаживание (ScoreList): не-ежедневная булева — окно вдвое шире,
  // цель вдвое выше. freq в mult — исходная.
  final bool numeric = c.type == HabitType.numeric;
  if (!numeric && freq < 1.0) {
    numerator *= 2;
    denominator *= 2;
  }

  // Проход по дням: окно + скользящая сумма + шаг формулы.
  final List<int> window = <int>[];
  double rollingSum = 0;
  double score = 0;
  final List<({DateTime day, double score})> result =
      <({DateTime day, double score})>[];
  for (DateTime d = anchor; !d.isAfter(today); d = _plusDays(d, 1)) {
    final int value = entries.entryAt(d).value;
    if (value != EntryValues.skip) {
      window.add(value);
      if (window.length > denominator) {
        final int oldest = window.removeAt(0);
        if (numeric) {
          rollingSum -= math.max(0, oldest);
        } else if (oldest == EntryValues.yesManual) {
          rollingSum -= 1;
        }
      }
      if (numeric) {
        rollingSum += math.max(0, value);
        final double pct = c.targetValue > 0
            ? math.min(1.0, rollingSum / 1000.0 / c.targetValue)
            : 1.0;
        score = HabitConfig.computeScore(score, freq, pct);
      } else {
        if (value == EntryValues.yesManual) rollingSum += 1;
        final double pct = math.min(1.0, rollingSum / numerator);
        score = HabitConfig.computeScore(score, freq, pct);
      }
    }
    // Пропуск: окно и сумма не тронуты — сила просто переносится.
    result.add((day: d, score: score));
  }
  return result;
}

/// Сила привычки «сегодня» (0..1) — последняя точка по-дневной серии
/// (ряд кончается сегодня; пустой ряд — создание «в будущем» — 0).
/// Для кольца силы в строке задачи (шаг B): сигнатура совпадает со
/// старой habitStrength из habit_config.dart один в один — перешивка
/// кольца меняет только имя вызова и импорт. Пропуски силу переносят,
/// поэтому день пропуска покажет накопленную силу без затухания.
double habitStrengthToday(
  HabitConfig c,
  DateTime createdAt,
  List<HabitMark> marks, {
  DateTime? now,
}) {
  final List<({DateTime day, double score})> days =
      dailyStrength(c, createdAt, marks, now: now);
  return days.isEmpty ? 0 : days.last.score;
}

/// Бакеты графика «Результат»: сплошной ряд календарных бакетов от
/// первого до текущего; значение — средняя сила дней бакета
/// (текущий неполный — по имеющимся дням, как в оригинале).
/// Пустых бакетов не бывает: дни ряда идут подряд.
List<({DateTime start, double score})> habitScoreBuckets(
  HabitConfig c,
  DateTime createdAt,
  List<HabitMark> marks, {
  required HabitBarPeriod period,
  DateTime? now,
}) {
  final List<({DateTime day, double score})> days =
      dailyStrength(c, createdAt, marks, now: now);
  if (days.isEmpty) return const <({DateTime start, double score})>[];

  // Суммы и счётчики по бакетам одним проходом.
  final Map<DateTime, double> sums = <DateTime, double>{};
  final Map<DateTime, int> counts = <DateTime, int>{};
  for (final ({DateTime day, double score}) d in days) {
    final DateTime b = bucketStartOf(d.day, period);
    sums[b] = (sums[b] ?? 0) + d.score;
    counts[b] = (counts[b] ?? 0) + 1;
  }

  final DateTime first = bucketStartOf(days.first.day, period);
  final DateTime last = bucketStartOf(days.last.day, period);
  final List<({DateTime start, double score})> result =
      <({DateTime start, double score})>[];
  for (DateTime b = first; !b.isAfter(last);
      b = nextBucketStart(b, period)) {
    final int n = counts[b] ?? 0;
    result.add((start: b, score: n == 0 ? 0 : sums[b]! / n));
  }
  return result;
}