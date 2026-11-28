// ─────────────────────────────────────────────────────────────────────────
// habit_block.dart — блок «Привычка» в редакторе задачи
//
// Свёрнутый блок (согласовано 2026-10-28): вместо панели параметров —
// строка с кратким описанием привычки (habitSummaryText,
// habit_text.dart) и шевроном «›». Тап по строке открывает диалог
// «Настройки привычки» со всеми прежними контролами: тип, цель,
// единица, частота. Правки до «Сохранить» живут в снимке настроек
// внутри состояния диалога; «Сохранить» возвращает снимок в блок и
// сообщает редактору через onChanged — лента «Календарь» и столбики
// «История» перестраиваются сразу, до сохранения задачи (живой буфер,
// как раньше). Отмена / Esc / тап мимо — без изменений. Запись в базу
// — по-прежнему при выходе из редактора одной операцией setHabit
// (один Ctrl+Z); конфиг наружу — currentConfig() по GlobalKey.
//
// Частоты (согласовано): каждый день; каждые N дней; N раз в неделю;
// N раз в месяц; N раз в M дней. Для измеримой: день/неделя/месяц
// (fn=1, fd=1/7/30). Числа пресета («N раз в выбранный период») и
// кастома («N раз в M дней») — НЕЗАВИСИМЫЕ состояния (согласовано
// 2026-10-25): диалог получает их раздельно и возвращает раздельно.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../core/habit/habit_config.dart';
import '../core/habit/habit_text.dart';
import 'appearance.dart';
import 'common_controls.dart';

class HabitBlock extends StatefulWidget {
  const HabitBlock({
    super.key,
    required this.initialConfig,
    this.onChanged,
  });

  final HabitConfig? initialConfig;

  /// Живой буфер: блок сообщает каждое ПРИМЕНЁННОЕ изменение конфига
  /// (после «Сохранить» в диалоге) — редактор передаёт его ленте
  /// «Календарь» и столбикам «История», заливка перестраивается до
  /// сохранения задачи.
  final void Function(HabitConfig)? onChanged;

  @override
  State<HabitBlock> createState() => HabitBlockState();
}

class HabitBlockState extends State<HabitBlock> {
  late HabitType _type;
  int _freqNum = 1;
  int _freqDen = 1;
  double _targetValue = 0;
  String _unit = '';

  int _mode = 0; // индекс в _modes диалога
  bool _perN = false; // «каждые N дней» / «N раз в M дней» (своя N, M)

  int _nDays = 2; // N в «каждые N дней» (измеримая)
  int _mDays = 5; // M в «N раз в M дней» (кастом)
  int _times = 1; // N в «N раз в выбранный период» (пресет)
  int _timesCustom = 3; // N в «N раз в M дней» — НЕЗАВИСИМО от пресета

  @override
  void initState() {
    super.initState();
    final c = widget.initialConfig;
    if (c == null) {
      _type = HabitType.boolean;
      return;
    }
    _type = c.type;
    _freqNum = c.freqNum;
    _freqDen = c.freqDen;
    _targetValue = c.targetValue;
    _unit = c.unit;
    _restoreMode();
  }

  /// Восстановить режим UI из (fn, fd). Числа пресета («N раз в
  /// выбранный период») и кастома («N раз в M дней») — независимые
  /// состояния: переключение режима ничего не перетекает (согласовано
  /// 2026-10-25; раньше «3 раза в 5 дней» + пресет «неделю» давали
  /// «3 раза в неделю», а «1 раз в 5 дней» распадался в «3 раз в
  /// 5 дней»).
  void _restoreMode() {
    _perN = false;
    _mode = 0;
    switch ((_freqNum, _freqDen)) {
      case (1, 1):
        _mode = 0; // каждый день
      case (1, 7):
        _mode = 1; // раз в неделю
      case (1, 30):
        _mode = 2; // раз в месяц
      case (int fn, 7):
        _mode = 1; // N раз в неделю
        _times = fn;
      case (int fn, 30):
        _mode = 2; // N раз в месяц
        _times = fn;
      default:
        // «N раз в M дней» (в т.ч. 1 раз в 5 дней); у измеримой то же
        // M показывает «каждые N дней». Числа кастома, не пресета.
        _perN = true;
        _timesCustom = _freqNum;
        _mDays = _freqDen;
        _nDays = _freqDen;
    }
  }

  /// Собрать конфиг из текущих полей.
  HabitConfig currentConfig() {
    if (!_perN) {
      // День/неделю/месяц: boolean «N раз» или numeric «цель за период».
      final fd = switch (_mode) { 1 => 7, 2 => 30, _ => 1 };
      final fn = _type == HabitType.boolean ? (_mode == 0 ? 1 : _times) : 1;
      return HabitConfig(
        type: _type,
        freqNum: fn,
        freqDen: fd,
        targetValue: _type == HabitType.numeric ? _targetValue : 0,
        unit: _unit,
      );
    }
    if (_type == HabitType.boolean) {
      // N раз в M дней — числа кастома (независимы от пресета).
      return HabitConfig(
        type: _type,
        freqNum: _timesCustom,
        freqDen: _mDays,
      );
    }
    // Измеримая «каждые N дней» (fd=2 — «через день» и т.п.).
    return HabitConfig(
      type: _type,
      freqNum: 1,
      freqDen: _nDays,
      targetValue: _targetValue,
      unit: _unit,
    );
  }

  /// Снимок настроек для диалога: значения полей блока.
  _HabitDraft _draftOf() => _HabitDraft(
        type: _type,
        mode: _mode,
        perN: _perN,
        times: _times,
        timesCustom: _timesCustom,
        mDays: _mDays,
        nDays: _nDays,
        targetValue: _targetValue,
        unit: _unit,
      );

  /// Тап по строке-описанию: открыть диалог, применить «Сохранить».
  Future<void> _editSettings() async {
    final _HabitDraft? d = await showDialog<_HabitDraft>(
      context: context,
      builder: (_) => _HabitSettingsDialog(initial: _draftOf()),
    );
    // null — отмена / Esc / тап мимо: блок не трогаем.
    if (d == null || !mounted) return;
    setState(() {
      _type = d.type;
      _mode = d.mode;
      _perN = d.perN;
      _times = d.times;
      _timesCustom = d.timesCustom;
      _mDays = d.mDays;
      _nDays = d.nDays;
      _targetValue = d.targetValue;
      _unit = d.unit;
    });
    widget.onChanged?.call(currentConfig());
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Привычка'),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 2),
            child: InkWell(
              key: const ValueKey('habit_summary_row'),
              onTap: _editSettings,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      habitSummaryText(currentConfig()),
                      style: const TextStyle(
                        fontSize: AppAppearance.titleFontSize,
                        color: AppAppearance.textPrimary,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    size: AppAppearance.iconSize,
                    color: AppAppearance.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Снимок настроек и диалог ─────────────────────────────────────────────

/// Редактируемые настройки в терминах UI (режимы частоты и
/// НЕЗАВИСИМЫЕ числа пресета/кастома). Блок создаёт экземпляр для
/// диалога, диалог правит его как свой; «Сохранить» возвращает снимок
/// блоку одним махом. Класс приватный: наружу блок отдаёт только
/// HabitConfig (currentConfig) — round-trip через (fn, fd) потерял бы
/// независимость чисел пресета и кастома.
class _HabitDraft {
  _HabitDraft({
    required this.type,
    required this.mode,
    required this.perN,
    required this.times,
    required this.timesCustom,
    required this.mDays,
    required this.nDays,
    required this.targetValue,
    required this.unit,
  });

  HabitType type;

  /// Индекс в _modes диалога (день/неделю/месяц).
  int mode;

  /// Свой вариант частоты («N раз в M дней» / «каждые N дней»).
  bool perN;

  /// N пресета «N раз в выбранный период».
  int times;

  /// N кастома «N раз в M дней» — НЕЗАВИСИМО от пресета.
  int timesCustom;

  /// M кастома.
  int mDays;

  /// N измеримой «каждые N дней».
  int nDays;

  double targetValue;
  String unit;
}

/// Диалог «Настройки привычки»: контролы прежней панели блока.
/// «Сохранить» возвращает правленый снимок (Navigator.pop(context,
/// _d)); «Отмена» / Esc / тап мимо — null. Текстовые контроллеры —
/// поля состояния диалога: рождаются и умирают вместе с ним (паттерн
/// _NumericMarkDialog из habit_history.dart — красного экрана при
/// закрытии не будет). Числа полей меняются только набором текста,
/// поэтому синхронизировать контроллеры с чем-то ещё не нужно.
class _HabitSettingsDialog extends StatefulWidget {
  const _HabitSettingsDialog({required this.initial});

  final _HabitDraft initial;

  @override
  State<_HabitSettingsDialog> createState() => _HabitSettingsDialogState();
}

class _HabitSettingsDialogState extends State<_HabitSettingsDialog> {
  static const List<String> _modes = <String>['день', 'неделю', 'месяц'];
  static const _timesHint = ' '; // разделитель перед числом раз

  /// Снимок блока: диалог правит его, блок применит по «Сохранить».
  late final _HabitDraft _d = widget.initial;

  late final TextEditingController _unitCtrl =
      TextEditingController(text: _d.unit);
  late final TextEditingController _targetCtrl = TextEditingController(
    text: _d.targetValue == 0 ? '' : '${_d.targetValue}',
  );
  late final TextEditingController _timesCtrl =
      TextEditingController(text: '${_d.times}');
  late final TextEditingController _timesCustomCtrl =
      TextEditingController(text: '${_d.timesCustom}');
  late final TextEditingController _mDaysCtrl =
      TextEditingController(text: '${_d.mDays}');
  late final TextEditingController _nDaysCtrl =
      TextEditingController(text: '${_d.nDays}');

  @override
  void dispose() {
    _unitCtrl.dispose();
    _targetCtrl.dispose();
    _timesCtrl.dispose();
    _timesCustomCtrl.dispose();
    _mDaysCtrl.dispose();
    _nDaysCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Настройки привычки'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Тип.
          Row(
            children: <Widget>[
              _radio(
                _d.type == HabitType.boolean,
                () => setState(() => _d.type = HabitType.boolean),
              ),
              const SizedBox(width: 3),
              const Text(
                'Да/Нет',
                style: TextStyle(fontSize: AppAppearance.titleFontSize),
              ),
              const SizedBox(width: 10),
              _radio(
                _d.type == HabitType.numeric,
                () => setState(() => _d.type = HabitType.numeric),
              ),
              const SizedBox(width: 3),
              const Text(
                'Измеримая',
                style: TextStyle(fontSize: AppAppearance.titleFontSize),
              ),
            ],
          ),
          if (_d.type == HabitType.numeric) ...<Widget>[
            const SizedBox(height: 2),
            Row(
              children: <Widget>[
                const Text(
                  'Единица:',
                  style: TextStyle(fontSize: AppAppearance.titleFontSize),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  width: 60,
                  height: 20,
                  child: TextField(
                    controller: _unitCtrl,
                    style: const TextStyle(
                      fontSize: AppAppearance.titleFontSize,
                    ),
                    decoration: thinFieldDecoration(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 3,
                      ),
                    ),
                    onChanged: (s) => _d.unit = s.trim(),
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'Цель:',
                  style: TextStyle(fontSize: AppAppearance.titleFontSize),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  width: 60,
                  height: 20,
                  child: TextField(
                    controller: _targetCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(
                      fontSize: AppAppearance.titleFontSize,
                    ),
                    decoration: thinFieldDecoration(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 3,
                      ),
                    ),
                    onChanged: (s) => _d.targetValue =
                        double.tryParse(s.replaceAll(',', '.')) ?? 0,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 4),
          // Частота.
          Row(
            children: <Widget>[
              _radio(!_d.perN, () => setState(() => _d.perN = false)),
              const SizedBox(width: 3),
              const Text(
                'Каждый',
                style: TextStyle(fontSize: AppAppearance.titleFontSize),
              ),
              const SizedBox(width: 4),
              CompactDropdown<String>(
                value: _modes[_d.mode],
                text: (v) => v,
                items: _modes,
                onChanged: (v) =>
                    setState(() => _d.mode = _modes.indexOf(v)),
              ),
            ],
          ),
          if (!_d.perN && _d.type == HabitType.boolean && _d.mode > 0)
            ...<Widget>[
              const SizedBox(height: 2),
              _inlineNum(
                'раз в выбранный период:',
                _timesCtrl,
                (v) => _d.times = v,
              ),
            ],
          const SizedBox(height: 2),
          Row(
            children: <Widget>[
              _radio(_d.perN, () => setState(() => _d.perN = true)),
              const SizedBox(width: 3),
              if (_d.type == HabitType.boolean)
                ..._boolPerNRow()
              else
                ..._numericPerNRow(),
            ],
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _d),
          child: const Text('Сохранить'),
        ),
      ],
    );
  }

  List<Widget> _boolPerNRow() => <Widget>[
        const Text(
          _timesHint,
          style: TextStyle(fontSize: AppAppearance.titleFontSize),
        ),
        _numField(_timesCustomCtrl, (v) => _d.timesCustom = v),
        const Text(
          ' раз в',
          style: TextStyle(fontSize: AppAppearance.titleFontSize),
        ),
        _numField(_mDaysCtrl, (v) => _d.mDays = v),
        const Text(
          'дней',
          style: TextStyle(fontSize: AppAppearance.titleFontSize),
        ),
      ];

  List<Widget> _numericPerNRow() => <Widget>[
        const Text(
          'каждые',
          style: TextStyle(fontSize: AppAppearance.titleFontSize),
        ),
        _numField(_nDaysCtrl, (v) => _d.nDays = v),
        const Text(
          'дней',
          style: TextStyle(fontSize: AppAppearance.titleFontSize),
        ),
      ];

  Widget _radio(bool checked, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Icon(
          checked ? Icons.radio_button_checked : Icons.radio_button_off,
          size: 14,
          color: AppAppearance.textPrimary,
        ),
      );

  Widget _inlineNum(
    String label,
    TextEditingController controller,
    ValueChanged<int> onChanged,
  ) =>
      Row(
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(fontSize: AppAppearance.titleFontSize),
          ),
          const SizedBox(width: 4),
          _numField(controller, onChanged),
        ],
      );

  Widget _numField(
    TextEditingController controller,
    ValueChanged<int> onChanged,
  ) =>
      SizedBox(
        width: 40,
        height: 20,
        child: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: AppAppearance.titleFontSize),
          decoration: thinFieldDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 2,
              vertical: 3,
            ),
          ),
          onChanged: (s) {
            final v = int.tryParse(s);
            if (v != null && v >= 1) onChanged(v);
          },
        ),
      );
}