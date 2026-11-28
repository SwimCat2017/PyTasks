// ─────────────────────────────────────────────────────────────────────────
// node_picker_dialog.dart — «куда добавить»: выбор узла и режима
//
// Возвращает CreateLocation? (null — отмена). Используется в:
//   • диалоге «Добавить список» (batch_create_dialog) — куда складывать
//     новые задачи;
//   • будущем перемещении задач через меню — куда переносить.
//
// Дерево — плоский список с отступами (глубинами), как в главном списке:
// узлы — только задачи; «корень» — отдельная строка сверху (radio
// «детей корня» = в конец корневых).
//
// Режимы:
//   • «Детьми» — работает для любой строки, включая корень;
//   • «Ниже» — только для конкретной задачи (у корня «ниже» нет);
//     если выбрана не задача — переключатель недоступен.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../state/app_state.dart' show UiTask;
import 'appearance.dart';
import 'common_controls.dart';
import 'create_location.dart';

/// Показать диалог выбора узла. Возвращает CreateLocation? (null — отмена).
Future<CreateLocation?> showNodePickerDialog(
  BuildContext context, {
  required List<UiTask> rows,
  int? initialTaskId,
}) {
  return showDialog<CreateLocation>(
    context: context,
    builder: (ctx) => _NodePickerDialog(
      rows: rows,
      initialTaskId: initialTaskId,
    ),
  );
}

class _NodePickerDialog extends StatefulWidget {
  const _NodePickerDialog({required this.rows, this.initialTaskId});

  final List<UiTask> rows;
  final int? initialTaskId;

  @override
  State<_NodePickerDialog> createState() => _NodePickerDialogState();
}

class _NodePickerDialogState extends State<_NodePickerDialog> {
  // Выбранная задача; null = корень.
  int? _selectedTaskId;

  // Режим: детьми или ниже.
  CreateMode _mode = CreateMode.asChild;

  @override
  void initState() {
    super.initState();
    _selectedTaskId = widget.initialTaskId;
    // «Ниже» недоступно для корня — если корень выбран, режим «детей».
    if (_selectedTaskId == null) _mode = CreateMode.asChild;
  }

  // Задача по id (для подписи и валидации).
  UiTask? _taskById(int? id) {
    if (id == null) return null;
    for (final r in widget.rows) {
      if (r.note.id == id) return r;
    }
    return null;
  }

  // Валидность: «Ниже» требует задачу (у корня нет «ниже»).
  bool get _valid =>
      _selectedTaskId != null || _mode == CreateMode.asChild;

  void _ok() {
    final task = _taskById(_selectedTaskId);
    final location = switch (_mode) {
      CreateMode.asChild => CreateLocation(
          mode: CreateMode.asChild,
          anchorTaskId: _selectedTaskId,
          label: task == null
              ? 'В корень (в конец)'
              : 'Детьми «${_shortName(task)}»',
        ),
      CreateMode.below => CreateLocation(
          mode: CreateMode.below,
          anchorTaskId: _selectedTaskId!,
          label: 'Ниже «${_shortName(task!)}»',
        ),
      CreateMode.root => CreateLocation.root,
    };
    Navigator.of(context).pop(location);
  }

  static String _shortName(UiTask t) => shortTaskTitle(t.note.title);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionLabel('Куда добавить'),
            const SizedBox(height: 4),

            // ── Дерево задач + «Корень» сверху ─────────────────────────
            Flexible(
              child: Container(
                constraints: const BoxConstraints(maxHeight: 360),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: AppAppearance.textSecondary,
                    width: 0.5,
                  ),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _rootRow(),
                      for (final r in widget.rows) _taskRow(r),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 8),

            // ── Режим: детьми / ниже ──────────────────────────────────
            Row(
              children: [
                const Text(
                  'Куда:',
                  style: TextStyle(fontSize: AppAppearance.titleFontSize),
                ),
                const SizedBox(width: 6),
                _modeChip(
                  label: 'Детьми',
                  mode: CreateMode.asChild,
                  enabled: true,
                ),
                const SizedBox(width: 4),
                _modeChip(
                  label: 'Ниже',
                  mode: CreateMode.below,
                  enabled: _selectedTaskId != null, // корень — нет «ниже»
                ),
              ],
            ),

            const SizedBox(height: 10),

            // ── Кнопки ────────────────────────────────────────────────
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 6,
              runSpacing: 4,
              children: [
                DialogButton(
                  label: 'Отмена',
                  onTap: () => Navigator.of(context).pop(null),
                ),
                DialogButton(
                  label: 'ОК',
                  emphasized: true,
                  onTap: _valid ? _ok : () {}, // неактивная = no-op
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _rootRow() {
    final selected = _selectedTaskId == null;
    return InkWell(
      onTap: () => setState(() {
        _selectedTaskId = null;
        _mode = CreateMode.asChild; // корень + «ниже» невозможно
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        color: selected ? AppAppearance.selection : null,
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 16,
              color: AppAppearance.textPrimary,
            ),
            const SizedBox(width: 6),
            const Text(
              'Корень (в конец списка)',
              style: TextStyle(
                fontSize: AppAppearance.titleFontSize,
                color: AppAppearance.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _taskRow(UiTask task) {
    final selected = _selectedTaskId == task.note.id;
    return InkWell(
      onTap: () => setState(() {
        _selectedTaskId = task.note.id;
        // Если раньше был «Корень» и режим «Детьми» — оставляем «Детьми»
        // (умолчание). «Ниже» уже доступен для конкретной задачи.
      }),
      child: Container(
        padding: EdgeInsets.only(
          left: 8.0 + task.depth * AppAppearance.indentPerDepth,
          right: 8,
          top: 6,
          bottom: 6,
        ),
        color: selected ? AppAppearance.selection : null,
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 16,
              color: AppAppearance.textPrimary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                _shortName(task),
                style: TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: AppAppearance.textPrimary,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeChip({
    required String label,
    required CreateMode mode,
    required bool enabled,
  }) {
    final active = _mode == mode && enabled;
    return InkWell(
      onTap: enabled ? () => setState(() => _mode = mode) : null,
      child: Container(
        height: 22,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? AppAppearance.accent
              : AppAppearance.background,
          border: Border.all(
            color: enabled
                ? (active ? AppAppearance.accent : AppAppearance.textSecondary)
                : AppAppearance.textSecondary.withValues(alpha: 0.4),
            width: 0.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: active
                ? AppAppearance.background
                : (enabled
                    ? AppAppearance.textPrimary
                    : AppAppearance.textSecondary),
          ),
        ),
      ),
    );
  }
}