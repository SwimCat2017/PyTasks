// ─────────────────────────────────────────────────────────────────────────
// habit_frequency.dart — блок «Частота» в редакторе привычки: по каким
// дням недели и как плотно выполнялась привычка (HabitFrequencySection)
//
// Переписано с FrequencyCard / FrequencyChart из Loop Habit Tracker на
// рельсы этого проекта. Сетка: столбец — КАЛЕНДАРНЫЙ месяц, строка —
// день недели (пн–вс, неподвижные подписи справа — как у ленты
// «Календарь»); в клетке — КРУЖОК, радиус — доля выполнения этого дня
// недели за этот месяц:
//   boolean — число «да» этого дня недели за месяц ÷ сколько раз этот
//             день недели встречается в месяце (текущий месяц неполный —
//             знаменатель полный, как в оригинале);
//   numeric — сумма значений (×1000) ÷ максимум по всей истории
//             (maxWeekdayFrequency) — кружки сравнимы между месяцами.
//   Пропуск (1) и пустота вклада не дают. Подсчёт — core
//   (habit_frequency.dart), здесь только рисунок. Заливка — 4 уровня
// прозрачности чёрного по доле (AppAppearance.habitFreqDotFill*).
//
// ПРОКРУТКА: только горизонтальная, старт с правого края (текущий
// месяц), квантование до целого МЕСЯЦА прямо во время перетаскивания;
// ширина области — целое число столбцов, ничего не обрезается. Колесо
// мыши не перехватывается — скроллит редактор. Левая граница — месяц
// min(дата создания, ранняя отметка), БЕЗ запаса (запас ленты нужен
// для правки отметок тапами — здесь чистый просмотр; отметки раньше
// создания уже посчитаны). Рисуются только видимые столбцы; подсчёт
// кэшируется в состоянии и пересчитывается только при смене
// отметок/конфига/заметки (урок ленты: перетаскивание не ходит по
// всей истории).
//
// ПОДПИСИ: под столбцом — месяц («окт»); год — у января и у левого
// видимого столбца (правило §4 ленты); сосед справа от
// всегда-подписанного не подписывается (метка с годом шире столбца,
// иначе слипаются). Взаимодействий нет — только просмотр, отметки
// пишутся лентой «Календарь».
// ─────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart';
import '../core/habit/habit_config.dart';
import '../core/habit/habit_frequency.dart'
    show
        maxWeekdayFrequency,
        monthStartOf,
        weekdayFrequency,
        weekdayOccurrencesInMonth;
import '../state/app_font_settings.dart' show appFontSettingsProvider;
import '../state/app_state.dart';
import 'appearance.dart';
import 'common_controls.dart';

const List<String> _weekdayLabels = <String>[
  'пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс',
];

const List<String> _monthLabels = <String>[
  'янв', 'фев', 'мар', 'апр', 'май', 'июн',
  'июл', 'авг', 'сен', 'окт', 'ноя', 'дек',
];

int _clampInt(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

double _clampDouble(double v, double lo, double hi) =>
    v < lo ? lo : (v > hi ? hi : v);

/// Секция «Частота» в редакторе: подпись + сетка кружков. Сама читает
/// заметку и отметки из appState (как «История» и «Календарь»);
/// конфиг — живой буфер блока «Привычка»: кружки перестраиваются до
/// сохранения, отметки пишутся сразу.
class HabitFrequencySection extends ConsumerWidget {
  const HabitFrequencySection({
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
    return HabitFrequencyChart(
      note: row.note,
      habit: config,
      marks: row.habitMarks,
      // Шрифт программы — из настроек: подписи месяцев рисуются
      // TextPainter'ом, шрифт темы до них не доходит.
      fontFamily: ref.watch(appFontSettingsProvider).family,
    );
  }
}

/// Сетка частоты: столбцы-месяцы (прокрутка), строки — дни недели.
class HabitFrequencyChart extends StatefulWidget {
  const HabitFrequencyChart({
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
  State<HabitFrequencyChart> createState() => _HabitFrequencyChartState();
}

class _HabitFrequencyChartState extends State<HabitFrequencyChart> {
  /// Смещение от правого края в целых МЕСЯЦАХ (0 = текущий месяц у
  /// правого края). Правый край неподвижен (сегодня), поэтому рост
  /// истории влево не сдвигает вид.
  int _rightMonths = 0;

  /// «Сырое» смещение на время перетаскивания — для накопления дельт
  /// без потери остатка при квантовании.
  double _dragScroll = double.nan;

  /// Кэш подсчёта (урок ленты): карта частоты, её максимум и левая
  /// граница считаются одним проходом при смене отметок/конфига/
  /// заметки — перетаскивание и тапы по ним не ходят.
  late Map<DateTime, List<int>> _freq;
  late int _maxFreq;
  late DateTime _leftMonth;

  @override
  void initState() {
    super.initState();
    _recompute();
  }

  @override
  void didUpdateWidget(HabitFrequencyChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.marks, widget.marks) ||
        !identical(oldWidget.habit, widget.habit) ||
        !identical(oldWidget.note, widget.note)) {
      _recompute();
    }
  }

  void _recompute() {
    _freq = weekdayFrequency(widget.habit, widget.marks);
    _maxFreq = maxWeekdayFrequency(_freq);
    // Левая граница — месяц min(дата создания, ранняя отметка):
    // отметка задним числом раньше создания расширяет историю назад
    // (как у ленты). Запаса нет — просмотр, не правка.
    DateTime left = monthStartOf(widget.note.createdAt);
    for (final HabitMark m in widget.marks) {
      final DateTime d = monthStartOf(m.date);
      if (d.isBefore(left)) left = d;
    }
    _leftMonth = left;
  }

  @override
  Widget build(BuildContext context) {
    final double pitch = AppAppearance.habitFreqPitch;
    final double gridH = 7 * pitch;
    final double labelH = AppAppearance.habitFreqLabelHeight;

    final bool numeric = widget.habit.type == HabitType.numeric;

    // Число месяцев от левой границы до текущего включительно.
    final DateTime today = DateTime.now();
    final int n =
        (today.year - _leftMonth.year) * 12 + (today.month - _leftMonth.month) + 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionLabel('Частота'),
        const SizedBox(height: 2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints cons) {
                  // Ширина — ЦЕЛОЕ число столбцов: в покое ничего не
                  // обрезано ни слева, ни справа.
                  int cols = (cons.maxWidth / pitch).floor();
                  if (cols < 1) cols = 1;
                  final double width = cols * pitch;
                  final double maxScroll =
                      math.max(0.0, (n - cols) * pitch);
                  final int maxMonths = math.max(0, n - cols);
                  final int rightMonths =
                      _clampInt(_rightMonths, 0, maxMonths);
                  // Индекс левого видимого месяца; при короткой истории
                  // отрицателен — месяцы прижаты вправо (пусто слева).
                  final int first = n - cols - rightMonths;

                  return Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: width,
                      height: gridH + 2 + labelH,
                      child: GestureDetector(
                        key: const ValueKey('habit_freq_chart'),
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragStart: (DragStartDetails _) {
                          _dragScroll = maxScroll - rightMonths * pitch;
                        },
                        onHorizontalDragUpdate: (DragUpdateDetails d) {
                          if (_dragScroll.isNaN) return;
                          // Накапливаем «сырое» смещение, показываем —
                          // квантованным до целого месяца прямо во
                          // время перетаскивания.
                          _dragScroll = _clampDouble(
                              _dragScroll - d.delta.dx, 0, maxScroll);
                          final int m = _clampInt(
                              ((maxScroll - _dragScroll) / pitch).round(),
                              0,
                              maxMonths);
                          if (m != _rightMonths) {
                            setState(() => _rightMonths = m);
                          }
                        },
                        onHorizontalDragEnd: (DragEndDetails _) {
                          _dragScroll = double.nan;
                        },
                        onHorizontalDragCancel: () {
                          _dragScroll = double.nan;
                        },
                        child: CustomPaint(
                          size: Size(width, gridH + 2 + labelH),
                          painter: _FreqPainter(
                            freq: _freq,
                            maxFreq: _maxFreq,
                            numeric: numeric,
                            leftMonth: _leftMonth,
                            first: first,
                            cols: cols,
                            fontFamily: widget.fontFamily,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            // Неподвижные подписи дней недели справа (как у ленты).
            Column(
              children: <Widget>[
                for (int r = 0; r < 7; r++)
                  SizedBox(
                    width: pitch,
                    height: pitch,
                    child: Center(
                      child: Text(
                        _weekdayLabels[r],
                        style: TextStyle(
                          fontSize: AppAppearance.previewFontSize,
                          color: AppAppearance.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// Рисунок видимых столбцов-месяцев: 7 кружков + подпись месяца снизу.
class _FreqPainter extends CustomPainter {
  _FreqPainter({
    required this.freq,
    required this.maxFreq,
    required this.numeric,
    required this.leftMonth,
    required this.first,
    required this.cols,
    required this.fontFamily,
  });

  final Map<DateTime, List<int>> freq;

  /// Знаменатель numeric-кружков: максимум по всей истории (≥ 1).
  final int maxFreq;

  final bool numeric;

  /// Первый месяц истории (первое число).
  final DateTime leftMonth;

  /// Шрифт подписей — выбранный в настройках программы.
  final String fontFamily;

  /// Индекс левого видимого месяца (может быть < 0 — пусто слева).
  final int first;

  final int cols;

  @override
  void paint(Canvas canvas, Size size) {
    final double pitch = AppAppearance.habitFreqPitch;
    final double gridH = 7 * pitch;
    final double labelTop = gridH + 2;
    final double labelH = AppAppearance.habitFreqLabelHeight;

    // Максимальный радиус кружка — как в оригинале: клетка × 0.3
    // (отступ 20% с каждой стороны).
    final double maxRadius = AppAppearance.habitFreqCellSize * 0.3;
    final List<Color> fills = <Color>[
      AppAppearance.habitFreqDotFill0,
      AppAppearance.habitFreqDotFill1,
      AppAppearance.habitFreqDotFill2,
      AppAppearance.habitFreqDotFill3,
    ];

    // Левый видимый столбец С месяцем (пустые столбцы слева не
    // подписываются): всегда с годом; его правый сосед — без подписи
    // (метка с годом шире столбца — как у ленты).
    final int leftLabeledCol = math.max(0, -first);

    for (int c = 0; c < cols; c++) {
      final int i = first + c;
      if (i < 0) continue; // история короче экрана — пусто слева
      final DateTime month =
          DateTime(leftMonth.year, leftMonth.month + i, 1);

      // Кружки: строка r — день недели (0 = пн).
      final List<int>? counts = freq[month];
      final List<int>? occurrences =
          numeric ? null : weekdayOccurrencesInMonth(month);
      for (int r = 0; r < 7; r++) {
        final int value = counts?[r] ?? 0;
        if (value <= 0) continue; // нет вклада — нет кружка
        final int denominator = numeric ? maxFreq : (occurrences?[r] ?? 0);
        final double scale = denominator <= 0
            ? 0
            : math.min(1.0, value / denominator);
        if (scale <= 0) continue;
        // Уровень заливки — по доле (как индекс цвета в оригинале,
        // но ч/б).
        final int idx = math.min(3, (3 * scale).round());
        final Paint p = Paint()..color = fills[idx];
        canvas.drawCircle(
          Offset(c * pitch + pitch / 2, r * pitch + pitch / 2),
          maxRadius * scale,
          p,
        );
      }

      // Подпись месяца под столбцом; сосед always-подписанного — мимо.
      if (c == leftLabeledCol + 1) continue;
      final bool withYear = c == leftLabeledCol || month.month == 1;
      final String text = _monthLabels[month.month - 1] +
          (withYear ? ' ${month.year}' : '');
      _text(canvas, text, c * pitch + pitch / 2, labelTop, labelH,
          AppAppearance.textSecondary);
    }
  }

  void _text(
    Canvas canvas,
    String s,
    double cx,
    double top,
    double h,
    Color color,
  ) {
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
    tp.paint(canvas, Offset(cx - tp.width / 2, top + (h - tp.height) / 2));
  }

  @override
  bool shouldRepaint(_FreqPainter old) =>
      old.first != first ||
      old.cols != cols ||
      old.numeric != numeric ||
      old.maxFreq != maxFreq ||
      old.leftMonth != leftMonth ||
      old.fontFamily != fontFamily ||
      !identical(old.freq, freq);
}