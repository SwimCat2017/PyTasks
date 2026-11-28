// ─────────────────────────────────────────────────────────────────────────
// calendar_layer_screen.dart — экран одного слоя календаря
//
// Настройки ПРОГРАММЫ: слой правят здесь, задача лишь выбирает слои.
// Поэтому все правки пишутся сразу в базу, БЕЗ журнала отмены — Ctrl+Z
// задачи их не откатывает (согласовано).
//
// Экран: имя, блок стиля (жирность, цвет текста, цвет фона, «значком»,
// иконка значка), блок загрузки дат (диапазон, вставка из буфера с
// проверкой и диалогом ошибок, копирование в буфер, быстрые действия) и
// превью слоя — та же сетка календаря, что и в задаче, но с включённым
// редактированием: двойной тап по дню переключает отметку, дни другого
// месяца в monthly тоже кликабельны. Превью заполняет один ряд месяцами
// по ширине экрана (но не меньше одного).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calendar/calendar_layer.dart';
import '../../core/calendar/date_key.dart';
import '../../core/calendar/import_parser.dart';
import '../../core/calendar/task_calendar.dart';
import '../../state/calendar_providers.dart';
import '../appearance.dart';
import '../common_controls.dart';
import 'calendar_color_picker.dart';
import 'calendar_grid.dart';
import 'calendar_icons.dart';

class CalendarLayerScreen extends ConsumerStatefulWidget {
  const CalendarLayerScreen({super.key, required this.layerUuid});

  final String layerUuid;

  @override
  ConsumerState<CalendarLayerScreen> createState() =>
      _CalendarLayerScreenState();
}

class _CalendarLayerScreenState extends ConsumerState<CalendarLayerScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _fromCtrl;
  late final TextEditingController _toCtrl;

  /// Имя слоя пишем с задержкой: буква — не повод перечитывать весь слой.
  Timer? _nameDebounce;

  @override
  void initState() {
    super.initState();
    final data = ref.read(calendarDataProvider).value;
    final view = data?.layerByUuid(widget.layerUuid);
    _nameCtrl = TextEditingController(text: view?.layer.name ?? '');
    final year = DateTime.now().year;
    _fromCtrl = TextEditingController(text: '01.01.$year');
    _toCtrl = TextEditingController(text: '31.12.$year');
  }

  @override
  void dispose() {
    _nameDebounce?.cancel();
    _nameCtrl.dispose();
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  CalendarDataNotifier get _notifier =>
      ref.read(calendarDataProvider.notifier);

  // ── Имя и стиль ─────────────────────────────────────────────────────────

  void _scheduleRename(String value) {
    _nameDebounce?.cancel();
    _nameDebounce = Timer(const Duration(milliseconds: 400), () {
      final name = value.trim();
      if (name.isEmpty) return; // пустое имя не сохраняем — остаётся прежнее
      // ignore: discarded_futures
      _notifier.renameLayer(widget.layerUuid, name);
    });
  }

  // ── Диапазон и импорт ───────────────────────────────────────────────────

  String? get _fromKey => keyFromDateText(_fromCtrl.text.trim());
  String? get _toKey => keyFromDateText(_toCtrl.text.trim());

  bool get _rangeValid {
    final from = _fromKey;
    final to = _toKey;
    if (from == null || to == null) return false;
    return from.compareTo(to) <= 0;
  }

  /// Временный хинт внизу экрана (успех / пустой буфер / неверный диапазон).
  void _showHint(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// «Вставить из буфера»: проверить текст и, если ошибок нет, заменить
  /// записи слоя в диапазоне. Есть ошибки — диалог, данные не меняются.
  Future<void> _pasteFromClipboard() async {
    if (!_rangeValid) {
      _showHint('Диапазон неверен: даты — в формате ДД.ММ.ГГГГ, с <= до');
      return;
    }

    final data = await Clipboard.getData('text/plain');
    if (!mounted) return;
    final text = data?.text ?? '';
    if (text.trim().isEmpty) {
      _showHint('Буфер обмена пуст');
      return;
    }

    // Разбор с проверкой диапазона: строки с датами вне [from; to] —
    // ошибки (диапазон проверяется, а не «сохраняется как есть»).
    final result = parseCalendarImport(text, from: _fromKey, to: _toKey);
    if (result.hasErrors) {
      await _showImportErrors(result);
      return;
    }
    if (result.entries.isEmpty) {
      _showHint('В буфере нет дат');
      return;
    }

    await _notifier.replaceRange(
      layerUuid: widget.layerUuid,
      from: _fromKey!,
      to: _toKey!,
      entries: result.entries,
    );
    if (!mounted) return;
    _showHint('Импорт прошёл успешно: записей — ${result.entries.length}');
  }

  /// Диалог ошибок импорта: номера строк и причины. Записи не меняются.
  Future<void> _showImportErrors(CalendarImportResult result) async {
    const int limit = 20;
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Ошибки импорта'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Найдено ошибок: ${result.errorCount}. '
                'Записи слоя не изменены.',
              ),
              const SizedBox(height: 6),
              for (final error in result.errors.take(limit))
                Text('строка ${error.line}: ${error.reason}'),
              if (result.errorCount > limit)
                Text('… и ещё ${result.errorCount - limit}'),
            ],
          ),
        ),
        actions: [
          DialogButton(
            label: 'Закрыть',
            emphasized: true,
            onTap: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Future<void> _copyToClipboard() async {
    final entries = await _notifier.entriesOf(widget.layerUuid);
    if (!mounted) return;
    final text = exportCalendarText(entries);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _showHint('Скопировано записей: ${entries.length}');
  }

  Future<void> _addWeekends() async {
    if (!_rangeValid) return;
    final entries = weekendEntries(from: _fromKey!, to: _toKey!);
    await _notifier.replaceRange(
      layerUuid: widget.layerUuid,
      from: _fromKey!,
      to: _toKey!,
      entries: entries,
    );
    if (!mounted) return;
    _showHint('Отмечено записей: ${entries.length}');
  }

  /// «Очистить диапазон»: удаляются записи слоя ТОЛЬКО с «С даты» по
  /// «До даты» (включительно). Записи вне диапазона не трогаются.
  Future<void> _clearRange() async {
    if (!_rangeValid) return;
    final fromText = _fromCtrl.text.trim();
    final toText = _toCtrl.text.trim();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Очистить диапазон'),
        content: Text(
          'Удалить записи слоя только с $fromText по $toText? '
          'Записи вне диапазона останутся.',
        ),
        actions: [
          DialogButton(
            label: 'Отмена',
            onTap: () => Navigator.pop(context, false),
          ),
          DialogButton(
            label: 'Очистить',
            emphasized: true,
            onTap: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final removed = await _notifier.clearRange(
      layerUuid: widget.layerUuid,
      from: _fromKey!,
      to: _toKey!,
    );
    if (!mounted) return;
    _showHint('Удалено записей: $removed');
  }

  // ── Экран ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(calendarDataProvider).value;
    final view = data?.layerByUuid(widget.layerUuid);

    return Scaffold(
      backgroundColor: AppAppearance.background,
      appBar: AppBar(
        title: const Text(
          'Слой календаря',
          style: TextStyle(fontSize: AppAppearance.appBarFontSize),
        ),
      ),
      body: view == null
          ? const Center(
              child: Text(
                'Слой не найден',
                style: TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: AppAppearance.textSecondary,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
              children: [
                _buildName(view.layer),
                const SizedBox(height: 8),
                _buildStyle(view.layer),
                const SizedBox(height: 10),
                _buildImport(),
                const SizedBox(height: 10),
                _buildPreview(view),
              ],
            ),
    );
  }

  Widget _buildName(CalendarLayer layer) {
    return TextField(
      controller: _nameCtrl,
      style: const TextStyle(
        fontSize: AppAppearance.titleFontSize,
        color: AppAppearance.textPrimary,
      ),
      decoration: thinFieldDecoration().copyWith(hintText: 'Название слоя'),
      onChanged: _scheduleRename,
      onSubmitted: (v) => _scheduleRename(v),
    );
  }

  Widget _buildStyle(CalendarLayer layer) {
    final bool badge = layer.showAsBadge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('Стиль'),
        _checkRow(
          title: 'Жирный',
          value: layer.bold,
          onChanged: (v) => _notifier.setBold(widget.layerUuid, v),
        ),
        _checkRow(
          title: 'Показывать значком',
          value: badge,
          onChanged: (v) => _notifier.setShowAsBadge(widget.layerUuid, v),
        ),
        _hint(
          badge
              ? 'рисуется значок в ячейке; значки разных слоёв '
                    'накапливаются, рисуются слева-направо по приоритету слоёв'
              : 'задаёт атрибуты оформления ячейки; атрибуты разных слоёв '
                    'накапливаются, при конфликте одного атрибута побеждает '
                    'верхний слой',
        ),
        const SizedBox(height: 6),
        const Text(
          'Цвет текста',
          style: TextStyle(fontSize: AppAppearance.titleFontSize),
        ),
        const SizedBox(height: 2),
        CalendarColorPicker(
          selected: layer.textColor,
          role: CalendarColorRole.text,
          onChanged: (hex) => _notifier.setTextColor(widget.layerUuid, hex),
        ),
        const SizedBox(height: 6),
        const Text(
          'Цвет фона',
          style: TextStyle(fontSize: AppAppearance.titleFontSize),
        ),
        const SizedBox(height: 2),
        CalendarColorPicker(
          selected: layer.backgroundColor,
          role: CalendarColorRole.background,
          allowClear: true,
          onChanged: (hex) =>
              _notifier.setBackgroundColor(widget.layerUuid, hex),
        ),
        const SizedBox(height: 6),
        const Text(
          'Иконка значка',
          style: TextStyle(fontSize: AppAppearance.titleFontSize),
        ),
        const SizedBox(height: 2),
        Wrap(
          children: [
            for (final choice in calendarIconChoices)
              _iconChoice(
                choice: choice,
                selected: layer.icon == choice.code,
              ),
          ],
        ),
      ],
    );
  }

  Widget _checkRow({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    // Тап по всей строке; галочка — только картинка (IgnorePointer),
    // иначе один тап сработал бы дважды (как у _MiniSwitch в настройках).
    return InkWell(
      onTap: () => onChanged(!value),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: IgnorePointer(
              child: Checkbox(
                value: value,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                onChanged: (v) => onChanged(v ?? false),
              ),
            ),
          ),
          Text(
            title,
            style: const TextStyle(fontSize: AppAppearance.titleFontSize),
          ),
        ],
      ),
    );
  }

  Widget _hint(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: AppAppearance.previewFontSize,
        color: AppAppearance.textSecondary,
      ),
    );
  }

  Widget _iconChoice({
    required CalendarIconChoice choice,
    required bool selected,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Tooltip(
        message: choice.label,
        child: InkWell(
          onTap: () => _notifier.setIcon(widget.layerUuid, choice.code),
          child: Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color:
                  selected ? AppAppearance.accent : AppAppearance.background,
              border: Border.all(
                color: selected
                    ? AppAppearance.accent
                    : AppAppearance.textSecondary,
                width: 0.5,
              ),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Icon(
              choice.icon,
              size: 14,
              color: selected
                  ? AppAppearance.background
                  : AppAppearance.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  // ── Загрузка дат ────────────────────────────────────────────────────────

  Widget _buildImport() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('Загрузка дат'),
        _hint(
          'Формат: ДД.ММ.ГГГГ [название] — название опционально, '
          'отделяется пробелом',
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const Text(
              'С даты',
              style: TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
            const SizedBox(width: 4),
            SizedBox(
              width: 88,
              child: TextField(
                controller: _fromCtrl,
                style: const TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: AppAppearance.textPrimary,
                ),
                decoration: thinFieldDecoration(),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'До даты',
              style: TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
            const SizedBox(width: 4),
            SizedBox(
              width: 88,
              child: TextField(
                controller: _toCtrl,
                style: const TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: AppAppearance.textPrimary,
                ),
                decoration: thinFieldDecoration(),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        _hint(
          'Строки вне диапазона — ошибка: при ошибках вставка '
          'ничего не меняет',
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DialogButton(
              label: 'Вставить из буфера',
              emphasized: true,
              onTap: _pasteFromClipboard,
            ),
            DialogButton(
              label: 'Скопировать в буфер обмена',
              onTap: _copyToClipboard,
            ),
          ],
        ),
        const SizedBox(height: 2),
        _hint('Вставка заменяет записи слоя только внутри диапазона'),
        if (!_rangeValid)
          _hint('Диапазон неверен: даты — в формате ДД.ММ.ГГГГ, с <= до'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            DialogButton(
              label: 'Все субботы+воскресенья за диапазон',
              onTap: _rangeValid ? _addWeekends : () {},
            ),
            DialogButton(
              label: 'Очистить диапазон',
              onTap: _rangeValid ? _clearRange : () {},
            ),
          ],
        ),
      ],
    );
  }

  // ── Превью слоя ─────────────────────────────────────────────────────────

  Widget _buildPreview(CalendarLayerView view) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('Превью'),
        _hint('Двойной тап по дню — поставить или снять отметку слоя'),
        const SizedBox(height: 4),
        CalendarGrid(
          mode: CalendarMode.month,
          periodsBack: 0,
          periodsForward: 0,
          // Столько месяцев, сколько влезает в один ряд по ширине
          // (но не меньше одного).
          fillRow: true,
          layers: <CalendarLayerView>[view],
          editingLayerId: widget.layerUuid,
          onCellDoubleTap: (String dateKey) {
            // ignore: discarded_futures
            _notifier.toggleDate(widget.layerUuid, dateKey);
          },
          // Значок пока — заглушка (API под будущие динамические слои).
          onBadgeTap: (_) {},
        ),
      ],
    );
  }
}
