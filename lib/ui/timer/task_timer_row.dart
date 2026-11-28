// ─────────────────────────────────────────────────────────────────────────
// task_timer_row.dart — таймер/секундомер в строке списка задач
//
// Показывается НИЖЕ остальных свойств задачи (после календаря). Настроек
// здесь нет: режим и целевое значение задаются в редакторе, в строке
// можно только пустить/поставить на паузу/сбросить (ТЗ). Цифры и кнопки —
// общие с настройками (task_timer_controls.dart), поэтому и мигание по
// завершении выглядит так же.
//
// Строка «живёт» отдельно от списка: тикает общий сеансовый Notifier
// (state/task_timers.dart), поэтому перерисовывается только сам виджет.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/timer/task_timer.dart';
import '../../state/task_timers.dart';
import 'task_timer_controls.dart';

class TaskTimerRow extends ConsumerStatefulWidget {
  const TaskTimerRow({
    super.key,
    required this.noteId,
    required this.settings,
  });

  final int noteId;

  /// Настройки свойства из параметров задачи (код 30).
  final TaskTimerSettings settings;

  @override
  ConsumerState<TaskTimerRow> createState() => _TaskTimerRowState();
}

class _TaskTimerRowState extends ConsumerState<TaskTimerRow> {
  @override
  void initState() {
    super.initState();
    _syncRuntimeAfterFrame(widget.settings);
  }

  @override
  void didUpdateWidget(TaskTimerRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.noteId != widget.noteId ||
        oldWidget.settings != widget.settings) {
      _syncRuntimeAfterFrame(widget.settings);
    }
  }

  /// Сверку с настройками — после кадра: она меняет состояние провайдера,
  /// а менять его прямо во время сборки дерева нельзя (соседние строки
  /// могут уже строиться в этом кадре).
  void _syncRuntimeAfterFrame(TaskTimerSettings settings) {
    final noteId = widget.noteId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(taskTimersProvider.notifier).applySettings(noteId, settings);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.settings.enabled) return const SizedBox.shrink();

    final runtime = ref.watch(
      taskTimersProvider.select((all) => all[widget.noteId]),
    );
    // Отсчёт ещё не создан (первый кадр) — показываем исходное значение.
    final view =
        runtime ??
        TaskTimerRuntime(
          mode: widget.settings.mode,
          targetSeconds: widget.settings.targetSeconds,
        );
    final timers = ref.read(taskTimersProvider.notifier);

    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Табло сжимается, если строке не хватает ширины (крупные цифры,
          // системный масштаб): иначе переполнение рисовалось бы поверх
          // мини-истории привычки справа. Кнопки не сжимаются.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: TimerTimeText(
                seconds: view.displaySeconds,
                blinking: view.finished,
              ),
            ),
          ),
          const SizedBox(width: 2),
          TimerButtons(
            running: view.running,
            canReset: view.canReset,
            onStartPause: () => timers.toggle(widget.noteId),
            onReset: () => timers.reset(widget.noteId),
          ),
        ],
      ),
    );
  }
}
