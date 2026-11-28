// ─────────────────────────────────────────────────────────────────────────
// task_timer_block.dart — секция «Таймер» в настройках задачи
//
// Режим (секундомер / таймер) и целевое значение таймера — настройки
// задачи: каждая правка пишется сразу одним параметром (код 30) через
// AppState.setTaskTimer → один Ctrl+Z. Сам отсчёт — сеансовое состояние
// (state/task_timers.dart): в отмену не входит.
//
// Введённое в поля значение фиксируется по Enter, пуску, смене режима и
// при выходе из редактора: блок отдаёт черновик наружу (onTargetChanged),
// потому что при выходе он может быть уже не построен (ListView ленивый).
//
// Строка одна: слева табло, справа кнопки-иконки. В режиме таймера, пока
// отсчёт не начат, вместо табло — инлайн-поля HH : MM : SS (тот же
// моноширинный шрифт и размер): после пуска они превращаются в обычное
// HH:MM:SS, после сброса возвращаются.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/timer/task_timer.dart';
import '../../state/app_state.dart' show appStateProvider;
import '../../state/task_timers.dart';
import '../appearance.dart';
import '../common_controls.dart';
import 'task_timer_controls.dart';

class TaskTimerBlock extends ConsumerStatefulWidget {
  const TaskTimerBlock({
    super.key,
    required this.noteId,
    required this.settings,
    this.onTargetChanged,
  });

  final int noteId;

  /// Настройки свойства из параметров задачи (код 30).
  final TaskTimerSettings settings;

  /// Черновик значения из полей HH/MM/SS: редактор сохраняет его при
  /// выходе, даже если отсчёт не запускали. К моменту выхода блок может
  /// быть уже не построен (ListView ленивый) — потому значение идёт
  /// наружу, а не читается по GlobalKey.
  final ValueChanged<int>? onTargetChanged;

  @override
  ConsumerState<TaskTimerBlock> createState() => _TaskTimerBlockState();
}

class _TaskTimerBlockState extends ConsumerState<TaskTimerBlock> {
  late final TextEditingController _hours;
  late final TextEditingController _minutes;
  late final TextEditingController _seconds;

  @override
  void initState() {
    super.initState();
    final parts = timerPartsOf(widget.settings.targetSeconds);
    _hours = TextEditingController(text: _two(parts.hours));
    _minutes = TextEditingController(text: _two(parts.minutes));
    _seconds = TextEditingController(text: _two(parts.seconds));
    _syncRuntimeAfterFrame(widget.settings);
  }

  @override
  void didUpdateWidget(TaskTimerBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.noteId == widget.noteId &&
        oldWidget.settings == widget.settings) {
      return;
    }
    // Настройки сменились снаружи (или сохранились нашей же правкой):
    // живой отсчёт сверяем, поля показывают сохранённое значение.
    _syncRuntimeAfterFrame(widget.settings);
    _writeFields(widget.settings);
    // Поля показали сохранённое значение — черновик редактора выравниваем
    // по нему (Enter, пуск, смена режима, отмена Ctrl+Z).
    widget.onTargetChanged?.call(widget.settings.targetSeconds);
  }

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    _seconds.dispose();
    super.dispose();
  }

  void _syncRuntime(TaskTimerSettings settings) {
    ref
        .read(taskTimersProvider.notifier)
        .applySettings(widget.noteId, settings);
  }

  /// Сверку с настройками при монтировании/смене настроек — после кадра:
  /// она меняет состояние провайдера, а во время сборки дерева нельзя.
  void _syncRuntimeAfterFrame(TaskTimerSettings settings) {
    final noteId = widget.noteId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(taskTimersProvider.notifier).applySettings(noteId, settings);
    });
  }

  void _writeFields(TaskTimerSettings settings) {
    final parts = timerPartsOf(settings.targetSeconds);
    _hours.text = _two(parts.hours);
    _minutes.text = _two(parts.minutes);
    _seconds.text = _two(parts.seconds);
  }

  Future<void> _setMode(TaskTimerMode mode) async {
    if (widget.settings.mode == mode) return;
    // Переключение режима сбрасывает текущее состояние (ТЗ): applySettings
    // увидит другой режим и начнёт отсчёт заново. Введённое в поля
    // значение фиксируем сразу — как по Enter (без пуска).
    final next = widget.settings.copyWith(
      mode: mode,
      targetSeconds: _targetFromFields(),
    );
    await ref.read(appStateProvider.notifier).setTaskTimer(widget.noteId, next);
    _syncRuntime(next);
    _writeFields(next);
    widget.onTargetChanged?.call(next.targetSeconds);
  }

  /// Секунды из текущего текста полей (с клампами, как у _commitTarget).
  int _targetFromFields() => timerSecondsFromParts(
        hours: int.tryParse(_hours.text.trim()) ?? 0,
        minutes: int.tryParse(_minutes.text.trim()) ?? 0,
        seconds: int.tryParse(_seconds.text.trim()) ?? 0,
      );

  /// Прочитать поля, подрезать до допустимых пределов и сохранить
  /// целевое значение (если оно изменилось).
  Future<TaskTimerSettings> _commitTarget() async {
    final next = widget.settings.copyWith(
      targetSeconds: _targetFromFields(),
    );
    _writeFields(next); // вне диапазона — показываем подрезанное
    if (next != widget.settings) {
      await ref
          .read(appStateProvider.notifier)
          .setTaskTimer(widget.noteId, next);
    }
    _syncRuntime(next);
    return next;
  }

  Future<void> _startPause() async {
    final timers = ref.read(taskTimersProvider.notifier);
    final runtime = ref.read(taskTimersProvider)[widget.noteId];
    if (runtime?.running ?? false) {
      timers.pause(widget.noteId);
      return;
    }
    // Пуск из полей: сначала зафиксировать введённое значение (и его же
    // передать сверке — виджет ещё не успел пересобраться с новой
    // настройкой).
    var settings = widget.settings;
    if (settings.mode == TaskTimerMode.timer) {
      settings = await _commitTarget();
    }
    _syncRuntime(settings); // отсчёт мог ещё не создаться (первый кадр)
    timers.start(widget.noteId);
  }

  void _reset() {
    ref.read(taskTimersProvider.notifier).reset(widget.noteId);
    _writeFields(widget.settings);
  }

  Widget _partField(TextEditingController controller, double width) {
    return SizedBox(
      width: width,
      child: TextField(
        controller: controller,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: AppAppearance.timerTextStyle(),
        decoration: thinFieldDecoration(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 2,
            vertical: 2,
          ),
        ),
        // Enter — «установить»: значение сохраняется и показывается в том
        // же формате HH:MM:SS (табло подставит его при пуске). Каждое
        // изменение текста — черновик для редактора (сохранение при выходе).
        onChanged: (_) => widget.onTargetChanged?.call(_targetFromFields()),
        onSubmitted: (_) => _commitTarget(),
      ),
    );
  }

  Widget _buildPartsFields() {
    final colon = Text(':', style: AppAppearance.timerTextStyle());
    // Размер зафиксирован, как у табло (min = max = 1): поля — ровно 20 sp
    // на Windows и Android, системный масштаб их не раздувает.
    return MediaQuery.withClampedTextScaling(
      minScaleFactor: 1,
      maxScaleFactor: 1,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _partField(_hours, 52),
          colon,
          _partField(_minutes, 38),
          colon,
          _partField(_seconds, 38),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final runtime = ref.watch(
      taskTimersProvider.select((all) => all[widget.noteId]),
    );
    final view =
        runtime ??
        TaskTimerRuntime(
          mode: widget.settings.mode,
          targetSeconds: widget.settings.targetSeconds,
        );
    final showFields =
        widget.settings.mode == TaskTimerMode.timer && !view.started;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('Таймер'),
        Row(
          children: [
            const Text(
              'Режим',
              style: TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
            const SizedBox(width: 6),
            SegmentChip(
              text: 'Секундомер',
              active: widget.settings.mode == TaskTimerMode.stopwatch,
              onTap: () => _setMode(TaskTimerMode.stopwatch),
            ),
            SegmentChip(
              text: 'Таймер',
              active: widget.settings.mode == TaskTimerMode.timer,
              onTap: () => _setMode(TaskTimerMode.timer),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            if (showFields)
              _buildPartsFields()
            else
              TimerTimeText(
                seconds: view.displaySeconds,
                blinking: view.finished,
              ),
            const SizedBox(width: 4),
            TimerButtons(
              running: view.running,
              canReset: view.canReset,
              onStartPause: _startPause,
              onReset: _reset,
            ),
          ],
        ),
      ],
    );
  }
}

String _two(int n) => n.toString().padLeft(2, '0');
