// ─────────────────────────────────────────────────────────────────────────
// habit_overview.dart — блок «Обзор» в редакторе (булева привычка):
// кольцо силы сегодня + колонки Сила / Месяц / Год / Всего
//
// Порт OverviewCardView из Loop Habit Tracker на рельсы проекта:
//  - кольцо — наш HabitRing (habit_ring.dart): дуга = сила 0..1,
//    чёрное на белом, тап без действия (согласовано ранее);
//  - «Сила» — сила сегодня в процентах; «Месяц» и «Год» — изменение
//    за 30 и 365 дней: знак «+»/«−», просадка — серым (в Loop
//    неактивным цветом);
//  - «Всего» — число ручных «да» за всю историю;
//  - числа — core/habit/habit_overview.dart (порт
//    OverviewCardPresenter из Loop).
//
// Показывается ТОЛЬКО у булевой привычки; числовой — «Цель»
// (habit_target.dart). Переключает редактор по живому конфигу — как
// overviewCard / targetCard в ShowHabitView Loop. Конфиг — живой
// буфер блока «Привычка»: проценты пересчитываются сразу при смене
// параметров, до сохранения; отметки читаются из appState.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/habit/habit_config.dart';
import '../core/habit/habit_overview.dart';
import '../state/app_state.dart';
import 'appearance.dart';
import 'common_controls.dart';
import 'habit_ring.dart';

/// «+N%» / «−N%» — знак, модуль в процентах, без дробной части.
String _diffText(double d) {
  final int p = (d.abs() * 100).round();
  return '${d >= 0 ? '+' : '−'}$p%';
}

/// Сила в процентах без дробной части: 0..100%.
String _percentText(double v) => '${(v * 100).round()}%';

/// Секция «Обзор»: подпись + строка статистики с кольцом.
class HabitOverviewSection extends ConsumerWidget {
  const HabitOverviewSection({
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

    final HabitOverview o =
        habitOverview(config, row.note.createdAt, row.habitMarks);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionLabel('Обзор'),
        const SizedBox(height: 2),
        Row(
          children: <Widget>[
            // Кольцо силы сегодня — как в кольце строки задачи.
            SizedBox(
              width: AppAppearance.habitOverviewRingBox,
              child: Center(
                child: HabitRing(
                  strength: o.scoreToday,
                  size: AppAppearance.habitOverviewRingSize,
                ),
              ),
            ),
            _stat(
              _percentText(o.scoreToday),
              'Сила',
              AppAppearance.textPrimary,
            ),
            // Просадка (дифф < 0) — серым, рост — основным.
            _stat(
              _diffText(o.scoreMonthDiff),
              'Месяц',
              o.scoreMonthDiff >= 0
                  ? AppAppearance.textPrimary
                  : AppAppearance.textSecondary,
            ),
            _stat(
              _diffText(o.scoreYearDiff),
              'Год',
              o.scoreYearDiff >= 0
                  ? AppAppearance.textPrimary
                  : AppAppearance.textSecondary,
            ),
            _stat('${o.totalCount}', 'Всего', AppAppearance.textPrimary),
          ],
        ),
      ],
    );
  }

  /// Колонка статистики: значение, под ним — подпись.
  Widget _stat(String value, String label, Color color) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            children: <Widget>[
              Text(
                value,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(
                  fontSize: AppAppearance.previewFontSize,
                  color: AppAppearance.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
}