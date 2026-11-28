// ─────────────────────────────────────────────────────────────────────────
// calendar_settings_section.dart — секция «Календари» в настройках
// программы
//
// Здесь живут СЛОИ календаря (их стиль, импорт, быстрые действия — на
// экране слоя) и высота календаря в строке списка задач.
//
// Порядок слоёв здесь = порядок списка в программе; в задачах у слоёв
// СВОЙ порядок (настройка задачи), поэтому здешние ↑/↓ на приоритет в
// задачах не влияют (согласовано).
//
// Правки слоёв — настройка программы: в журнал отмены не пишутся,
// Ctrl+Z в задаче их не откатывает.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calendar/calendar_layer.dart';
import '../../core/calendar/row_heights.dart';
import '../../state/calendar_providers.dart';
import '../appearance.dart';
import '../common_controls.dart';
import 'calendar_layer_screen.dart';

class CalendarSettingsSection extends ConsumerStatefulWidget {
  const CalendarSettingsSection({super.key});

  @override
  ConsumerState<CalendarSettingsSection> createState() =>
      _CalendarSettingsSectionState();
}

class _CalendarSettingsSectionState
    extends ConsumerState<CalendarSettingsSection> {
  late final TextEditingController _weeklyCtrl;
  late final TextEditingController _monthlyCtrl;

  /// Поля высот заполняем один раз, когда снимок действительно приехал:
  /// до этого показываем дефолт из кода.
  bool _heightsSynced = false;

  @override
  void initState() {
    super.initState();
    final heights =
        ref.read(calendarDataProvider).value?.heights ??
        CalendarRowHeights.defaults;
    _weeklyCtrl = TextEditingController(text: heights.weekly.toString());
    _monthlyCtrl = TextEditingController(text: heights.monthly.toString());
  }

  @override
  void dispose() {
    _weeklyCtrl.dispose();
    _monthlyCtrl.dispose();
    super.dispose();
  }

  CalendarDataNotifier get _notifier =>
      ref.read(calendarDataProvider.notifier);

  void _syncHeightFields(CalendarRowHeights heights) {
    _heightsSynced = true;
    _weeklyCtrl.text = heights.weekly.toString();
    _monthlyCtrl.text = heights.monthly.toString();
  }

  Future<void> _applyWeekly() async {
    final v = int.tryParse(_weeklyCtrl.text);
    if (v == null) return;
    await _notifier.setWeeklyHeight(v);
    final heights = ref.read(calendarDataProvider).value?.heights;
    if (heights != null) _syncHeightFields(heights);
  }

  Future<void> _applyMonthly() async {
    final v = int.tryParse(_monthlyCtrl.text);
    if (v == null) return;
    await _notifier.setMonthlyHeight(v);
    final heights = ref.read(calendarDataProvider).value?.heights;
    if (heights != null) _syncHeightFields(heights);
  }

  Future<void> _createLayer() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Новый слой'),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(fontSize: AppAppearance.titleFontSize),
          decoration: thinFieldDecoration().copyWith(
            hintText: 'например, Производственный календарь',
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          DialogButton(label: 'Отмена', onTap: () => Navigator.pop(ctx)),
          DialogButton(
            label: 'Создать',
            emphasized: true,
            onTap: () => Navigator.pop(ctx, controller.text),
          ),
        ],
      ),
    );
    controller.dispose();
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return;
    final uuid = await _notifier.createLayer(trimmed);
    if (!mounted) return;
    await _openLayer(uuid);
  }

  Future<void> _openLayer(String uuid) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CalendarLayerScreen(layerUuid: uuid),
      ),
    );
  }

  Future<void> _deleteLayer(CalendarLayerView view) async {
    final name = view.layer.name.isEmpty ? 'без названия' : view.layer.name;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Удалить слой'),
        content: Text(
          'Удалить слой «$name» и все его записи (${view.entryCount})? '
          'Задачи, где он выбран, просто перестанут его показывать.',
        ),
        actions: [
          DialogButton(label: 'Отмена', onTap: () => Navigator.pop(ctx, false)),
          DialogButton(
            label: 'Удалить',
            emphasized: true,
            onTap: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _notifier.deleteLayer(view.uuid);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(calendarDataProvider).value;
    // Поля высот заполняем ПОСЛЕ кадра: запись в TextEditingController
    // во время сборки дёргает слушателей поля (setState посреди build).
    if (data != null && !_heightsSynced) {
      _heightsSynced = true;
      final heights = data.heights;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _syncHeightFields(heights);
      });
    }
    final layers = data?.layers ?? const <CalendarLayerView>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heightRow(
          label: 'Высота календаря в списке задач — еженедельный',
          controller: _weeklyCtrl,
          onApply: _applyWeekly,
        ),
        _heightRow(
          label: 'Высота календаря в списке задач — ежемесячный',
          controller: _monthlyCtrl,
          onApply: _applyMonthly,
        ),
        const SizedBox(height: 4),
        _hint('Высота — в пикселях, на ОДНУ неделю / ОДИН месяц.'),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 1, 12, 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Слои календаря',
                  style: const TextStyle(
                    fontSize: AppAppearance.titleFontSize,
                    color: AppAppearance.textPrimary,
                  ),
                ),
              ),
              DialogButton(label: 'Создать слой', onTap: _createLayer),
            ],
          ),
        ),
        _hint('Порядок слоёв = приоритет, верхний важнее'),
        if (layers.isEmpty)
          _hint('Слоёв пока нет: создайте первый — например, «Праздники».'),
        ..._buildLayerRows(layers),
        const SizedBox(height: 4),
        _hint(
          'Порядок в задачах свой: там слои можно поднимать и опускать, '
          'и он не зависит от этого списка.',
        ),
      ],
    );
  }

  /// Строки слоёв. Обычный цикл, а не collection-for: замыкания кнопок
  /// должны помнить СВОЙ индекс (переменная for-цикла одна на итерации).
  List<Widget> _buildLayerRows(List<CalendarLayerView> layers) {
    final rows = <Widget>[];
    for (var i = 0; i < layers.length; i++) {
      final layer = layers[i];
      final index = i;
      rows.add(
        _layerRow(
          view: layer,
          onUp: index > 0
              ? () => _notifier.moveLayer(layer.uuid, -1)
              : null,
          onDown: index < layers.length - 1
              ? () => _notifier.moveLayer(layer.uuid, 1)
              : null,
        ),
      );
    }
    return rows;
  }

  Widget _heightRow({
    required String label,
    required TextEditingController controller,
    required Future<void> Function() onApply,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 1, 12, 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
          ),
          SizedBox(
            width: 52,
            child: TextField(
              controller: controller,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(
                fontSize: AppAppearance.titleFontSize,
                color: AppAppearance.textPrimary,
              ),
              decoration: thinFieldDecoration(),
              onSubmitted: (_) => onApply(),
              onTapOutside: (_) => onApply(),
            ),
          ),
          const SizedBox(width: 4),
          const Text(
            'px',
            style: TextStyle(
              fontSize: AppAppearance.previewFontSize,
              color: AppAppearance.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _layerRow({
    required CalendarLayerView view,
    VoidCallback? onUp,
    VoidCallback? onDown,
  }) {
    final name = view.layer.name.isEmpty ? 'без названия' : view.layer.name;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 1, 8, 1),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => _openLayer(view.uuid),
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: AppAppearance.textPrimary,
                ),
              ),
            ),
          ),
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
          DialogButton(label: 'Открыть', onTap: () => _openLayer(view.uuid)),
          const SizedBox(width: 4),
          DialogButton(label: 'Удалить', onTap: () => _deleteLayer(view)),
        ],
      ),
    );
  }

  Widget _hint(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 1, 12, 1),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: AppAppearance.previewFontSize,
          color: AppAppearance.textSecondary,
        ),
      ),
    );
  }
}
