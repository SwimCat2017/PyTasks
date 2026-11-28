// ─────────────────────────────────────────────────────────────────────────
// review_filter_dialog.dart — диалог фильтра списка обзоров
//
// Пользователь отмечает типы обзоров, периоды-кратности («Неделя»,
// «Месяц», «Год»), галочку «По сроку «Прогноз»» (срок выделенного блока —
// дополнительная дата обзора), задаёт «дней до» и «дней после» и включает
// фильтр. Диалог только собирает настройки и возвращает их нажатием
// «Сохранить»; хранение и отбор обзоров — у ReviewRepository (см.
// review_filter.dart).
//
// Диалог не знает про базу: типы (uuid + имя) и текущие настройки
// передаёт экран списка обзоров.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, LengthLimitingTextInputFormatter;

import '../core/review/review_filter.dart' show ReviewFilter, reviewFilterMaxDays;
import 'appearance.dart';
import 'common_controls.dart';

/// Строка списка типов в диалоге: uuid (для фильтра) и имя.
class ReviewFilterTypeOption {
  const ReviewFilterTypeOption({required this.uuid, required this.name});

  final String uuid;
  final String name;
}

/// Открыть диалог фильтра. null — отмена (настройки не менялись).
Future<ReviewFilter?> showReviewFilterDialog({
  required BuildContext context,
  required ReviewFilter filter,
  required List<ReviewFilterTypeOption> types,
}) {
  return showDialog<ReviewFilter>(
    context: context,
    builder: (_) => _ReviewFilterDialog(filter: filter, types: types),
  );
}

class _ReviewFilterDialog extends StatefulWidget {
  const _ReviewFilterDialog({required this.filter, required this.types});

  final ReviewFilter filter;
  final List<ReviewFilterTypeOption> types;

  @override
  State<_ReviewFilterDialog> createState() => _ReviewFilterDialogState();
}

class _ReviewFilterDialogState extends State<_ReviewFilterDialog> {
  late final Set<String> _types = {...widget.filter.typeUuids};
  late bool _week = widget.filter.week;
  late bool _month = widget.filter.month;
  late bool _year = widget.filter.year;
  late bool _forecast = widget.filter.forecast;
  late bool _enabled = widget.filter.enabled;

  late final TextEditingController _before = TextEditingController(
    text: '${widget.filter.daysBefore}',
  );
  late final TextEditingController _after = TextEditingController(
    text: '${widget.filter.daysAfter}',
  );

  @override
  void dispose() {
    _before.dispose();
    _after.dispose();
    super.dispose();
  }

  void _toggleType(String uuid) {
    setState(() {
      if (!_types.remove(uuid)) _types.add(uuid);
    });
  }

  /// Целое из поля: пусто или мусор — 0, больше предела — предел.
  int _daysOf(TextEditingController controller) {
    final value = int.tryParse(controller.text.trim()) ?? 0;
    if (value <= 0) return 0;
    return value > reviewFilterMaxDays ? reviewFilterMaxDays : value;
  }

  void _save() {
    Navigator.of(context).pop(
      ReviewFilter(
        enabled: _enabled,
        typeUuids: {..._types},
        week: _week,
        month: _month,
        year: _year,
        daysBefore: _daysOf(_before),
        daysAfter: _daysOf(_after),
        forecast: _forecast,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('Фильтр обзоров'),
              const Text('Типы обзоров', style: _labelStyle),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.types.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 4),
                          child: Text('Типов нет', style: _labelStyle),
                        ),
                      for (final type in widget.types) _buildTypeRow(type),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text('Периоды', style: _labelStyle),
              _buildCheckRow(
                'Неделя',
                _week,
                (v) => setState(() => _week = v),
              ),
              _buildCheckRow(
                'Месяц',
                _month,
                (v) => setState(() => _month = v),
              ),
              _buildCheckRow('Год', _year, (v) => setState(() => _year = v)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _buildDaysField('дней до', _before)),
                  const SizedBox(width: 8),
                  Expanded(child: _buildDaysField('дней после', _after)),
                ],
              ),
              const SizedBox(height: 8),
              // Срок выделенного блока «Прогноз» — дополнительная дата
              // обзора для тех же правил (ТЗ, по умолчанию включено).
              _buildCheckRow(
                'По сроку «Прогноз»',
                _forecast,
                (v) => setState(() => _forecast = v),
              ),
              const SizedBox(height: 8),
              _buildCheckRow(
                'Фильтр включен',
                _enabled,
                (v) => setState(() => _enabled = v),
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
                    label: 'Сохранить',
                    emphasized: true,
                    onTap: _save,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const TextStyle _labelStyle = TextStyle(
    fontSize: AppAppearance.previewFontSize,
    color: AppAppearance.textSecondary,
  );

  Widget _buildTypeRow(ReviewFilterTypeOption type) {
    final selected = _types.contains(type.uuid);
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

  Widget _buildCheckRow(String label, bool value, ValueChanged<bool> onChanged) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Row(
        children: [
          SizedBox(
            width: 26,
            height: 26,
            child: Checkbox(
              value: value,
              onChanged: (v) => onChanged(v ?? false),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
          ),
          Expanded(
            child: Text(
              label,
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

  Widget _buildDaysField(String label, TextEditingController controller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _labelStyle),
        const SizedBox(height: 2),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(4),
          ],
          style: const TextStyle(fontSize: AppAppearance.titleFontSize),
          decoration: thinFieldDecoration().copyWith(hintText: '0'),
        ),
      ],
    );
  }
}
