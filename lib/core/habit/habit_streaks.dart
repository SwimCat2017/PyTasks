// ─────────────────────────────────────────────────────────────────────────
// habit_streaks.dart — лучшие серии привычки (блок «Лучшие серии»)
//
// Серии — ИЗ ВЫЧИСЛЕННЫХ ЗАПИСЕЙ: порт StreakList.recompute из Loop
// Habit Tracker (согласовано: «как в Loop», числа меняются). Серия =
// подряд КАЛЕНДАРНЫЕ дни с completed = true (слой habit_entries.dart):
//  - «да» и YES_AUTO (достройка интервалов частоты) — выполненные дни;
//  - «пропуск» — ТОЖЕ выполненный день и серию НЕ рвёт (Loop:
//    completed = значение не NO и не UNKNOWN);
//  - квота интервала не нужна: два «да» подряд при 3/7 — серия из
//    двух дней (серии — про подряд выполненные дни, не про квоту);
//  - живой хвост: удовлетворённый интервал красит дни вплоть до
//    сегодня — серия сама дотягивается до сегодняшнего дня и будет
//    расти, когда наступят следующие (записи ≤ сегодня);
//  - старт серии может уйти ЛЕВЕЕ якоря и даты создания: сдвиг
//    наложений придвигает интервалы в прошлое (snapIntervalsTogether),
//    Loop начинает серии со старейшей вычисленной записи — мы так же.
//
// ДЛИНА — в днях, начало..конец включительно (единая шкала, как в
// Loop). ПОРЯДОК: топ-limit по длине (при равенстве — новее), показ —
// новые сверху (как getBest в Loop). Отметки позже сегодня не
// учитываются — слой записей их не вычисляет.
// ─────────────────────────────────────────────────────────────────────────

import 'habit_config.dart';
import 'habit_entries.dart';

DateTime _day(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

/// Дата + k дней арифметикой конструктора — нормализует переполнение.
DateTime _plusDays(DateTime d, int k) => DateTime(d.year, d.month, d.day + k);

/// Одна серия: подряд дни с completed = true. Даты — только
/// год/месяц/день. Живая серия заканчивается сегодня.
class HabitStreak {
  const HabitStreak({required this.start, required this.end});

  /// Первый день серии.
  final DateTime start;

  /// Последний день серии (у живой — сегодня).
  final DateTime end;

  /// Длина в днях, начало..конец включительно.
  int get lengthDays => end.difference(start).inDays + 1;
}

/// Лучшие серии привычки: [limit] самых длинных (при равенстве —
/// новее), порядок показа — новые сверху. Выполненных дней нет —
/// пустой список.
List<HabitStreak> habitStreaks(
  HabitConfig config,
  DateTime createdAt,
  List<HabitMark> marks, {
  DateTime? now,
  int limit = 10,
}) {
  now ??= DateTime.now();
  final DateTime today = _day(now);

  // Записи — вычисленный слой; будущие дни слоем не вычисляются.
  final HabitEntries entries =
      computeHabitEntries(config, createdAt, marks, now: now);
  if (entries.byDay.isEmpty) return const <HabitStreak>[];

  // Старт — старейшая вычисленная запись (from в Habit.recompute):
  // сдвиг наложений уводит интервалы левее якоря, Loop считает эти
  // дни в серии. Записей новее сегодня не бывает.
  DateTime oldest = entries.byDay.keys.first;
  for (final DateTime k in entries.byDay.keys) {
    if (k.isBefore(oldest)) oldest = k;
  }

  // Прогоны подряд идущих выполненных дней (StreakList.recompute).
  final List<HabitStreak> all = <HabitStreak>[];
  DateTime? runStart;
  DateTime? runEnd;
  for (DateTime d = oldest; !d.isAfter(today); d = _plusDays(d, 1)) {
    if (entries.entryAt(d).completed) {
      if (runStart == null) {
        runStart = d;
      }
      runEnd = d;
    } else if (runStart != null) {
      all.add(HabitStreak(start: runStart, end: runEnd!));
      runStart = null;
      runEnd = null;
    }
  }
  if (runStart != null) {
    all.add(HabitStreak(start: runStart, end: runEnd!));
  }

  // Топ по длине (при равенстве — новее), показ — новые сверху.
  final List<HabitStreak> best = List<HabitStreak>.of(all)
    ..sort((HabitStreak a, HabitStreak b) {
      final int byLength = b.lengthDays.compareTo(a.lengthDays);
      if (byLength != 0) return byLength;
      return b.end.compareTo(a.end);
    });
  return best.take(limit).toList()
    ..sort((HabitStreak a, HabitStreak b) => b.end.compareTo(a.end));
}