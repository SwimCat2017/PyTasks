// ─────────────────────────────────────────────────────────────────────────
// habit_streaks.dart — блок «Лучшие серии» в редакторе привычки: топ-10
// серий горизонтальными полосами (HabitStreaksSection)
//
// Переписано со StreakCard / StreakChart из Loop Habit Tracker на рельсы
// этого проекта. Серия — подряд интервалы привычки с выполненной квотой
// (v = 1), живой хвост с концом «сегодня», длина в днях; семантика и
// подсчёт — core (habit_streaks.dart), здесь только рисунок.
//
// ПОЛОСА: ширина — доля длины от максимума списка (самая длинная
// занимает всю доступную ширину), минимум — чтобы число дней влезло;
// число в центре; даты «дд.мм.гггг» вплотную к полосе слева и справа,
// при узком экране подписи скрываются (место для полос < 25% ширины —
// правило Loop). Заливка — 4 уровня прозрачности чёрного по доле от
// максимума (пороги Loop: = 1 / ≥ 0.8 / ≥ 0.5 / прочие); число белым
// на тёмных полосах (доля ≥ 0.5), чёрным на светлых.
//
// Порядок — новые сверху (core отсортировал). Серий нет — секция
// скрыта целиком, пустого места нет (согласовано). Подсчёт кэшируется
// в состоянии и пересчитывается только при смене отметок/конфига/
// заметки (урок ленты). Высота — по числу серий (≤ 10 строк),
// прокрутки не нужно; взаимодействий нет — чистый просмотр.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart';
import '../core/habit/habit_config.dart';
import '../core/habit/habit_streaks.dart' show HabitStreak, habitStreaks;
import '../state/app_font_settings.dart' show appFontSettingsProvider;
import '../state/app_state.dart';
import 'appearance.dart';
import 'common_controls.dart';

/// Дата «дд.мм.гггг» для подписей у полосы.
String _dateLabel(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// Секция «Лучшие серии» в редакторе: подпись + полосы топ-серий.
/// Сама читает заметку и отметки из appState (как «История»,
/// «Календарь» и «Частота»); конфиг — живой буфер блока «Привычка»:
/// полосы перестраиваются до сохранения, отметки пишутся сразу.
class HabitStreaksSection extends ConsumerWidget {
  const HabitStreaksSection({
    super.key,
    required this.noteId,
    required this.config,
  });

  final int noteId;
  final HabitConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    UiTask? row;
    for (final UiTask r in state.rows) {
      if (r.note.id == noteId) {
        row = r;
        break;
      }
    }
    if (row == null) return const SizedBox.shrink();
    return HabitStreaksChart(
      note: row.note,
      habit: config,
      marks: row.habitMarks,
      // Шрифт программы — из настроек: подписи рисуются TextPainter'ом,
      // шрифт темы до них не доходит.
      fontFamily: ref.watch(appFontSettingsProvider).family,
    );
  }
}

/// Полосы серий: по строке на серию, новые сверху.
class HabitStreaksChart extends StatefulWidget {
  const HabitStreaksChart({
    super.key,
    required this.note,
    required this.habit,
    required this.marks,
    this.fontFamily = AppAppearance.appFontFamily,
  });

  final Note note;
  final HabitConfig habit;
  final List<HabitMark> marks;

  /// Шрифт подписей (TextPainter не наследует шрифт темы). Секция
  /// передаёт выбранный в настройках программы.
  final String fontFamily;

  @override
  State<HabitStreaksChart> createState() => _HabitStreaksChartState();
}

class _HabitStreaksChartState extends State<HabitStreaksChart> {
  /// Кэш подсчёта (урок ленты): серии считаются одним проходом при
  /// смене отметок/конфига/заметки — перестройки на их фоне не ходят
  /// по всей истории.
  late List<HabitStreak> _streaks;

  @override
  void initState() {
    super.initState();
    _recompute();
  }

  @override
  void didUpdateWidget(HabitStreaksChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.marks, widget.marks) ||
        !identical(oldWidget.habit, widget.habit) ||
        !identical(oldWidget.note, widget.note)) {
      _recompute();
    }
  }

  void _recompute() {
    _streaks = habitStreaks(widget.habit, widget.note.createdAt, widget.marks);
  }

  @override
  Widget build(BuildContext context) {
    // Ни одной серии — секции не место: блока с одной подписью не
    // оставляем (согласовано).
    if (_streaks.isEmpty) return const SizedBox.shrink();
    final double rowH = AppAppearance.habitStreakRowHeight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionLabel('Лучшие серии'),
        const SizedBox(height: 2),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints cons) {
            final double h = _streaks.length * rowH;
            return SizedBox(
              height: h,
              child: CustomPaint(
                key: const ValueKey('habit_streaks_chart'),
                size: Size(cons.maxWidth, h),
                painter: _StreakPainter(
                  streaks: _streaks,
                  fontFamily: widget.fontFamily,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Рисунок полос: строка = серия. Внутренняя геометрия строки (врезка
/// полосы 5% высоты строки, минимальный запас ширины у числа, зазор
/// подписей — пол-высоты шрифта) — локальная, как _padTop/_axisH у
/// столбиков диаграммы; наружу выведены сами размеры (высота строки,
/// скругление, заливки — геттеры AppAppearance).
class _StreakPainter extends CustomPainter {
  _StreakPainter({required this.streaks, required this.fontFamily});

  final List<HabitStreak> streaks;

  /// Шрифт подписей — выбранный в настройках программы.
  final String fontFamily;

  /// Минимальный запас ширины полосы с каждой стороны числа (аналог
  /// «+ em» в Loop).
  static const double _minPad = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final double rowH = AppAppearance.habitStreakRowHeight;
    final double radius = AppAppearance.habitStreakBarRadius;
    final double inset = rowH * 0.05; // врезка полосы сверху/снизу
    final double barH = rowH - 2 * inset;

    // Подписи рисуются TextPainter — шрифт темы сюда не доходит.
    final TextStyle numberStyle = TextStyle(
      fontSize: AppAppearance.titleFontSize,
      color: AppAppearance.textPrimary,
      fontFamily: fontFamily,
    );
    final TextStyle labelStyle = TextStyle(
      fontSize: AppAppearance.previewFontSize,
      color: AppAppearance.textSecondary,
      fontFamily: fontFamily,
    );

    // Масштаб: максимум длины списка — самая длинная полоса занимает
    // всю доступную ширину.
    int maxLength = 1;
    for (final HabitStreak s in streaks) {
      if (s.lengthDays > maxLength) maxLength = s.lengthDays;
    }

    // Подписи дат: ширина самой широкой «дд.мм.гггг»; при узком
    // экране (место для полос < 25% ширины) подписи скрываются —
    // правило Loop.
    double maxLabelW = 0;
    for (final HabitStreak s in streaks) {
      maxLabelW =
          math.max(maxLabelW, _tp(_dateLabel(s.start), labelStyle).width);
      maxLabelW =
          math.max(maxLabelW, _tp(_dateLabel(s.end), labelStyle).width);
    }
    final bool showLabels = size.width - 2 * maxLabelW >= size.width * 0.25;
    final double margin = 0.5 * AppAppearance.previewFontSize;
    final double avail =
        showLabels ? size.width - 2 * maxLabelW - 2 * margin : size.width;

    for (int i = 0; i < streaks.length; i++) {
      final HabitStreak s = streaks[i];
      final double pct = s.lengthDays / maxLength;

      // Полоса: доля доступной ширины, минимум — чтобы число влезло.
      final String number = '${s.lengthDays}';
      final double numberW = _tp(number, numberStyle).width;
      double barW = math.max(pct * avail, numberW + 2 * _minPad);
      barW = math.min(barW, size.width); // защита узкого экрана
      final double gap = (size.width - barW) / 2;
      final double top = i * rowH + inset;

      final Color fill = pct >= 1.0
          ? AppAppearance.habitStreakBarFill3
          : pct >= 0.8
              ? AppAppearance.habitStreakBarFill2
              : pct >= 0.5
                  ? AppAppearance.habitStreakBarFill1
                  : AppAppearance.habitStreakBarFill0;
      final Paint p = Paint()..color = fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(gap, top, barW, barH),
          Radius.circular(radius),
        ),
        p,
      );

      // Число дней в центре; белым на тёмных полосах (доля ≥ 0.5).
      final Color numColor = pct >= 0.5
          ? AppAppearance.habitCellDoneText
          : AppAppearance.textPrimary;
      final TextPainter num =
          _tp(number, numberStyle.copyWith(color: numColor));
      num.paint(
        canvas,
        Offset(size.width / 2 - num.width / 2, top + (barH - num.height) / 2),
      );

      // Даты вплотную к полосе: начало слева (правым краем), конец
      // справа (левым краем).
      if (showLabels) {
        final TextPainter startL = _tp(_dateLabel(s.start), labelStyle);
        final TextPainter endL = _tp(_dateLabel(s.end), labelStyle);
        final double labelY = top + (barH - startL.height) / 2;
        startL.paint(canvas, Offset(gap - margin - startL.width, labelY));
        endL.paint(canvas, Offset(size.width - gap + margin, labelY));
      }
    }
  }

  /// Измерить и разложить текст (числа полос и подписи дат).
  TextPainter _tp(String s, TextStyle style) => TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: TextDirection.ltr,
      )..layout();

  @override
  bool shouldRepaint(_StreakPainter old) =>
      old.fontFamily != fontFamily || !identical(old.streaks, streaks);
}