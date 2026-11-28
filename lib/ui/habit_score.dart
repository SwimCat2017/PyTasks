// ─────────────────────────────────────────────────────────────────────────
// habit_score.dart — блок «Результат» в редакторе привычки: линейный
// график силы в процентах (HabitScoreSection)
//
// Переписано с ScoreCard / ScoreChart из Loop Habit Tracker на рельсы
// этого проекта. Точка графика — СРЕДНЯЯ сила привычки по КАЛЕНДАРНОМУ
// бакету (день / неделя с понедельника / месяц / квартал / год — те же
// бакеты, что у столбиков «Истории»); считается в core
// (habit_score.dart), здесь только рисунок. «Проценты» — наша сила
// (dailyStrength; кольцо строки читает её же сегодняшнюю точку —
// habitStrengthToday), 0..100 %.
//
// РИСУНОК: сетка из шести уровней — 100/80/60/40/20/0 %, подписи слева
// у пяти верхних («0 %» без подписи, как в оригинале); точки —
// маркеры-колечки (чёрный кружок с белой серединкой), соседние точки
// соединены чёрной линией. Ось под графиком: месяц при смене месяца,
// иначе число дня; год — второй строкой при смене года; годовые бакеты
// — только год, каждый второй (подписи широкие — иначе слипаются, как
// в оригинале). Правый бакет неполный — среднее по имеющимся дням.
//
// ВЫБОР ПЕРИОДА — выпадающий список, как у «Истории»; «день» доступен
// и булевым (проценты силы осмысленны каждый день — это не суммы
// отметок); дефолт «неделя» (как в оригинале), выбор не сохраняется —
// состояние экрана.
//
// ПРОКРУТКА: только горизонтальная, старт с правого края (текущий
// бакет), квантование до целого СТОЛБЦА прямо во время перетаскивания;
// ширина области — целое число столбцов, ничего не обрезается. Колесо
// мыши не перехватывается — скроллит редактор. Рисуются только видимые
// столбцы (урок ленты). Взаимодействий нет — только просмотр, отметки
// пишутся лентой «Календарь».
// ─────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart';
import '../core/habit/habit_bars.dart' show HabitBarPeriod;
import '../core/habit/habit_config.dart';
import '../core/habit/habit_score.dart' show habitScoreBuckets;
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

/// Секция «Результат» в редакторе: линейный график силы. Сама читает
/// заметку и отметки из appState (как «История» и «Календарь»);
/// конфиг — живой буфер блока «Привычка»: линия перестраивается до
/// сохранения, отметки пишутся сразу.
class HabitScoreSection extends ConsumerWidget {
  const HabitScoreSection({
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
    return HabitScoreChart(
      note: row.note,
      habit: config,
      marks: row.habitMarks,
      // Шрифт программы — из настроек: подписи рисуются TextPainter'ом,
      // шрифт темы до них не доходит.
      fontFamily: ref.watch(appFontSettingsProvider).family,
    );
  }
}

/// График силы: подпись + выбор периода + прокручиваемая линия.
class HabitScoreChart extends StatefulWidget {
  const HabitScoreChart({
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
  State<HabitScoreChart> createState() => _HabitScoreChartState();
}

class _HabitScoreChartState extends State<HabitScoreChart> {
  /// Выбранный период бакетов (умолчание — неделя, как в оригинале).
  /// Не сохраняется: состояние экрана, сбрасывается при закрытии
  /// редактора.
  HabitBarPeriod _period = HabitBarPeriod.week;

  /// Смещение от правого края в целых СТОЛБЦАХ (0 = текущий бакет у
  /// правого края). Правый край неподвижен (сегодня), поэтому рост
  /// истории влево не сдвигает вид.
  int _rightBuckets = 0;

  /// «Сырое» смещение на время перетаскивания — для накопления дельт
  /// без потери остатка при квантовании.
  double _dragScroll = double.nan;

  @override
  Widget build(BuildContext context) {
    final double pitch = AppAppearance.habitScoreColumnPitch;
    final double chartH = AppAppearance.habitScoreChartHeight;

    final List<({DateTime start, double score})> buckets = habitScoreBuckets(
      widget.habit,
      widget.note.createdAt,
      widget.marks,
      period: _period,
    );
    final int n = buckets.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(child: SectionLabel('Результат')),
            CompactDropdown<String>(
              value: _periodName(_period),
              items: <String>[
                for (final HabitBarPeriod p in HabitBarPeriod.values)
                  _periodName(p),
              ],
              text: (v) => v,
              onChanged: (v) => setState(() {
                for (final HabitBarPeriod p in HabitBarPeriod.values) {
                  if (_periodName(p) == v) _period = p;
                }
              }),
            ),
          ],
        ),
        const SizedBox(height: 2),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints cons) {
            // Ширина — ЦЕЛОЕ число столбцов: в покое ничего не
            // обрезано ни слева, ни справа.
            int cols = (cons.maxWidth / pitch).floor();
            if (cols < 1) cols = 1;
            final double width = cols * pitch;
            final double maxScroll = math.max(0.0, (n - cols) * pitch);
            final int maxBuckets = math.max(0, n - cols);
            final int rightBuckets = _clampInt(_rightBuckets, 0, maxBuckets);
            // Индекс левого видимого столбца; при короткой истории
            // отрицателен — столбцы прижаты вправо (пусто слева).
            final int first = n - cols - rightBuckets;

            return Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: width,
                height: chartH,
                child: GestureDetector(
                  key: const ValueKey('habit_score_chart'),
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (DragStartDetails _) {
                    _dragScroll = maxScroll - rightBuckets * pitch;
                  },
                  onHorizontalDragUpdate: (DragUpdateDetails d) {
                    if (_dragScroll.isNaN) return;
                    // Накапливаем «сырое» смещение, показываем —
                    // квантованным до целого столбца прямо во время
                    // перетаскивания.
                    _dragScroll = _clampDouble(
                        _dragScroll - d.delta.dx, 0, maxScroll);
                    final int b = _clampInt(
                        ((maxScroll - _dragScroll) / pitch).round(),
                        0,
                        maxBuckets);
                    if (b != _rightBuckets) setState(() => _rightBuckets = b);
                  },
                  onHorizontalDragEnd: (DragEndDetails _) {
                    _dragScroll = double.nan;
                  },
                  onHorizontalDragCancel: () {
                    _dragScroll = double.nan;
                  },
                  child: CustomPaint(
                    size: Size(width, chartH),
                    painter: _ScorePainter(
                      buckets: buckets,
                      first: first,
                      cols: cols,
                      period: _period,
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

/// Отрисовка видимых столбцов: сетка процентов, линия с маркерами,
/// две строки подписей оси. Внутренняя разбивка высоты — локальная
/// геометрия внутри AppAppearance.habitScoreChartHeight; наружу
/// выведены только сами размеры (шаг столбца, маркеры, штрихи —
/// AppAppearance).
class _ScorePainter extends CustomPainter {
  _ScorePainter({
    required this.buckets,
    required this.first,
    required this.cols,
    required this.period,
    required this.fontFamily,
  });

  final List<({DateTime start, double score})> buckets;

  /// Индекс левого видимого столбца (может быть < 0 — пусто слева).
  final int first;

  final int cols;

  final HabitBarPeriod period;

  /// Шрифт подписей — выбранный в настройках программы.
  final String fontFamily;

  /// Запас над сеткой: центр маркера 100 % — НА верхней линии, кольцо
  /// выступает над ней половиной диаметра (как в оригинале).
  static const double _padTop = 8;

  /// Две строки подписей оси (месяц/день + год); маркер 0 % выступает
  /// под ось — строки чуть отодвинуты.
  static const double _axisH = 36;

  @override
  void paint(Canvas canvas, Size size) {
    final double pitch = AppAppearance.habitScoreColumnPitch;
    final double plotTop = _padTop;
    final double plotBottom = size.height - _axisH;
    final double plotH = plotBottom - plotTop;

    // Сетка: пять уровней с подписями (100…20 %) + линия 0 % без
    // подписи — как в оригинале.
    final Paint grid = Paint()
      ..color = AppAppearance.habitScoreGridColor
      ..strokeWidth = AppAppearance.habitScoreGridStroke;
    for (var k = 0; k < 5; k++) {
      final double y = plotTop + plotH * k / 5;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
      _text(canvas, '${100 - k * 20}%', 2, y + 2,
          AppAppearance.textSecondary,
          center: false);
    }
    canvas.drawLine(
        Offset(0, plotBottom), Offset(size.width, plotBottom), grid);

    // Точки видимых столбцов: центр — НА уровне своего процента.
    final List<Offset> points = <Offset>[];
    int prevMonth = -1;
    int prevYear = -1;
    final bool yearOnly = period == HabitBarPeriod.year;

    for (var c = 0; c < cols; c++) {
      final int i = first + c;
      if (i < 0) continue; // история короче экрана — пусто слева
      if (i >= buckets.length) break;
      final ({DateTime start, double score}) b = buckets[i];
      points.add(Offset(c * pitch + pitch / 2, plotBottom - b.score * plotH));

      // Ось: месяц при смене месяца, иначе число дня; год — второй
      // строкой при смене года; годовые бакеты — только год, каждый
      // второй (подписи широкие — иначе слипаются, как в оригинале).
      final DateTime d = b.start;
      final double cx = c * pitch + pitch / 2;
      if (yearOnly) {
        if (d.year % 2 == 0) {
          _text(canvas, '${d.year}', cx, plotBottom + 21,
              AppAppearance.textSecondary);
        }
      } else {
        _text(
            canvas,
            d.month != prevMonth ? _monthLabels[d.month - 1] : '${d.day}',
            cx,
            plotBottom + 8,
            AppAppearance.textSecondary);
        if (d.year != prevYear) {
          _text(canvas, '${d.year}', cx, plotBottom + 21,
              AppAppearance.textSecondary);
        }
      }
      prevMonth = d.month;
      prevYear = d.year;
    }

    // Линии между соседними точками — под маркерами.
    final Paint graph = Paint()
      ..color = AppAppearance.habitScoreGraphColor
      ..strokeWidth = AppAppearance.habitScoreLineStroke
      ..strokeCap = StrokeCap.round;
    for (var j = 1; j < points.length; j++) {
      canvas.drawLine(points[j - 1], points[j], graph);
    }

    // Маркеры-колечки: чёрный кружок + белая серединка.
    final double outer = AppAppearance.habitScoreMarkerOuter / 2;
    final double inner = AppAppearance.habitScoreMarkerInner / 2;
    final Paint dot = Paint()..color = AppAppearance.habitScoreGraphColor;
    final Paint hole = Paint()..color = AppAppearance.habitScoreMarkerHole;
    for (final Offset p in points) {
      canvas.drawCircle(p, outer, dot);
      canvas.drawCircle(p, inner, hole);
    }
  }

  void _text(
    Canvas canvas,
    String s,
    double x,
    double top,
    Color color, {
    bool center = true,
  }) {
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
    tp.paint(canvas, Offset(center ? x - tp.width / 2 : x, top));
  }

  @override
  bool shouldRepaint(_ScorePainter old) =>
      old.first != first ||
      old.cols != cols ||
      old.period != period ||
      old.fontFamily != fontFamily ||
      !identical(old.buckets, buckets);
}