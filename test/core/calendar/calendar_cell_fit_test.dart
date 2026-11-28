// Проверки высоты ячейки дня: значки лежат ПОВЕРХ даты и высоту ячейки
// не меняют — она всегда одна и та же, сколько бы значков ни было в дне.
// «По контенту» высоты хватает, чтобы ряд значков в левом верхнем углу
// не залезал на число по центру.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/calendar/calendar_cell_fit.dart';
import 'package:py_tasks2/ui/appearance.dart';

void main() {
  test('высота = отступы + строка числа + ряд значков сверху и снизу', () {
    expect(
      calendarCellHeight(),
      2 * AppAppearance.calendarCellPad +
          AppAppearance.calendarDayLine +
          2 *
              (AppAppearance.calendarBadgeSize +
                  AppAppearance.calendarBadgeGap),
    );
  });

  test('число по центру не пересекается с рядом значков', () {
    final double height = calendarCellHeight();
    final double numberTop = (height - AppAppearance.calendarDayLine) / 2;
    final double badgesBottom =
        AppAppearance.calendarCellPad + AppAppearance.calendarBadgeSize;
    expect(numberTop, greaterThanOrEqualTo(badgesBottom));
  });
}
