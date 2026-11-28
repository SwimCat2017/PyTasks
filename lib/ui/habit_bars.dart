// ─────────────────────────────────────────────────────────────────────────
// habit_bars.dart — блок «История» в редакторе привычки: столбчатая
// диаграмма прогресса (HabitBarsSection)
//
// СТОЛБИКИ: один столбик — КАЛЕНДАРНЫЙ бакет (день / неделя с
// понедельника / месяц / квартал / год — habit_bars.dart в core),
// высота — выполненный объём за бакет (boolean — число «да»,
// numeric — сумма значений). Это НЕ интервалы привычки (freqDen от
// создания — они кормят силу, серии и заливку ленты-календаря):
// агрегация для диаграммы, как BarCard в Loop Habit Tracker.
// «День» — только у измеримых (у булевых дневной бакет = сама клетка
// ленты). Выбор периода не сохраняется — настроек на привычку нет
// (отложено).
//
// ПРОКРУТКА: только горизонтальная, старт с правого края (текущий
// бакет у правого края), квантование до целого СТОЛБИКА прямо во
// время перетаскивания; ширина области — целое число столбиков,
// поэтому столбики не обрезаются ни в покое, ни при прокрутке.
// Колесо мыши диаграммой не перехватывается — скроллит редактор.
// Рисуются только видимые столбики (урок ленты: многолетняя история
// не тормозит).
//
// ПОДПИСИ: над столбиком — короткое значение («2,5k»); ось — месяц
// при смене месяца, иначе число дня; год — второй строкой при смене
// года; годовые бакеты — только год. Масштаб — по максимуму всей
// истории (устойчив при прокрутке).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart';
import '../core/habit/habit_bars.dart' show HabitBarPeriod, habitBars;
import '../core/habit/habit_config.dart';
import '../state/app_font_settings.dart' show appFontSettingsProvider;
import '../state/app_state.dart';
import 'appearance.dart';
import 'common_controls.dart';

const List<String> _monthLabels = <String>[
  'янв', 'фев', 'мар', 'апр', 'май', 'июн',
  'июл', 'авг', 'сен', 'окт', 'ноя', 'дек',
];

/// Имя периода для выбора (CompactDropdown).
String _periodName(HabitBarPeriod p) => switch (p) {
      HabitBarPeriod.day => 'день',
      HabitBarPeriod.week => 'неделя',
      HabitBarPeriod.month => 'месяц',
      HabitBarPeriod.quarter => 'квартал',
      HabitBarPeriod.year => 'год',
    };

int _clampInt(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

double _clampDouble(double v, double lo, double hi) =>
    v < lo ? lo : (v > hi ? hi : v);

/// Короткое значение над столбиком: boolean — число «да»; numeric —
/// сумма ÷1000, от 1000 — с «k» (2500 → «2,5k»).
String _shortValue(int sum, bool numeric) {
  if (!numeric) return '$sum';
  double v = sum / 1000;
  if (v >= 1000) {
    v = v / 1000;
    final String k = v == v.roundToDouble()
        ? v.toInt().toString()
        : v.toString().replaceAll('.', ',');
    return '${k}k';
  }
  return v == v.roundToDouble()
      ? v.toInt().toString()
      : v.toString().replaceAll('.', ',');
}

/// Секция «История» в редакторе: столбчатая диаграмма прогресса.
/// Сама читает заметку и отметки из appState (как лента-календарь);
/// конфиг — живой буфер блока «Привычка»: диаграмма перестраивается
/// до сохранения, отметки пишутся сразу.
class HabitBarsSection extends ConsumerWidget {
  const HabitBarsSection({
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
    return HabitBarsChart(
      note: row.note,
      habit: config,
      marks: row.habitMarks,
      // Шрифт программы — из настроек: подписи рисуются TextPainter'ом,
      // шрифт темы до них не доходит.
      fontFamily: ref.watch(appFontSettingsProvider).family,
    );
  }
}

/// Диаграмма: подпись + выбор периода + прокручиваемые столбики.
class HabitBarsChart extends StatefulWidget {
  const HabitBarsChart({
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
  State<HabitBarsChart> createState() => _HabitBarsChartState();
}

class _HabitBarsChartState extends State<HabitBarsChart> {
  /// Выбранный период агрегации (умолчание — неделя). Не сохраняется:
  /// состояние экрана, сбрасывается при закрытии редактора.
  HabitBarPeriod _period = HabitBarPeriod.week;

  /// Смещение от правого края в целых СТОЛБИКАХ (0 = текущий бакет у
  /// правого края). Правый край неподвижен (сегодня), поэтому рост
  /// истории влево не сдвигает вид.
  int _rightBars = 0;

  /// «Сырое» смещение на время перетаскивания — для накопления дельт
  /// без потери остатка при квантовании.
  double _dragScroll = double.nan;

  @override
  Widget build(BuildContext context) {
    final double barW = AppAppearance.habitBarWidth;
    final double barM = AppAppearance.habitBarMargin;
    final double pitch = barW + 2 * barM; // шаг колонки-столбика
    final double chartH = AppAppearance.habitBarChartHeight;

    final bool numeric = widget.habit.type == HabitType.numeric;
    // «День» — только у измеримых (как BarCard в Loop).
    final List<HabitBarPeriod> periods = numeric
        ? HabitBarPeriod.values
        : const <HabitBarPeriod>[
            HabitBarPeriod.week,
            HabitBarPeriod.month,
            HabitBarPeriod.quarter,
            HabitBarPeriod.year,
          ];
    // Тип switched на булеву при выбранном «дне» — показываем неделю.
    HabitBarPeriod period = _period;
    if (!periods.contains(period)) period = HabitBarPeriod.week;

    final List<({DateTime start, int sum})> bars = habitBars(
      widget.habit,
      widget.note.createdAt,
      widget.marks,
      period: period,
    );
    final int n = bars.length;
    double maxValue = 1;
    for (final b in bars) {
      if (b.sum > maxValue) maxValue = b.sum.toDouble();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(child: SectionLabel('История')),
            CompactDropdown<String>(
              value: _periodName(period),
              items: <String>[for (final p in periods) _periodName(p)],
              text: (v) => v,
              onChanged: (v) => setState(() {
                for (final p in periods) {
                  if (_periodName(p) == v) _period = p;
                }
              }),
            ),
          ],
        ),
        const SizedBox(height: 2),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints cons) {
            // Ширина — ЦЕЛОЕ число столбиков: в покое ничего не
            // обрезано ни слева, ни справа.
            int cols = (cons.maxWidth / pitch).floor();
            if (cols < 1) cols = 1;
            final double width = cols * pitch;
            final double maxScroll = math.max(0.0, (n - cols) * pitch);
            final int maxBars = math.max(0, n - cols);
            final int rightBars = _clampInt(_rightBars, 0, maxBars);
            // Индекс левого видимого столбика; при короткой истории
            // отрицателен — столбики прижаты вправо (пусто слева).
            final int first = n - cols - rightBars;

            return Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: width,
                height: chartH,
                child: GestureDetector(
                  key: const ValueKey('habit_bars_chart'),
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (DragStartDetails _) {
                    _dragScroll = maxScroll - rightBars * pitch;
                  },
                  onHorizontalDragUpdate: (DragUpdateDetails d) {
                    if (_dragScroll.isNaN) return;
                    // Накапливаем «сырое» смещение, показываем —
                    // квантованным до целого столбика прямо во время
                    // перетаскивания.
                    _dragScroll =
                        _clampDouble(_dragScroll - d.delta.dx, 0, maxScroll);
                    final int b = _clampInt(
                        ((maxScroll - _dragScroll) / pitch).round(),
                        0,
                        maxBars);
                    if (b != _rightBars) setState(() => _rightBars = b);
                  },
                  onHorizontalDragEnd: (DragEndDetails _) {
                    _dragScroll = double.nan;
                  },
                  onHorizontalDragCancel: () {
                    _dragScroll = double.nan;
                  },
                  child: CustomPaint(
                    size: Size(width, chartH),
                    painter: _BarPainter(
                      bars: bars,
                      first: first,
                      cols: cols,
                      maxValue: maxValue,
                      numeric: numeric,
                      period: period,
                      fontFamily: widget.fontFamily,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Отрисовка видимых столбиков. Внутренняя разбивка высоты (место
/// подписи значения сверху, две строки оси) — локальная геометрия
/// внутри AppAppearance.habitBarChartHeight; наружу выведены только
/// сами размеры (ширина/зазор/высота — геттеры AppAppearance).
class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.bars,
    required this.first,
    required this.cols,
    required this.maxValue,
    required this.numeric,
    required this.period,
    required this.fontFamily,
  });

  final List<({DateTime start, int sum})> bars;

  /// Индекс левого видимого столбика (может быть < 0 — пусто слева).
  final int first;
  final int cols;

  /// Масштаб: максимум по ВСЕЙ истории (≥ 1) — устойчив при прокрутке.
  final double maxValue;
  final bool numeric;
  final HabitBarPeriod period;

  /// Шрифт подписей — выбранный в настройках программы.
  final String fontFamily;

  /// Место под подпись значения над самым высоким столбиком.
  static const double _padTop = 14;

  /// Две строки подписей оси (месяц/день + год).
  static const double _axisH = 30;

  @override
  void paint(Canvas canvas, Size size) {
    final double barW = AppAppearance.habitBarWidth;
    final double barM = AppAppearance.habitBarMargin;
    final double pitch = barW + 2 * barM;

    final double plotTop = _padTop;
    final double plotBottom = size.height - _axisH;
    final double plotH = plotBottom - plotTop;

    // Горизонтальная сетка (3 линии) + ось — тонкие серые.
    final Paint line = Paint()
      ..color = AppAppearance.textSecondary
      ..strokeWidth = 0.5;
    for (var k = 1; k <= 3; k++) {
      final double y = plotTop + plotH * k / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    canvas.drawLine(
        Offset(0, plotBottom), Offset(size.width, plotBottom), line);

    final Paint barPaint = Paint()..color = AppAppearance.habitBarFill;

    int prevMonth = -1;
    int prevYear = -1;
    final bool yearOnly = period == HabitBarPeriod.year;

    for (var c = 0; c < cols; c++) {
      final int i = first + c;
      if (i < 0) continue; // история короче экрана — пусто слева
      if (i >= bars.length) break;
      final ({DateTime start, int sum}) b = bars[i];
      final double x = c * pitch + barM;
      final double cx = c * pitch + pitch / 2;

      // Столбик + короткое значение над ним.
      final int value = b.sum;
      if (value > 0) {
        final double h = plotH * value / maxValue;
        final double y = plotBottom - h;
        final double r = math.min(2.0, h / 2); // скругление сверху
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(x, y, barW, h),
            topLeft: Radius.circular(r),
            topRight: Radius.circular(r),
          ),
          barPaint,
        );
        _text(canvas, _shortValue(value, numeric), cx, y - 13,
            AppAppearance.textPrimary);
      }

      // Ось: месяц при смене месяца, иначе число дня; год — второй
      // строкой при смене года; годовые бакеты — только год.
      final DateTime d = b.start;
      if (yearOnly) {
        _text(canvas, '${d.year}', cx, plotBottom + 3,
            AppAppearance.textSecondary);
      } else {
        _text(
            canvas,
            d.month != prevMonth ? _monthLabels[d.month - 1] : '${d.day}',
            cx,
            plotBottom + 3,
            AppAppearance.textSecondary);
        if (d.year != prevYear) {
          _text(canvas, '${d.year}', cx, plotBottom + 16,
              AppAppearance.textSecondary);
        }
      }
      prevMonth = d.month;
      prevYear = d.year;
    }
  }

  void _text(Canvas canvas, String s, double cx, double top, Color color) {
    if (s.isEmpty) return;
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontSize: AppAppearance.previewFontSize,
          color: color,
          // TextPainter не наследует шрифт темы — задаём явно.
          fontFamily: fontFamily,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, top));
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.first != first ||
      old.cols != cols ||
      old.maxValue != maxValue ||
      old.numeric != numeric ||
      old.period != period ||
      old.fontFamily != fontFamily ||
      !identical(old.bars, bars);
}