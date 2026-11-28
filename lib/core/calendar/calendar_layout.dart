// ─────────────────────────────────────────────────────────────────────────
// calendar_layout.dart — раскладка календаря: недели (weekly) и блоки
// месяцев (monthly). Чистые функции, без Flutter: их проверяют тесты.
//
// WEEKLY. Недели друг под другом, неделя с понедельника. Диапазон — от
// сдвига в неделях: [shift - back .. shift + forward].
// Метка месяца ставится у ПЕРВОЙ недели, чей первый день (понедельник)
// принадлежит этому месяцу, и только один раз на месяц. Год пишется:
//   • у первого видимого месяца (первая метка диапазона);
//   • у января — всегда, независимо от того, первый он или нет.
// Остальные метки — только 'янв'…'дек'.
//
// MONTHLY. Каждый месяц — блок с заголовком «Май 2026» и сеткой 6×7
// (42 дня): первые дни — хвост предыдущего месяца, последние — начало
// следующего. Сдвиг — в месяцах: [shift - back .. shift + forward].
// ─────────────────────────────────────────────────────────────────────────

import 'date_key.dart';

/// Одна неделя weekly-календаря.
class CalendarWeek {
  const CalendarWeek({required this.monday, this.monthLabel});

  /// Понедельник недели.
  final DateTime monday;

  /// Подпись месяца слева от недели; null — месяц уже подписан выше.
  final String? monthLabel;

  /// Семь дней недели, пн…вс.
  List<DateTime> get days =>
      [for (var i = 0; i < 7; i++) addDays(monday, i)];
}

/// Один блок месяца monthly-календаря.
class CalendarMonthBlock {
  const CalendarMonthBlock({
    required this.year,
    required this.month,
    required this.title,
    required this.days,
  });

  final int year;
  final int month;

  /// Заголовок по центру блока: «Май 2026».
  final String title;

  /// Ровно 42 дня (6 строк по 7): от понедельника недели с 1-м числом.
  final List<DateTime> days;

  /// Принадлежит ли день этому месяцу (остальные — «дни другого
  /// месяца»: бледно-серые, слои к ним не применяются).
  bool isInMonth(DateTime day) => day.year == year && day.month == month;
}

/// Недели для weekly-режима. [shift] — сдвиг от текущей недели
/// (в неделях), [back]/[forward] — сколько недель назад/вперёд.
List<CalendarWeek> weeklyWeeks({
  required DateTime today,
  required int shift,
  required int back,
  required int forward,
}) {
  final safeBack = back < 0 ? 0 : back;
  final safeForward = forward < 0 ? 0 : forward;

  final firstMonday = addDays(mondayOf(today), 7 * (shift - safeBack));
  final weeks = <CalendarWeek>[];

  int? lastLabeledMonth;
  var labelIndex = 0;

  for (var i = 0; i <= safeBack + safeForward; i++) {
    final monday = addDays(firstMonday, 7 * i);
    String? label;
    if (monday.month != lastLabeledMonth) {
      final withYear = labelIndex == 0 || monday.month == 1;
      label = monthShortRu[monday.month - 1] +
          (withYear ? ' ${monday.year}' : '');
      lastLabeledMonth = monday.month;
      labelIndex++;
    }
    weeks.add(CalendarWeek(monday: monday, monthLabel: label));
  }
  return weeks;
}

/// Блоки месяцев для monthly-режима. [shift] — сдвиг от текущего месяца
/// (в месяцах), [back]/[forward] — сколько месяцев назад/вперёд.
List<CalendarMonthBlock> monthlyBlocks({
  required DateTime today,
  required int shift,
  required int back,
  required int forward,
}) {
  final safeBack = back < 0 ? 0 : back;
  final safeForward = forward < 0 ? 0 : forward;

  final blocks = <CalendarMonthBlock>[];
  for (var i = -safeBack; i <= safeForward; i++) {
    final (year, month) = _monthWithOffset(today.year, today.month, shift + i);
    blocks.add(_blockOf(year, month));
  }
  return blocks;
}

/// Сколько блоков месяцев помещается в ОДИН ряд шириной [width] при
/// минимальной ширине блока [minBlockWidth] и зазоре [gap] между блоками.
/// Меньше одного не бывает; нечисловая или неположительная ширина — один.
int monthColumnsFit({
  required double width,
  required double minBlockWidth,
  required double gap,
}) {
  if (!width.isFinite || width <= 0) return 1;
  final double safeMin = minBlockWidth <= 0 ? 1 : minBlockWidth;
  final double safeGap = gap < 0 ? 0 : gap;
  final int fit = ((width + safeGap) / (safeMin + safeGap)).floor();
  return fit < 1 ? 1 : fit;
}

/// (год, месяц) после сдвига на [delta] месяцев.
(int, int) _monthWithOffset(int year, int month, int delta) {
  final total = year * 12 + (month - 1) + delta;
  return (total ~/ 12, total % 12 + 1);
}

CalendarMonthBlock _blockOf(int year, int month) {
  final firstMonday = mondayOf(DateTime(year, month, 1));
  return CalendarMonthBlock(
    year: year,
    month: month,
    title: monthTitleRu(year, month),
    days: [for (var i = 0; i < 42; i++) addDays(firstMonday, i)],
  );
}
