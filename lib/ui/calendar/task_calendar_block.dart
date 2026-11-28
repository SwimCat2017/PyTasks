// ─────────────────────────────────────────────────────────────────────────
// task_calendar_block.dart — секция «Календарь» в настройках задачи
//
// Здесь только показ и выбор: режим (недельно/месячно), сколько периодов
// назад/вперёд, какие слои программы применить и в каком порядке
// (верхний важнее). Ни импорта, ни стилей слоёв — они в настройках
// программы.
//
// Каждая правка пишется сразу одним параметром задачи (код 29) через
// AppState.setTaskCalendar → одна запись в дневнике → один Ctrl+Z.
// Порядок слоёв — кнопками ↑/↓ (перетаскивание в проекте не используется).
//
// Под календарём — он же в полном виде (высота по контенту): видно, что
// именно получится в строке списка.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calendar/calendar_layer.dart';
import '../../core/calendar/task_calendar.dart';
import '../../core/db/app_database.dart' show FieldCodes;
import '../../state/app_state.dart' show appStateProvider, UiTask;
import '../../state/calendar_providers.dart' show calendarDataProvider;
import '../appearance.dart';
import '../common_controls.dart';
import 'calendar_grid.dart';

class TaskCalendarBlock extends ConsumerStatefulWidget {
  const TaskCalendarBlock({super.key, required this.noteId});

  final int noteId;

  @override
  ConsumerState<TaskCalendarBlock> createState() => _TaskCalendarBlockState();
}

class _TaskCalendarBlockState extends ConsumerState<TaskCalendarBlock> {
  late final TextEditingController _backCtrl;
  late final TextEditingController _forwardCtrl;

  @override
  void initState() {
    super.initState();
    final s = _readSettings();
    _backCtrl = TextEditingController(text: s.periodsBack.toString());
    _forwardCtrl = TextEditingController(text: s.periodsForward.toString());
  }

  @override
  void dispose() {
    _backCtrl.dispose();
    _forwardCtrl.dispose();
    super.dispose();
  }

  /// Текущие настройки задачи из состояния (свежие после каждой правки).
  TaskCalendarSettings _readSettings() {
    final state = ref.read(appStateProvider);
    UiTask? row;
    for (final r in state.rows) {
      if (r.note.id == widget.noteId) {
        row = r;
        break;
      }
    }
    final raw = row?.attrs[FieldCodes.calendar];
    return taskCalendarFromJson(raw) ??
        const TaskCalendarSettings(enabled: true);
  }

  Future<void> _save(TaskCalendarSettings settings) async {
    await ref
        .read(appStateProvider.notifier)
        .setTaskCalendar(widget.noteId, settings);
  }

  Future<void> _setMode(CalendarMode mode) async {
    final s = _readSettings();
    if (s.mode == mode) return;
    final next = s.copyWith(mode: mode).normalized();
    _syncPeriodFields(next);
    await _save(next);
  }

  Future<void> _applyPeriods() async {
    final s = _readSettings();
    final back = int.tryParse(_backCtrl.text) ?? s.periodsBack;
    final forward = int.tryParse(_forwardCtrl.text) ?? s.periodsForward;
    final next = s
        .copyWith(periodsBack: back, periodsForward: forward)
        .normalized();
    _syncPeriodFields(next);
    if (next != s) await _save(next);
  }

  void _syncPeriodFields(TaskCalendarSettings settings) {
    _backCtrl.text = settings.periodsBack.toString();
    _forwardCtrl.text = settings.periodsForward.toString();
  }

  Future<void> _toggleLayer(String uuid, bool on) async {
    final s = _readSettings();
    final ids = <String>[...s.layerUuids];
    if (on) {
      if (!ids.contains(uuid)) ids.add(uuid); // новый слой — в конец (ниже всех)
    } else {
      ids.remove(uuid);
    }
    await _save(s.copyWith(layerUuids: ids).normalized());
  }

  Future<void> _moveLayer(int index, int delta) async {
    final s = _readSettings();
    final ids = <String>[...s.layerUuids];
    final target = index + delta;
    if (index < 0 || index >= ids.length) return;
    if (target < 0 || target >= ids.length) return;
    final moved = ids.removeAt(index);
    ids.insert(target, moved);
    await _save(s.copyWith(layerUuids: ids));
  }

  @override
  Widget build(BuildContext context) {
    // watch — чтобы блок перерисовывался после каждой правки настроек.
    ref.watch(appStateProvider);
    final settings = _readSettings();
    final data = ref.watch(calendarDataProvider).value;
    final bool weekly = settings.mode == CalendarMode.week;
    final int max = TaskCalendarSettings.maxPeriodsFor(settings.mode);

    final selected = <CalendarLayerView>[];
    final rest = <CalendarLayerView>[];
    if (data != null) {
      for (final id in settings.layerUuids) {
        final layer = data.layerByUuid(id);
        if (layer != null) selected.add(layer);
      }
      for (final layer in data.layers) {
        if (!settings.layerUuids.contains(layer.uuid)) rest.add(layer);
      }
    }
    final applied = data == null
        ? const <CalendarLayerView>[]
        : data.pickLayers(settings.layerUuids);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('Календарь'),
        const SizedBox(height: 2),
        Row(
          children: [
            const Text(
              'Режим',
              style: TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
            const SizedBox(width: 6),
            SegmentChip(
              text: 'Недельно',
              active: weekly,
              onTap: () => _setMode(CalendarMode.week),
            ),
            SegmentChip(
              text: 'Месячно',
              active: !weekly,
              onTap: () => _setMode(CalendarMode.month),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const Text(
              'Периодов назад',
              style: TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 44,
              child: TextField(
                controller: _backCtrl,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: thinFieldDecoration(),
                style: const TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: AppAppearance.textPrimary,
                ),
                onSubmitted: (_) => _applyPeriods(),
                onTapOutside: (_) => _applyPeriods(),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'вперёд',
              style: TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 44,
              child: TextField(
                controller: _forwardCtrl,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: thinFieldDecoration(),
                style: const TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: AppAppearance.textPrimary,
                ),
                onSubmitted: (_) => _applyPeriods(),
                onTapOutside: (_) => _applyPeriods(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          'Допустимо 0..$max ${weekly ? 'недель' : 'месяцев'}: '
          'значения вне диапазона обрезаются.',
          style: const TextStyle(
            fontSize: AppAppearance.previewFontSize,
            color: AppAppearance.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Порядок слоёв = приоритет, верхний важнее',
          style: TextStyle(
            fontSize: AppAppearance.titleFontSize,
            color: AppAppearance.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        if (selected.isEmpty && rest.isEmpty)
          const Text(
            'Слоёв пока нет — создайте их в настройках программы.',
            style: TextStyle(
              fontSize: AppAppearance.previewFontSize,
              color: AppAppearance.textSecondary,
            ),
          ),
        ..._buildLayerRows(selected, rest),
        const SizedBox(height: 2),
        const Text(
          'Атрибуты разных слоёв накапливаются, при конфликте одного '
          'атрибута побеждает слой выше',
          style: TextStyle(
            fontSize: AppAppearance.previewFontSize,
            color: AppAppearance.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        CalendarGrid(
          mode: settings.mode,
          periodsBack: settings.periodsBack,
          periodsForward: settings.periodsForward,
          layers: applied,
          // Высота по контенту: в настройках задачи место есть.
        ),
      ],
    );
  }

  /// Строки слоёв: выбранные — в порядке задачи (с↑/↓), остальные — ниже.
  /// Обычный цикл, а не collection-for: замыкания кнопок должны помнить
  /// СВОЙ индекс, а переменная for-цикла в Dart одна на все итерации.
  List<Widget> _buildLayerRows(
    List<CalendarLayerView> selected,
    List<CalendarLayerView> rest,
  ) {
    final rows = <Widget>[];
    for (var i = 0; i < selected.length; i++) {
      final layer = selected[i];
      final index = i;
      rows.add(
        _layerRow(
          layer: layer,
          checked: true,
          onToggle: (on) => _toggleLayer(layer.uuid, on),
          onUp: index > 0 ? () => _moveLayer(index, -1) : null,
          onDown: index < selected.length - 1
              ? () => _moveLayer(index, 1)
              : null,
        ),
      );
    }
    for (final layer in rest) {
      rows.add(
        _layerRow(
          layer: layer,
          checked: false,
          onToggle: (on) => _toggleLayer(layer.uuid, on),
        ),
      );
    }
    return rows;
  }

  Widget _layerRow({
    required CalendarLayerView layer,
    required bool checked,
    required ValueChanged<bool> onToggle,
    VoidCallback? onUp,
    VoidCallback? onDown,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: Checkbox(
              value: checked,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              onChanged: (v) => onToggle(v ?? false),
            ),
          ),
          Expanded(
            child: Text(
              layer.layer.name.isEmpty ? 'без названия' : layer.layer.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: AppAppearance.titleFontSize,
                color: AppAppearance.textPrimary,
              ),
            ),
          ),
          if (checked) ...[
            SmallIconButton(
              tooltip: 'Выше',
              icon: Icons.keyboard_arrow_up,
              onPressed: onUp,
            ),
            SmallIconButton(
              tooltip: 'Ниже',
              icon: Icons.keyboard_arrow_down,
              onPressed: onDown,
            ),
          ],
        ],
      ),
    );
  }
}
