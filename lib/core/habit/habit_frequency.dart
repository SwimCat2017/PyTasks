// ─────────────────────────────────────────────────────────────────────────
// habit_frequency.dart — частота привычки по дням недели (блок «Частота»)
//
// Переписано с Loop Habit Tracker (EntryList.computeWeekdayFrequency,
// Dates.countWeekdayOccurrencesInMonth) на рельсы этого проекта:
//  - неделя с понедельника (UI_RULES §2): индекс дня 0 = пн ... 6 = вс
//    (в оригинале счётчики начинались с субботы — внутренний порядок
//    uhabits, наружу не выставлялся);
//  - вклад отметки: boolean — «да» (value = 2) даёт 1; numeric —
//    сумма значений (value × 1000, как везде); пропуск (value = 1) и
//    пустота вклада не дают (согласовано);
//  - даты нормализуются (год/месяц/день, без времени); дубль дня —
//    побеждает последняя отметка (как HabitMarksIndex; в базе одной
//    строки на день дубли невозможны).
//
// КАРТА ЧАСТОТЫ: ключ — ПЕРВОЕ число месяца, значение — 7 счётчиков
// по дняям недели. Месяц, где были только пропуски, всё равно есть в
// карте (массив нулей) — как в оригинале. Отметки раньше даты
// создания считаются: функция про создание не знает, диапазон
// столбцов решает UI (месяц min(создание, ранняя отметка) — как у
// ленты «Календарь»).
//
// ЗНАМЕНАТЕЛЬ КРУЖКА: boolean — сколько раз день недели встречается в
// месяце (weekdayOccurrencesInMonth; текущий месяц неполный —
// знаменатель полный, как в оригинале); numeric — максимум счётчика
// по всей истории (maxWeekdayFrequency, не меньше 1), чтобы кружки
// были сравнимы между месяцами.
// ─────────────────────────────────────────────────────────────────────────

import 'habit_config.dart';

/// Первое число месяца этой даты (день и время отбрасываются).
DateTime monthStartOf(DateTime day) => DateTime(day.year, day.month, 1);

/// Сколько раз каждый день недели встречается в месяце [monthStart]
/// (подойдёт любой день месяца — нормализуется к первому числу).
/// Индекс 0 — понедельник ... 6 — воскресенье (UI_RULES §2). Сумма
/// счётчиков — число дней месяца (28–31).
List<int> weekdayOccurrencesInMonth(DateTime monthStart) {
  final DateTime first = monthStartOf(monthStart);
  // День 0 следующего месяца = последний день этого (конструктор
  // нормализует переполнение месяца и года).
  final int daysInMonth = DateTime(first.year, first.month + 1, 0).day;
  final int offset = first.weekday - 1; // 1-е число: 0 = пн
  final List<int> freq = List<int>.filled(7, 0);
  for (var day = 0; day < daysInMonth; day++) {
    freq[(offset + day) % 7]++;
  }
  return freq;
}

/// Карта частоты: первое число месяца → 7 счётчиков вклада по дняям
/// недели (0 = пн). Один проход по отметкам (дубли дней схлопываются
/// заранее). [config] решает вид вклада: boolean — каждое «да»
/// (value = 2) прибавляет 1; numeric — прибавляется значение (×1000);
/// пропуск (value = 1) и пустые дни — без вклада.
Map<DateTime, List<int>> weekdayFrequency(
  HabitConfig config,
  List<HabitMark> marks,
) {
  // День → значение; дубль дня — побеждает последняя (как
  // HabitMarksIndex).
  final Map<DateTime, int> byDay = <DateTime, int>{};
  for (final HabitMark m in marks) {
    byDay[DateTime(m.date.year, m.date.month, m.date.day)] = m.value;
  }

  final bool numeric = config.type == HabitType.numeric;
  final Map<DateTime, List<int>> map = <DateTime, List<int>>{};
  for (final MapEntry<DateTime, int> e in byDay.entries) {
    final DateTime month = monthStartOf(e.key);
    List<int>? counts = map[month];
    if (counts == null) {
      counts = List<int>.filled(7, 0);
      map[month] = counts;
    }
    final int value = e.value;
    if (numeric) {
      // value = 1 — пропуск (числовые пропуски в диалоге не пишутся,
      // но защита та же, что везде).
      if (value > 1) counts[e.key.weekday - 1] += value;
    } else if (value == 2) {
      counts[e.key.weekday - 1] += 1;
    }
  }
  return map;
}

/// Максимум счетчика по всей карте частоты, не меньше 1 — знаменатель
/// масштаба кружков numeric-привычек (нулевой максимум не делит).
int maxWeekdayFrequency(Map<DateTime, List<int>> frequency) {
  var max = 1;
  for (final List<int> counts in frequency.values) {
    for (final int v in counts) {
      if (v > max) max = v;
    }
  }
  return max;
}