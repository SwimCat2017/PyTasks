// ─────────────────────────────────────────────────────────────────────────
// review_summary_dialog.dart — диалог «Саммари» редактора обзора
//
// Пользователь задаёт «дату с» и «дату по», галочками отмечает типы
// обзоров и жмёт «Собрать». По нажатию диалог сам запрашивает обзоры
// (загрузчик даёт редактор — диалог не знает про базу), чистой функцией
// applyReviewSummary собирает новые блоки и закрывается только при
// успехе.
//
// Пустые даты, перевёрнутый диапазон и отсутствие типов — подсказка снизу
// (SnackBar), диалог остаётся открытым. Ничего не нашлось (нет обзоров
// или ни одного подходящего выделенного блока) — та же подсказка, фильтр
// можно поправить сразу.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../core/calendar/date_key.dart' show dateTextRu;
import 'appearance.dart';
import 'common_controls.dart';
import 'review_summary.dart';

/// Загрузчик обзоров-источников: даты уже нормализованы до дня, типы —
/// uuid строкой. Редактор переводит результат в ReviewSummarySource.
typedef ReviewSummaryLoader =
    Future<List<ReviewSummarySource>> Function(
      DateTime from,
      DateTime to,
      Set<String> typeUuids,
    );

/// Строка списка типов в диалоге: uuid (для фильтра) и имя.
class ReviewSummaryTypeOption {
  const ReviewSummaryTypeOption({required this.uuid, required this.name});

  final String uuid;
  final String name;
}

/// Открыть диалог «Саммари». null — отмена (или собрать не удалось).
Future<ReviewSummaryResult?> showReviewSummaryDialog({
  required BuildContext context,
  required List<ReviewSummaryTypeOption> types,
  required List<ReviewSummaryBlock> currentBlocks,
  required List<String> typeOrder,
  required List<String> headingOrder,
  required ReviewSummaryLoader loadSources,
}) {
  return showDialog<ReviewSummaryResult>(
    context: context,
    builder: (_) => _ReviewSummaryDialog(
      types: types,
      currentBlocks: currentBlocks,
      typeOrder: typeOrder,
      headingOrder: headingOrder,
      loadSources: loadSources,
    ),
  );
}

class _ReviewSummaryDialog extends StatefulWidget {
  const _ReviewSummaryDialog({
    required this.types,
    required this.currentBlocks,
    required this.typeOrder,
    required this.headingOrder,
    required this.loadSources,
  });

  final List<ReviewSummaryTypeOption> types;
  final List<ReviewSummaryBlock> currentBlocks;
  final List<String> typeOrder;
  final List<String> headingOrder;
  final ReviewSummaryLoader loadSources;

  @override
  State<_ReviewSummaryDialog> createState() => _ReviewSummaryDialogState();
}

class _ReviewSummaryDialogState extends State<_ReviewSummaryDialog> {
  /// Пустые по умолчанию: диапазон и типы человек задаёт сам.
  DateTime? _from;
  DateTime? _to;
  final Set<String> _selectedTypes = <String>{};
  bool _loading = false;

  Future<void> _pickDate({required bool isFrom}) async {
    final initial =
        (isFrom ? _from : _to) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      final day = DateTime(picked.year, picked.month, picked.day);
      if (isFrom) {
        _from = day;
      } else {
        _to = day;
      }
    });
  }

  void _toggleType(String uuid) {
    setState(() {
      if (!_selectedTypes.remove(uuid)) _selectedTypes.add(uuid);
    });
  }

  void _showHint(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _collect() async {
    if (_loading) return;
    final from = _from;
    final to = _to;
    if (from == null) {
      _showHint('Укажите дату «с»');
      return;
    }
    if (to == null) {
      _showHint('Укажите дату «по»');
      return;
    }
    if (from.isAfter(to)) {
      _showHint('Дата «с» позже даты «по»');
      return;
    }
    if (_selectedTypes.isEmpty) {
      _showHint('Выберите хотя бы один тип обзора');
      return;
    }

    setState(() => _loading = true);
    List<ReviewSummarySource> sources;
    try {
      sources = await widget.loadSources(from, to, {..._selectedTypes});
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showHint('Не удалось собрать обзоры');
      return;
    }
    if (!mounted) return;

    final result = applyReviewSummary(
      current: widget.currentBlocks,
      sources: sources,
      typeOrder: widget.typeOrder,
      headingOrder: widget.headingOrder,
    );
    if (result.isEmpty) {
      setState(() => _loading = false);
      _showHint('Ничего не найдено');
      return;
    }
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('Саммари'),
              _buildDateRow(label: 'с', value: _from, isFrom: true),
              _buildDateRow(label: 'по', value: _to, isFrom: false),
              const SizedBox(height: 8),
              const Text(
                'Типы обзоров',
                style: TextStyle(
                  fontSize: AppAppearance.previewFontSize,
                  color: AppAppearance.textSecondary,
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final type in widget.types)
                        _buildTypeRow(type),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Spacer(),
                  DialogButton(
                    label: 'Отмена',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 6),
                  DialogButton(
                    label: 'Собрать',
                    emphasized: true,
                    onTap: _collect,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDateRow({
    required String label,
    required DateTime? value,
    required bool isFrom,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: AppAppearance.titleFontSize,
                color: AppAppearance.textPrimary,
              ),
            ),
          ),
          DialogButton(
            label: value == null ? '—' : dateTextRu(value),
            onTap: () => _pickDate(isFrom: isFrom),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeRow(ReviewSummaryTypeOption type) {
    final selected = _selectedTypes.contains(type.uuid);
    return InkWell(
      onTap: () => _toggleType(type.uuid),
      child: Row(
        children: [
          SizedBox(
            width: 26,
            height: 26,
            child: Checkbox(
              value: selected,
              onChanged: (_) => _toggleType(type.uuid),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
          ),
          Expanded(
            child: Text(
              type.name,
              style: const TextStyle(
                fontSize: AppAppearance.titleFontSize,
                color: AppAppearance.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
