// ─────────────────────────────────────────────────────────────────────────
// task_calendar_row.dart — календарь в строке списка задач
//
// Показывается НИЖЕ остальных свойств задачи (галерея, примечания,
// рисунок) — та точка вставки, куда его ставит task_row.dart.
// Клики пустые: ни день, ни значок пока не реагируют (API колбэков у
// сетки готово, логика появится вместе с динамическими слоями).
//
// Высота — из настроек программы: weekly/monthly — высота ОДНОГО
// периода, поэтому общая высота растёт с числом периодов.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calendar/task_calendar.dart';
import '../../core/db/app_database.dart' show FieldCodes;
import '../../state/calendar_providers.dart' show calendarDataProvider;
import 'calendar_grid.dart';

class TaskCalendarRow extends ConsumerWidget {
  const TaskCalendarRow({super.key, required this.attrs});

  /// Параметры задачи (note_attributes): календарь — код 29.
  final Map<int, String> attrs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = taskCalendarFromJson(attrs[FieldCodes.calendar]);
    if (settings == null || !settings.enabled) return const SizedBox.shrink();

    // Слои и высоты — один снимок на приложение; пока не загрузился,
    // строку не трогаем (появится следующим кадром).
    final data = ref.watch(calendarDataProvider).value;
    if (data == null) return const SizedBox.shrink();

    final layers = data.pickLayers(settings.layerUuids);
    final double height =
        (settings.mode == CalendarMode.week ? data.heights.weekly : data.heights.monthly)
            .toDouble();

    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 2),
      child: CalendarGrid(
        mode: settings.mode,
        periodsBack: settings.periodsBack,
        periodsForward: settings.periodsForward,
        layers: layers,
        height: height,
        // editingLayerId не задан: в строке списка дни не кликабельны.
      ),
    );
  }
}
