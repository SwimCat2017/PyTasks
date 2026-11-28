// Лента-календарь привычки: секция «Календарь» в редакторе (HabitHistorySection)
// и общие хелперы отметок — editHabitMark, habitValueShort — которыми
// пользуется и мини-история в строке задачи (task_row.dart).
//
// СЕТКА: 7 строк (пн–вс), столбец — календарная неделя (пн–вс). Позиция
// клетки считается ТОЛЬКО по её дате: столбец — номер недели от левой
// границы, строка — индекс дня недели. Поэтому дни одной недели идут
// строго друг под другом (раньше раскладывались «лесенкой»).
//
// ГРАНИЦА СЛЕВА: понедельник недели самой ранней строки отметок (или
// даты создания, если отметок нет) минус historyLeftMarginWeeks недель —
// историю можно править и левее первой заполненной даты (клетки запаса
// прозрачны и кликабельны). Правый край — сегодня; клетки после сегодня
// не рисуются.
//
// ОФОРМЛЕНИЕ: в клетке — число дня месяца; заливка — четыре уровня,
// уровень за день решает habitDayLevel (habit_config.dart): выполнено /
// частично / «периодичность позволяет пропуск» (интервал ещё открыт или
// его квота выполнена) / пусто. «Не выполнил» и «нет отметки» — одно и
// то же, без исключений; сетка интервалов — от min(создание, самая
// ранняя отметка) (согласовано 2026-10-25). Цвета — геттеры
// AppAppearance.habitCell* (UI_RULES §3).
// Подписи
// месяцев — над первой ПОЛНОЙ неделей месяца; левый видимый столбец
// подписан всегда, с годом (UI_RULES §4).
//
// ПРОКРУТКА: только горизонтальная, с квантованием до целого дня прямо
// во время перетаскивания, старт с правого края (текущая неделя); колесо
// мыши лентой не перехватывается — скроллит редактор.
//
// Сигнатуры обёрток — исходные: editHabitMark(context, habit, value,
// onApply) и HabitHistorySection(noteId:, config:) — task_row.dart и
// editor_screen.dart не меняются. Секция сама читает заметку и отметки
// из appState — после каждого тапа лента перерисовывается живьём.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart';
import '../core/habit/habit_config.dart';
import '../state/app_state.dart';
import 'appearance.dart';
import 'common_controls.dart';

/// Запас прокрутки левее первой даты истории, в неделях.
const int historyLeftMarginWeeks = 12;

const List<String> _weekdayLabels = <String>[
  'пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс',
];

const List<String> _monthLabels = <String>[
  'янв', 'фев', 'мар', 'апр', 'май', 'июн',
  'июл', 'авг', 'сен', 'окт', 'ноя', 'дек',
];

/// Дата без времени (сравниваем только нормализованные — UI_RULES §2).
DateTime _day(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

/// Понедельник недели, в которую попадает дата.
DateTime _mondayOf(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// Дата через n дней (конструктор сам нормализует переполнение).
DateTime _addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

int _clampInt(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

double _clampDouble(double v, double lo, double hi) =>
    v < lo ? lo : (v > hi ? hi : v);

/// Числовой текст для поля ввода диалога (хранение ×1000): 1500 → «1,5».
String _numToEditText(int encoded) {
  final double v = encoded / 1000;
  return v == v.roundToDouble()
      ? v.toInt().toString()
      : v.toString().replaceAll('.', ',');
}

/// Короткий числовой текст для клетки мини-истории: 2500000 → «2,5k».
String _numToShortText(int encoded) {
  double v = encoded / 1000;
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

/// Короткий текст значения отметки (мини-история в строке задачи):
/// «да» → ✓, «пропуск» → −, числовое → короткое число (÷1000).
String habitValueShort(int value) {
  if (value == 2) return '✓';
  if (value == 1) return '−';
  return _numToShortText(value);
}

/// Тап по дню: ДИАЛОГИ — ленте «История» в редакторе и числовым ячейкам
/// мини-истории в списке. boolean в списке ходит ЦИКЛОМ без диалога
/// (nextBooleanMark, habit_config.dart) — там символы ✓/−/пусто видны
/// (согласовано 2026-10-25).
///
/// boolean: диалог выбора — Выполнено / Пропуск / Без отметки.
/// numeric: диалог значения — Сохранить / Удалить / Отмена; хранение ×1000.
/// Новое значение пишется через onApply — вызов setCompletion остаётся у
/// места тапа (у него есть note.id и дата). Один тап = одна запись в
/// undo-журнале (один Ctrl+Z).
Future<void> editHabitMark(
  BuildContext context,
  HabitConfig habit,
  int? value,
  void Function(int?) onApply,
) async {
  if (habit.type == HabitType.numeric) {
    await _editNumericMark(context, habit, value, onApply);
    return;
  }
  // boolean: 2 — выполнено, 1 — пропуск, 0 — без отметки, null — отмена.
  final int? r = await showDialog<int>(
    context: context,
    builder: (_) => _BooleanMarkDialog(value: value),
  );
  if (r == null) return; // Esc / тап мимо диалога — без записи.
  if (r == 0) {
    onApply(null); // «Без отметки» — день пустой (это НЕ «пропуск»).
  } else {
    onApply(r);
  }
}

/// Диалог отметки boolean-привычки: Выполнено / Пропуск / Без отметки.
/// Текущее состояние выделено (как клетка «выполнено»: чёрная заливка,
/// текст белым); тап по варианту сразу применяет и закрывает; Отмена —
/// кнопка, Esc или тап мимо. Контроллера нет — состояние не нужно.
class _BooleanMarkDialog extends StatelessWidget {
  const _BooleanMarkDialog({required this.value});

  /// Текущее значение отметки: null — нет, 1 — пропуск, 2 — выполнено.
  final int? value;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Отметка'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _option(context, 'Выполнено', value == 2, 2, Icons.check),
          _option(context, 'Пропуск', value == 1, 1, Icons.remove),
          _option(context, 'Без отметки', value == null, 0, null),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
      ],
    );
  }

  Widget _option(
    BuildContext context,
    String label,
    bool selected,
    int code,
    IconData? icon,
  ) {
    // Цвет текста и иконки: на выбранной кнопке (чёрная заливка) —
    // белый, на обычной — основной.
    final Color fg = selected
        ? AppAppearance.habitCellDoneText
        : AppAppearance.textPrimary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: InkWell(
        onTap: () => Navigator.pop(context, code),
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? AppAppearance.habitCellDoneFill
                : AppAppearance.background,
            border: Border.all(
              color: selected
                  ? AppAppearance.textPrimary
                  : AppAppearance.textSecondary,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // Квадратик-превью отметки — как клетки мини-истории в
              // строке задачи: галочка / «−» / пусто.
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: selected
                        ? AppAppearance.habitCellDoneText
                        : AppAppearance.textSecondary,
                    width: 0.5,
                  ),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: icon == null ? null : Icon(icon, size: 14, color: fg),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _editNumericMark(
  BuildContext context,
  HabitConfig habit,
  int? value,
  void Function(int?) onApply,
) async {
  // Контроллер поля живёт ВНУТРИ диалога и умирает вместе с его
  // состоянием. Раньше создавался/уничтожался здесь, снаружи: при
  // закрытии по Enter диалог ещё доигрывал анимацию выхода, поле в его
  // дереве перестраивалось — и подписывалось на уже уничтоженный
  // контроллер («used after being disposed», красный экран). Теперь
  // поле и контроллер рождаются и умирают вместе; текст читается ДО
  // закрытия и уезжает в результат диалога.
  final (String, String)? r = await showDialog<(String, String)>(
    context: context,
    builder: (_) => _NumericMarkDialog(
      habit: habit,
      initialText: value != null && value > 1 ? _numToEditText(value) : '',
    ),
  );
  if (r == null) return; // Esc / тап мимо диалога — как «отмена», без записи.
  final (String action, String text) = r;
  if (action == 'save') {
    final double? v = double.tryParse(text.trim().replaceAll(',', '.'));
    // Мусор или отрицательное — как «отмена», без записи.
    if (v != null && v >= 0) {
      // Хранение — значение × 1000.
      onApply((v * 1000).round());
    }
  } else if (action == 'delete') {
    onApply(null);
  }
}

/// Диалог числовой отметки: поле + Сохранить / Удалить / Отмена.
/// Результат — пара (действие, текст): ('save', текст) / ('delete', '') /
/// ('cancel', ''); null — Esc или тап мимо. Текст читается в момент
/// закрытия, пока контроллер жив, — поэтому Enter и кнопка «Сохранить»
/// ведут себя одинаково.
class _NumericMarkDialog extends StatefulWidget {
  const _NumericMarkDialog({
    required this.habit,
    required this.initialText,
  });

  final HabitConfig habit;

  /// Стартовый текст поля (текущее значение, если есть).
  final String initialText;

  @override
  State<_NumericMarkDialog> createState() => _NumericMarkDialogState();
}

class _NumericMarkDialogState extends State<_NumericMarkDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    // Состояние диалога размонтируется ПОСЛЕ того, как маршрут доиграл
    // анимацию выхода, — позже любых перестроек поля. После dispose
    // состояния перестроек поля не бывает по определению.
    _controller.dispose();
    super.dispose();
  }

  void _pop(String action) {
    // Текст читаем СЕЙЧАС — в момент закрытия контроллер ещё жив.
    Navigator.pop(context, (action, _controller.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Отметка'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onSubmitted: (_) => _pop('save'), // Enter = «Сохранить»
        decoration: InputDecoration(
          hintText: widget.habit.unit.isEmpty
              ? 'значение'
              : 'значение, ${widget.habit.unit}',
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: AppAppearance.textSecondary),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: AppAppearance.textPrimary),
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => _pop('cancel'),
          child: const Text('Отмена'),
        ),
        TextButton(
          onPressed: () => _pop('delete'),
          child: const Text('Удалить'),
        ),
        TextButton(
          onPressed: () => _pop('save'),
          child: const Text('Сохранить'),
        ),
      ],
    );
  }
}

/// Секция «Календарь» в редакторе: подпись + лента-календарь.
class HabitHistorySection extends ConsumerWidget {
  const HabitHistorySection({
    super.key,
    required this.noteId,
    required this.config,
  });

  final int noteId;

  /// Живой конфиг блока «Привычка»: редактор обновляет его при каждом
  /// изменении параметров — заливка ленты перестраивается до сохранения.
  /// На запись отметок не влияет: отметки пишутся сразу.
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
    // Заметку не нашли (например, удалена) — секции не место.
    if (row == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionLabel('Календарь'),
        const SizedBox(height: 2),
        HabitHistoryStrip(
          note: row.note,
          habit: config,
          marks: row.habitMarks,
        ),
      ],
    );
  }
}

/// Горизонтальная лента: 7 строк пн–вс, столбцы-недели, неподвижные
/// подписи дней недели справа. Прокрутка — см. шапку файла.
class HabitHistoryStrip extends ConsumerStatefulWidget {
  const HabitHistoryStrip({
    super.key,
    required this.note,
    required this.habit,
    required this.marks,
  });

  final Note note;
  final HabitConfig habit;
  final List<HabitMark> marks;

  @override
  ConsumerState<HabitHistoryStrip> createState() =>
      _HabitHistoryStripState();
}

class _HabitHistoryStripState extends ConsumerState<HabitHistoryStrip> {
  /// Смещение от правого края в целых ДНЯХ (0 = текущая неделя у правого
  /// края). Правый край неподвижен (сегодня), поэтому рост истории влево
  /// не сдвигает вид.
  int _rightDays = 0;

  /// «Сырое» смещение на время перетаскивания — для накопления дельт
  /// без потери остатка при квантовании.
  double _dragScroll = double.nan;

  /// Индекс отметок для быстрого уровня клетки (habit_config.dart):
  /// один проход по истории при смене отметок/конфига/заметки —
  /// прокрутка и тапы по всей истории больше не ходят. До этого
  /// уровень пересчитывал ВСЕ отметки на каждую клетку (~50 клеток ×
  /// тысячи отметок на каждый кадр перетаскивания).
  late HabitMarksIndex _marksIndex;

  @override
  void initState() {
    super.initState();
    _marksIndex = HabitMarksIndex.build(
      widget.habit,
      widget.note.createdAt,
      widget.marks,
    );
  }

  @override
  void didUpdateWidget(HabitHistoryStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.marks, widget.marks) ||
        !identical(oldWidget.habit, widget.habit) ||
        !identical(oldWidget.note, widget.note)) {
      _marksIndex = HabitMarksIndex.build(
        widget.habit,
        widget.note.createdAt,
        widget.marks,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final double cell = AppAppearance.habitCellSize;
    final double pitch = AppAppearance.habitCellPitch;
    final double dayWidth = pitch / 7;
    final double gridHeight = 7 * pitch - (pitch - cell);
    final double monthRowHeight = AppAppearance.habitMonthLabelHeight;

    final DateTime today = _day(DateTime.now());

    // Ориентир левой границы — gridStart индекса отметок: минимальная
    // из дат создания и самой ранней отметки. Индекс уже прошёл по
    // отметкам (один проход при их смене) — здесь повторного прохода
    // по всей истории больше нет.
    final DateTime anchor = _marksIndex.gridStart;

    // Левая граница: понедельник недели самого раннего ориентира минус запас.
    final DateTime leftBound =
        _addDays(_mondayOf(anchor), -7 * historyLeftMarginWeeks);
    final int totalDays = today.difference(leftBound).inDays + 1;
    final int weeks = (totalDays + 6) ~/ 7;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints cons) {
              final double viewport = cons.maxWidth;
              double maxScroll = weeks * pitch - viewport;
              if (maxScroll < 0) maxScroll = 0;
              final int maxDays = (maxScroll / dayWidth).floor();
              final int rightDays = _clampInt(_rightDays, 0, maxDays);
              final double s = maxScroll - rightDays * dayWidth;

              // Видимые столбцы (по запасному с каждой стороны).
              final int colMin =
                  _clampInt((s / pitch).floor() - 1, 0, weeks - 1);
              final int colMax = _clampInt(
                  ((s + viewport) / pitch).floor() + 1, 0, weeks - 1);
              // Левый видимый столбец: первый, чья клетка заходит в экран.
              final int leftVisibleCol =
                  _clampInt(((s - cell) / pitch).floor() + 1, 0, weeks - 1);

              // — Подписи месяцев (скроллятся вместе с сеткой). —
              final List<Widget> monthLabels = <Widget>[];
              for (int c = colMin; c <= colMax; c++) {
                final DateTime monday = _addDays(leftBound, c * 7);
                final bool leftVisible = c == leftVisibleCol;
                // Метка — над первой ПОЛНОЙ неделей месяца: понедельник
                // недели — первое понедельничное число месяца (1–7), и
                // 1-е-понедельник тоже считается: над неделей 1–7 июня 2026
                // стоит «июн». Правило — hasMonthLabel (habit_config.dart).
                final bool firstFull = hasMonthLabel(monday);
                if (!leftVisible && !firstFull) continue;
                // Сосед справа от «всегда подписанного» столбца занят его
                // меткой с годом (она шире клетки) — не слипаемся.
                if (firstFull && !leftVisible && c == leftVisibleCol + 1) {
                  continue;
                }
                final bool withYear = leftVisible || monday.month == 1;
                final String text = _monthLabels[monday.month - 1] +
                    (withYear ? ' ${monday.year}' : '');
                monthLabels.add(Positioned(
                  left: c * pitch - s,
                  top: 0,
                  width: pitch,
                  height: monthRowHeight,
                  child: Text(
                    text,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: TextStyle(
                      fontSize: AppAppearance.previewFontSize,
                      color: AppAppearance.textSecondary,
                    ),
                  ),
                ));
              }

              // — Клетки: число дня месяца + заливка (UI_RULES §3). —
              final List<Widget> cells = <Widget>[];
              for (int c = colMin; c <= colMax; c++) {
                for (int r = 0; r < 7; r++) {
                  final DateTime d = _addDays(leftBound, c * 7 + r);
                  if (d.isAfter(today)) continue; // после сегодня не рисуем
                  cells.add(_cell(
                    date: d,
                    left: c * pitch - s,
                    top: r * pitch,
                    value: _marksIndex.byDay[d],
                    today: today,
                  ));
                }
              }

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (DragStartDetails _) {
                  _dragScroll = s;
                },
                onHorizontalDragUpdate: (DragUpdateDetails d) {
                  if (_dragScroll.isNaN) return;
                  // Накапливаем «сырое» смещение, показываем — квантованным
                  // до целого дня прямо во время перетаскивания (§4).
                  _dragScroll =
                      _clampDouble(_dragScroll - d.delta.dx, 0, maxScroll);
                  final int days = _clampInt(
                      ((maxScroll - _dragScroll) / dayWidth).round(),
                      0,
                      maxDays);
                  if (days != _rightDays) {
                    setState(() {
                      _rightDays = days;
                    });
                  }
                },
                onHorizontalDragEnd: (DragEndDetails _) {
                  _dragScroll = double.nan;
                },
                onHorizontalDragCancel: () {
                  _dragScroll = double.nan;
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: viewport,
                      height: monthRowHeight,
                      child: Stack(children: monthLabels),
                    ),
                    const SizedBox(height: 2),
                    SizedBox(
                      width: viewport,
                      height: gridHeight,
                      child: Stack(children: cells),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        // Неподвижные подписи дней недели справа.
        Column(
          children: <Widget>[
            SizedBox(height: monthRowHeight + 2),
            for (int r = 0; r < 7; r++)
              SizedBox(
                width: pitch,
                height: pitch,
                child: Padding(
                  padding: EdgeInsets.only(bottom: pitch - cell),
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
              ),
          ],
        ),
      ],
    );
  }

  /// Одна клетка ленты: число дня месяца + заливка уровня выполнения.
  Widget _cell({
    required DateTime date,
    required double left,
    required double top,
    required int? value,
    required DateTime today,
  }) {
    final double cell = AppAppearance.habitCellSize;
    final HabitConfig habit = widget.habit;

    // Уровень заливки решает быстрая версия habitDayLevel по индексу
    // отметков (habit_config.dart) — O(1) на клетку: квота интервала
    // уже посчитана индексом, по всей истории на клетку не ходим.
    // Уровень зависит и от соседних дней — индекс хранит счётчики
    // интервалов целиком.
    final int level = habitDayLevelFast(
      habit,
      _marksIndex,
      date,
      today,
    );
    Color fill;
    Color digit = AppAppearance.textPrimary;
    if (level == 3) {
      // Выполнено: чёрная заливка, число белым.
      fill = AppAppearance.habitCellDoneFill;
      digit = AppAppearance.habitCellDoneText;
    } else if (level == 2) {
      // Частично: занимался, план дня не добрал (~45%).
      fill = AppAppearance.habitCellPartialFill;
    } else if (level == 1) {
      // Отметки нет («не выполнил» = «нет отметки»), периодичность
      // позволяет пропуск и интервал ещё открыт (~15%).
      fill = AppAppearance.habitCellMissedFill;
    } else {
      // Пусто: интервал закрыт или привычка ежедневная.
      fill = AppAppearance.habitCellIdleFill;
    }

    return Positioned(
      left: left,
      top: top,
      width: cell,
      height: cell,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => editHabitMark(
          context,
          habit,
          value,
          (v) => ref
              .read(appStateProvider.notifier)
              .setCompletion(widget.note.id, date, v),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            border: date == today
                ? Border.all(color: AppAppearance.textPrimary)
                : null,
          ),
          child: Center(
            child: Text(
              '${date.day}',
              style: TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: digit,
              ),
            ),
          ),
        ),
      ),
    );
  }
}