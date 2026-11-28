// ─────────────────────────────────────────────────────────────────────────
// habit_target.dart — блок «Цель» в редакторе (числовая привычка):
// полосы «сделано / осталось» по текущим периодам
//
// Порт TargetChart / TargetCardView из Loop Habit Tracker на рельсы
// проекта:
//  - строки — текущие периоды: «Сегодня» / «Неделя» / «Месяц» /
//    «Квартал» / «Год» (набор — по частоте, как в Loop); подпись
//    слева, полоса справа;
//  - полоса: выполненная часть — чёрная, остаток — бледная дорожка;
//    число сделанного — белым на чёрном, остаток — серым на дорожке;
//    текст рисуется, только если помещается в свою часть полосы (как
//    measureText в оригинале); доля больше нуля, но тоньше штриха —
//    показать хотя бы скруглённый штрих;
//  - числа — core/habit/habit_target.dart (порт TargetCardPresenter
//    из Loop): суммы вычисленных записей и цели периодов за вычетом
//    дневных долей пропусков.
//
// Показывается ТОЛЬКО у числовой привычки; булевой — «Обзор»
// (habit_overview.dart). Переключает редактор по живому конфигу —
// как targetCard / overviewCard в ShowHabitView Loop. Конфиг — живой
// буфер: полосы пересчитываются сразу при смене параметров, до
// сохранения; отметки читаются из appState.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/habit/habit_bars.dart' show HabitBarPeriod;
import '../core/habit/habit_config.dart';
import '../core/habit/habit_target.dart';
import '../state/app_font_settings.dart' show appFontSettingsProvider;
import '../state/app_state.dart';
import 'appearance.dart';
import 'common_controls.dart';

/// Подпись периода строки «Цели».
String _periodLabel(HabitBarPeriod p) {
  switch (p) {
    case HabitBarPeriod.day:
      return 'Сегодня';
    case HabitBarPeriod.week:
      return 'Неделя';
    case HabitBarPeriod.month:
      return 'Месяц';
    case HabitBarPeriod.quarter:
      return 'Квартал';
    case HabitBarPeriod.year:
      return 'Год';
  }
}

/// Короткое число для полосы: 2 → «2»; 2,5 → «2,5»; 2500 → «2,5k».
/// Нецелое округляется до сотых — цели вида 10/7 не тянут хвост цифр.
String _shortNum(double v) {
  String trim(double x) {
    final double r = (x * 100).roundToDouble() / 100;
    return r == r.roundToDouble()
        ? r.toInt().toString()
        : r.toString().replaceAll('.', ',');
  }

  if (v >= 1000) return '${trim(v / 1000)}k';
  return trim(v);
}

/// Ширина текста этим стилем — «помещается ли в свою часть полосы»
/// (аналог Paint.measureText в TargetChart из Loop).
double _textWidth(String s, TextStyle style) {
  final TextPainter tp = TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  final double w = tp.width;
  tp.dispose();
  return w;
}

/// Секция «Цель»: подпись + строки-периоды с полосами.
class HabitTargetSection extends ConsumerWidget {
  const HabitTargetSection({
    super.key,
    required this.noteId,
    required this.config,
  });

  final int noteId;

  /// Живой конфиг блока «Привычка» (как у остальных секций).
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

    final List<HabitTargetRow> rows =
        habitTargetRows(config, row.note.createdAt, row.habitMarks);

    // Шрифт программы — из настроек: числа полос измеряются и рисуются
    // TextPainter'ом, шрифт темы до них не доходит.
    final String fontFamily = ref.watch(appFontSettingsProvider).family;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionLabel('Цель'),
        const SizedBox(height: 2),
        for (final HabitTargetRow r in rows)
          Padding(
            padding: const EdgeInsets.only(
                bottom: AppAppearance.habitTargetRowGap),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: AppAppearance.habitTargetLabelWidth,
                  child: Text(
                    _periodLabel(r.period),
                    style: const TextStyle(
                      fontSize: AppAppearance.previewFontSize,
                      color: AppAppearance.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: _bar(r, fontFamily)),
              ],
            ),
          ),
      ],
    );
  }

  /// Полоса одной строки: дорожка + выполненная часть + числа.
  Widget _bar(HabitTargetRow r, String fontFamily) {
    final double h = AppAppearance.habitTargetBarHeight;
    final double pad = AppAppearance.habitTargetTextPad;

    // Доля выполненного; цель 0 — полоса полная (как в Loop).
    final double pct =
        r.target > 0 ? math.min(1.0, r.value / r.target) : 1.0;

    // Числа измеряются и рисуются TextPainter — шрифт темы сюда не
    // доходит, задаём явно.
    final TextStyle doneStyle = TextStyle(
      fontSize: AppAppearance.previewFontSize,
      color: AppAppearance.habitTargetDoneText,
      fontFamily: fontFamily,
    );
    final TextStyle remainStyle = TextStyle(
      fontSize: AppAppearance.previewFontSize,
      color: AppAppearance.habitTargetRemainText,
      fontFamily: fontFamily,
    );
    final String doneText = _shortNum(r.value);
    final String remainText = _shortNum(math.max(0.0, r.target - r.value));

    return SizedBox(
      height: h,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints cons) {
          final double w = cons.maxWidth;
          double done = w * pct;
          // Доля > 0, но тоньше штриха — показать хотя бы штрих.
          if (pct > 0 && done < AppAppearance.habitTargetBarMinFill) {
            done = AppAppearance.habitTargetBarMinFill;
          }
          if (done > w) done = w;
          final bool doneFits =
              done > _textWidth(doneText, doneStyle) + 2 * pad;
          final bool remainFits =
              w - done > _textWidth(remainText, remainStyle) + 2 * pad;
          return ClipRRect(
            borderRadius:
                BorderRadius.circular(AppAppearance.habitTargetBarRadius),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // Дорожка — несделанная часть.
                ColoredBox(color: AppAppearance.habitTargetTrackFill),
                // Выполненная часть — от левого края.
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: done,
                  child: ColoredBox(color: AppAppearance.habitTargetFill),
                ),
                if (doneFits)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: done,
                    child: Center(
                      child: Text(
                        doneText,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.clip,
                        style: doneStyle,
                      ),
                    ),
                  ),
                if (remainFits)
                  Positioned(
                    left: done,
                    top: 0,
                    bottom: 0,
                    width: w - done,
                    child: Center(
                      child: Text(
                        remainText,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.clip,
                        style: remainStyle,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}