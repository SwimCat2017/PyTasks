// ─────────────────────────────────────────────────────────────────────────
// calendar_grid.dart — сетка календаря (одна на все места)
//
// Одна неделя/месяц — по настройке программы; значки — по слоям.
// Используется в строке списка (editingLayerId = null — клики пустые),
// в превью слоя в настройках программы (editingLayerId = id — двойной тап
// по дню переключает отметку, все дни кликабельны, включая дни другого
// месяца в monthly) и в настройках задачи (просмотр).
//
// РЕЖИМЫ:
//   • weekly — недели друг под другом, слева колонка меток месяцев,
//     сверху пн…вс. Слои действуют на ВСЕ 7 дней недели (дней «другого
//     месяца» здесь нет). Сдвиг — в неделях. Ширина ограничена шириной
//     клетки как в monthly: недельный календарь не растягивается на весь
//     экран.
//   • monthly — блоки месяцев в ряд с переносом по ширине, заголовок
//     «Май 2026» и отступ до сетки. Дни другого месяца бледно-серые,
//     слои к ним не применяются (кроме редактора слоя). Сдвиг — в месяцах.
//     fillRow — ровно один ряд: месяцев столько, сколько влезает по ширине.
//
// ОФОРМЛЕНИЕ (согласовано):
//   • клетки названий дней недели — бледно-серая заливка и такая же
//     высота, как у клетки дня; названия чёрные, по центру (H и V);
//   • линия сетки и внешняя рамка рисуются ОДИН раз на весь блок: линии
//     соседних ячеек больше не накладываются друг на друга;
//   • «сегодня» — толстая чёрная рамка ПОВЕРХ сетки (сетка её не затирает);
//   • значки — ОТДЕЛЬНЫЙ слой ПОВЕРХ даты: левый верхний угол, вправо и
//     вниз, что не влезло — обрезается. Размер ячейки от значков не
//     зависит (высота — настройка программы или по контенту);
//   • заливка ячейки дня — только если слой её задал; своей подсветки нет.
//
// НАВИГАЦИЯ: справа колонка ↑ / ● / ↓ — сдвиг от текущего периода.
// Сдвиг живёт только в памяти виджета (при перезапуске 0).
//
// ВЫСОТА: height — высота ОДНОГО периода (недели / блока месяца), px.
// null — по контенту (номер дня + место под ряд значков).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/calendar/calendar_cell_fit.dart';
import '../../core/calendar/calendar_layer.dart';
import '../../core/calendar/calendar_layout.dart';
import '../../core/calendar/date_key.dart';
import '../../core/calendar/layer_resolver.dart';
import '../../core/calendar/task_calendar.dart';
import '../appearance.dart';
import 'calendar_icons.dart';

/// Вызов двойного тапа по дню в редакторе слоя.
typedef CalendarCellTap = void Function(String dateKey);

/// Вызов одиночного тапа по значку (API под будущие динамические слои).
typedef CalendarBadgeTap = void Function(CalendarBadge badge);

class CalendarGrid extends StatefulWidget {
  const CalendarGrid({
    super.key,
    required this.mode,
    required this.periodsBack,
    required this.periodsForward,
    this.shift = 0,
    this.layers = const <CalendarLayerView>[],
    this.editingLayerId,
    this.onCellDoubleTap,
    this.onBadgeTap,
    this.height,
    this.fillRow = false,
  });

  /// Режим: недели или месяцы.
  final CalendarMode mode;

  /// Начальный сдвиг от текущего периода (дальше живёт в состоянии).
  final int shift;

  /// Сколько периодов назад/вперёд показывать (плюс текущий).
  final int periodsBack;
  final int periodsForward;

  /// Применённые слои в порядке приоритета (верхний первым).
  final List<CalendarLayerView> layers;

  /// null — просмотр (кликов нет); id слоя — редактор этого слоя.
  final String? editingLayerId;

  /// Двойной тап по дню (только в редакторе слоя).
  final CalendarCellTap? onCellDoubleTap;

  /// Одиночный тап по значку (в строке списка и в редакторе — заглушка).
  final CalendarBadgeTap? onBadgeTap;

  /// Высота одного периода, px; null — по контенту.
  final double? height;

  /// Только monthly: заполнить ОДИН ряд — столько месяцев, сколько влезает
  /// по ширине, но не меньше одного. [periodsBack]/[periodsForward] тогда
  /// не используются. Для превью слоя в настройках программы.
  final bool fillRow;

  @override
  State<CalendarGrid> createState() => _CalendarGridState();
}

class _CalendarGridState extends State<CalendarGrid> {
  late int _shift = widget.shift;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints cons) {
        // Ширина всегда конечна в наших местах (список, настройки).
        // Страховка от неожиданного родителя: без числа — как 320.
        final double available = cons.maxWidth.isFinite ? cons.maxWidth : 320;
        const double navWidth = AppAppearance.calendarNavWidth;

        if (widget.mode == CalendarMode.month) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildMonthly()),
              SizedBox(width: navWidth, child: _buildNav()),
            ],
          );
        }

        // weekly: ширина ограничена — клетка дня как в monthly.
        final double usable = math.max(0.0, available - navWidth);
        final double labelColumn =
            math.min(AppAppearance.calendarMonthLabelWidth, usable);
        final double gridWidth = math.max(
          0.0,
          math.min(
            usable - labelColumn,
            7 * AppAppearance.calendarWeekCellWidth,
          ),
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: labelColumn + gridWidth,
              child: _buildWeekly(labelColumn + gridWidth),
            ),
            SizedBox(width: navWidth, child: _buildNav()),
          ],
        );
      },
    );
  }

  // ── Навигация ───────────────────────────────────────────────────────────

  Widget _buildNav() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _navButton(
          tooltip: 'Предыдущий период',
          icon: Icons.keyboard_arrow_up,
          onTap: () => setState(() => _shift -= 1),
        ),
        _navButton(
          tooltip: 'Текущий период',
          icon: Icons.circle,
          iconSize: 8,
          onTap: () => setState(() => _shift = 0),
        ),
        _navButton(
          tooltip: 'Следующий период',
          icon: Icons.keyboard_arrow_down,
          onTap: () => setState(() => _shift += 1),
        ),
      ],
    );
  }

  Widget _navButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
    double iconSize = 14,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Tooltip(
        message: tooltip,
        child: SizedBox(
          width: AppAppearance.calendarNavWidth,
          height: 22,
          child: Center(
            child: Icon(
              icon,
              size: iconSize,
              color: AppAppearance.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  // ── Weekly ──────────────────────────────────────────────────────────────

  Widget _buildWeekly(double width) {
    final today = dayOnly(DateTime.now());
    final weeks = weeklyWeeks(
      today: today,
      shift: _shift,
      back: widget.periodsBack,
      forward: widget.periodsForward,
    );

    final double labelColumn =
        math.min(AppAppearance.calendarMonthLabelWidth, width);
    final double gridWidth = math.max(0.0, width - labelColumn);
    final double rowHeight = widget.height ?? calendarCellHeight();

    // Где «сегодня»: строка недель и колонка; null — в диапазоне не видно.
    int? todayRow;
    int? todayCol;
    for (var i = 0; i < weeks.length; i++) {
      final j = weeks[i].days.indexWhere((d) => sameDay(d, today));
      if (j >= 0) {
        todayRow = i;
        todayCol = j;
        break;
      }
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Метки месяцев — чёрные, без рамки; под шапкой и против недели.
        SizedBox(
          width: labelColumn,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: rowHeight), // место шапки дней недели
              for (final week in weeks)
                SizedBox(
                  height: rowHeight,
                  child: week.monthLabel == null
                      ? null
                      : _monthLabel(week.monthLabel!),
                ),
            ],
          ),
        ),
        SizedBox(
          width: gridWidth,
          child: _gridArea(
            header: _weekdayHeader(),
            rows: [
              for (final week in weeks)
                Row(
                  children: [
                    for (final day in week.days)
                      Expanded(
                        child: _dayCell(day: day, otherMonth: false),
                      ),
                  ],
                ),
            ],
            headerHeight: rowHeight,
            rowHeight: rowHeight,
            todayRow: todayRow,
            todayCol: todayCol,
          ),
        ),
      ],
    );
  }

  Widget _monthLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          style: const TextStyle(
            fontSize: AppAppearance.calendarMonthTitleFontSize,
            color: AppAppearance.textPrimary,
          ),
        ),
      ),
    );
  }

  // ── Monthly ─────────────────────────────────────────────────────────────

  Widget _buildMonthly() {
    final today = dayOnly(DateTime.now());

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints cons) {
        final double available = cons.maxWidth.isFinite ? cons.maxWidth : 320;
        const double gap = AppAppearance.calendarMonthGap;
        final int columns = monthColumnsFit(
          width: available,
          minBlockWidth: AppAppearance.calendarMonthBlockMinWidth,
          gap: gap,
        );
        // fillRow: ровно один ряд — от текущего месяца (плюс сдвиг) вперёд,
        // сколько влезло по ширине. Иначе — заданный диапазон периодов.
        final blocks = monthlyBlocks(
          today: today,
          shift: _shift,
          back: widget.fillRow ? 0 : widget.periodsBack,
          forward: widget.fillRow ? columns - 1 : widget.periodsForward,
        );
        // Зазор между блоками входит в ширину: блоки не сливаются.
        final double blockWidth = math.max(
          1.0,
          ((available - gap * (columns - 1)) / columns).floorToDouble(),
        );

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final block in blocks)
              SizedBox(
                width: blockWidth,
                child: _monthBlock(block, today),
              ),
          ],
        );
      },
    );
  }

  Widget _monthBlock(CalendarMonthBlock block, DateTime today) {
    // Шапка дней недели — такой же высоты, как клетка дня, поэтому высота
    // периода делится на СЕМЬ строк (шапка + шесть рядов дней), а заголовок
    // месяца и отступ до сетки идут сверху.
    final double cellHeight;
    if (widget.height != null) {
      final double free = widget.height! -
          AppAppearance.calendarMonthHeaderLine -
          AppAppearance.calendarMonthTitleGap;
      cellHeight = math.max(0.0, free / 7);
    } else {
      cellHeight = calendarCellHeight();
    }

    final int todayIndex = block.days.indexWhere((d) => sameDay(d, today));
    final int? todayRow = todayIndex < 0 ? null : todayIndex ~/ 7;
    final int? todayCol = todayIndex < 0 ? null : todayIndex % 7;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Заголовок месяца — чёрный, БЕЗ рамки.
        SizedBox(
          height: AppAppearance.calendarMonthHeaderLine,
          child: Center(
            child: Text(
              block.title,
              maxLines: 1,
              softWrap: false,
              style: const TextStyle(
                fontSize: AppAppearance.calendarMonthTitleFontSize,
                color: AppAppearance.textPrimary,
              ),
            ),
          ),
        ),
        // Отступ от названия месяца до сетки.
        const SizedBox(height: AppAppearance.calendarMonthTitleGap),
        _gridArea(
          header: _weekdayHeader(),
          rows: [
            for (var row = 0; row < 6; row++)
              Row(
                children: [
                  for (var col = 0; col < 7; col++)
                    Expanded(
                      child: _dayCell(
                        day: block.days[row * 7 + col],
                        otherMonth: !block.isInMonth(block.days[row * 7 + col]),
                      ),
                    ),
                ],
              ),
          ],
          headerHeight: cellHeight,
          rowHeight: cellHeight,
          todayRow: todayRow,
          todayCol: todayCol,
        ),
      ],
    );
  }

  // ── Общие части ─────────────────────────────────────────────────────────

  /// Тело сетки: шапка + ряды дней. Поверх — линии сетки (рисуются ОДИН
  /// раз) и рамка «сегодня».
  Widget _gridArea({
    required Widget header,
    required List<Widget> rows,
    required double headerHeight,
    required double rowHeight,
    required int? todayRow,
    required int? todayCol,
  }) {
    return Stack(
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: headerHeight, child: header),
            for (final row in rows)
              SizedBox(height: rowHeight, child: row),
          ],
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _CalendarGridPainter(
                headerHeight: headerHeight,
                rowHeight: rowHeight,
                rowCount: rows.length,
                todayRow: todayRow,
                todayCol: todayCol,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// пн…вс: чёрные, по центру (H и V), клетка — бледно-серая.
  Widget _weekdayHeader() {
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Container(
              color: AppAppearance.calendarWeekdayFill,
              alignment: Alignment.center,
              child: Text(
                weekdayShortRu[i],
                textAlign: TextAlign.center,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: AppAppearance.calendarWeekdayFontSize,
                  color: AppAppearance.textPrimary,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Одна ячейка дня: дата по центру, значки — слоем поверх неё.
  Widget _dayCell({required DateTime day, required bool otherMonth}) {
    // Дни другого месяца: бледно-серые, слоёв нет. Но в редакторе слоя
    // правило отключается — иначе клик по такому дню не имел бы эффекта
    // (согласовано).
    final bool editing = widget.editingLayerId != null;
    final bool gray = otherMonth && !editing;
    final String key = dateKeyOf(day);
    final CalendarCellStyle style = gray
        ? CalendarCellStyle.empty
        : resolveCellStyle(layers: widget.layers, dateKey: key);

    final Color textColor = AppAppearance.calendarColorOf(style.textColor) ??
        (gray
            ? AppAppearance.calendarOtherMonthText
            : AppAppearance.textPrimary);
    // Заливка — только своя, от слоя. Своей подсветки у календаря нет.
    final Color? fill = gray
        ? null
        : AppAppearance.calendarColorOf(style.backgroundColor);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Двойной тап — только в редакторе слоя; в строке списка действие
      // пустое (логика появится позже).
      onDoubleTap: editing && widget.onCellDoubleTap != null
          ? () => widget.onCellDoubleTap!(key)
          : null,
      child: Container(
        color: fill,
        padding: const EdgeInsets.all(AppAppearance.calendarCellPad),
        child: Stack(
          children: [
            // Слой даты: число по центру по горизонтали и вертикали.
            // Узкая/низкая ячейка (мелкая высота из настроек) — число
            // уменьшается, а не обрезается.
            Positioned.fill(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${day.day}',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: AppAppearance.calendarDayFontSize,
                      height: 1.0,
                      color: textColor,
                      fontWeight:
                          style.bold ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
            // Слой значков — ПОВЕРХ даты: от левого верхнего угла вправо и
            // вниз. Ячейку значки не растягивают: лишнее обрезается.
            if (style.badges.isNotEmpty)
              Align(
                alignment: Alignment.topLeft,
                child: Wrap(
                  spacing: AppAppearance.calendarBadgeGap,
                  runSpacing: AppAppearance.calendarBadgeGap,
                  children: [
                    for (final badge in style.badges)
                      _badge(badge, textColor),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _badge(CalendarBadge badge, Color fallbackColor) {
    final color = AppAppearance.calendarColorOf(badge.colorHex) ?? fallbackColor;
    final tap = widget.onBadgeTap;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: tap == null ? null : () => tap(badge),
      child: Icon(
        calendarIconOf(badge.icon),
        size: AppAppearance.calendarBadgeSize,
        color: color,
      ),
    );
  }
}

/// Линии сетки (внешняя рамка + границы клеток ровно по одному разу) и
/// рамка «сегодня» — поверх сетки, чтобы её не затирало.
class _CalendarGridPainter extends CustomPainter {
  const _CalendarGridPainter({
    required this.headerHeight,
    required this.rowHeight,
    required this.rowCount,
    required this.todayRow,
    required this.todayCol,
  });

  final double headerHeight;
  final double rowHeight;
  final int rowCount;
  final int? todayRow;
  final int? todayCol;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final double w = size.width;
    final double h = size.height;
    final double cellWidth = w / 7;

    final double lineWidth = AppAppearance.calendarCellBorderWidth;
    final double half = lineWidth / 2;
    final Paint grid = Paint()
      ..color = AppAppearance.calendarCellBorder
      ..strokeWidth = lineWidth
      ..style = PaintingStyle.stroke;

    // Внешняя рамка календаря — одна.
    canvas.drawRect(Rect.fromLTWH(half, half, w - 2 * half, h - 2 * half), grid);

    // Вертикальные границы между днями — по одной на границу.
    for (var col = 1; col < 7; col++) {
      final double x = col * cellWidth;
      canvas.drawLine(Offset(x, 0), Offset(x, h), grid);
    }
    // Горизонтальные: под шапкой дней недели и между рядами дней.
    if (headerHeight > 0 && headerHeight < h) {
      canvas.drawLine(Offset(0, headerHeight), Offset(w, headerHeight), grid);
    }
    for (var row = 1; row < rowCount; row++) {
      final double y = headerHeight + row * rowHeight;
      if (y <= 0 || y >= h) continue;
      canvas.drawLine(Offset(0, y), Offset(w, y), grid);
    }

    // «Сегодня» — толстая чёрная рамка ПОВЕРХ сетки.
    final int? row = todayRow;
    final int? col = todayCol;
    if (row == null || col == null) return;
    if (row < 0 || row >= rowCount || col < 0 || col >= 7) return;
    final double todayWidth = AppAppearance.calendarTodayBorderWidth;
    final Rect cell = Rect.fromLTWH(
      col * cellWidth,
      headerHeight + row * rowHeight,
      cellWidth,
      rowHeight,
    ).deflate(todayWidth / 2);
    canvas.drawRect(
      cell,
      Paint()
        ..color = AppAppearance.accent
        ..strokeWidth = todayWidth
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) {
    if (oldDelegate is! _CalendarGridPainter) return true;
    return oldDelegate.headerHeight != headerHeight ||
        oldDelegate.rowHeight != rowHeight ||
        oldDelegate.rowCount != rowCount ||
        oldDelegate.todayRow != todayRow ||
        oldDelegate.todayCol != todayCol;
  }
}
