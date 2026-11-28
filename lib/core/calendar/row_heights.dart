// ─────────────────────────────────────────────────────────────────────────
// row_heights.dart — высота календаря в строке списка (настройка
// программы)
//
// Единица — px, но не на весь календарь: это высота ОДНОГО периода.
//   • weekly — высота одной недели (строки недель);
//   • monthly — высота одного блока месяца.
// Периодов у задачи может быть несколько (назад/вперёд) — общая высота
// календаря в строке растёт вместе с их числом (обрезки нет, согласовано).
//
// Хранится в settings ключами 'calendar.rowHeight.weekly' / '.monthly'.
// В журнал отмены не пишется: это настройка вида, как у читалки.
// ─────────────────────────────────────────────────────────────────────────

import '../../ui/appearance.dart';

class CalendarRowHeights {
  const CalendarRowHeights({
    this.weekly = AppAppearance.calendarRowHeightWeeklyDefault,
    this.monthly = AppAppearance.calendarRowHeightMonthlyDefault,
  });

  static const CalendarRowHeights defaults = CalendarRowHeights();

  /// Ключи в таблице settings.
  static const String weeklyKey = 'calendar.rowHeight.weekly';
  static const String monthlyKey = 'calendar.rowHeight.monthly';

  /// Высота одного периода, px.
  final int weekly;
  final int monthly;

  CalendarRowHeights copyWith({int? weekly, int? monthly}) => CalendarRowHeights(
    weekly: weekly ?? this.weekly,
    monthly: monthly ?? this.monthly,
  );

  @override
  bool operator ==(Object other) =>
      other is CalendarRowHeights &&
      other.weekly == weekly &&
      other.monthly == monthly;

  @override
  int get hashCode => Object.hash(weekly, monthly);
}
