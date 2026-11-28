// ─────────────────────────────────────────────────────────────────────────
// recurrence_block.dart — блок «Повтор» в редакторе задачи
//
// Повторов у задачи может быть НЕСКОЛЬКО: задача хранит СПИСОК правил
// (JSON-массив в note_attributes, код 17).
//
// У каждой карточки — два режима:
//   ПРОСМОТР: читаемый текст правила (ruleToText) + иконка удаления.
//             Тап по тексту открывает правку.
//   ПРАВКА:   галочка СЛЕВА + текст правила + корзинка СПРАВА.
//             Клик по галочке или по тексту сворачивает в просмотр.
// Новый повтор («+ повтор») открывается сразу в правке.
//
// НАСТРОЙКИ РЕЖИМОВ НЕ СКРЫВАЮТСЯ: у типа видны ВСЕ его режимы со
// своими полями. Радиокнопка показывает активный режим; клик по
// настройке неактивного режима сразу активирует его.
//
// ПОЛЯ НЕЗАВИСИМЫЕ: у каждого режима своё число N и свои наборы.
// При смене типа введённое сохраняется (режим сбрасывается на первый).
//
// ЕЖЕМЕСЯЧНО: названий режимов нет — вместо них контролы.
//   • [радио] кнопки чисел 1..31;
//     ниже: с начала/конца месяца + «каждого N месяца» (интервал);
//   • [радио] номер недели + кнопки дней недели + «каждого N месяца»;
//   • вернуть через N месяцев после завершения.
// ЕЖЕГОДНО:
//   • [радио] кнопки чисел 1..31;
//     ниже: с начала/конца месяца + кнопки месяцев янв..дек;
//   • [радио] номер недели + кнопки дней недели;
//     ниже: кнопки месяцев янв..дек;
//   • вернуть через N лет после завершения.
// Режим «каждую неделю месяца в дни» из интерфейса убран; модель его
// помнит — старые правила читаются (в редакторе конвертируются).
//
// Интервал «каждого N месяца»: месяцы, отстоящие от января на
// кратное N (январь = 1; N=1 — каждый месяц).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../core/recurrence/rule.dart';
import '../core/recurrence/rule_text.dart';
import 'appearance.dart';
import 'common_controls.dart';

class RecurrenceBlock extends StatefulWidget {
  const RecurrenceBlock({
    super.key,
    required this.initialRules,
    required this.onChanged,
  });

  /// Правила, уже сохранённые у задачи: из них делаются черновики.
  final List<RecurrenceRule> initialRules;

  /// Вызывается при каждом изменении: актуальный список ПРАВИЛ —
  /// валидные черновики по порядку карточек.
  final ValueChanged<List<RecurrenceRule>> onChanged;

  @override
  State<RecurrenceBlock> createState() => _RecurrenceBlockState();
}

class _RecurrenceBlockState extends State<RecurrenceBlock> {
  static const _weekdayShort = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];
  static const _monthShort = [
    'янв',
    'фев',
    'мар',
    'апр',
    'май',
    'июн',
    'июл',
    'авг',
    'сен',
    'окт',
    'ноя',
    'дек',
  ];

  final List<_RuleDraft> _drafts = [];

  @override
  void initState() {
    super.initState();
    for (final r in widget.initialRules) {
      _drafts.add(_RuleDraft.fromRule(r));
    }
    // Сообщить начальный список — кадр спустя (во время сборки дерева
    // менять состояние хозяина нельзя).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onChanged(_builtRules());
    });
  }

  /// Все правки черновиков идут через этот метод: изменил — и тут же
  /// сообщил редактору. Забыть onChanged невозможно.
  void _edit(VoidCallback mutate) {
    setState(mutate);
    widget.onChanged(_builtRules());
  }

  /// Клик по настройке неактивного режима: активировать режим И
  /// применить правку одним действием.
  void _editMode(_RuleDraft d, RecurrenceMode m, VoidCallback mutate) {
    _edit(() {
      d.mode = m;
      mutate();
    });
  }

  /// Собрать список правил из черновиков. Правило с нехваткой данных
  /// молча пропускается.
  List<RecurrenceRule> _builtRules() {
    final out = <RecurrenceRule>[];
    for (final d in _drafts) {
      final r = d.build();
      if (r != null) out.add(r);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Повтор'),
          for (final d in _drafts) _ruleCard(d),
          ValueChip(
            label: '+ повтор',
            onTap: () => _edit(() => _drafts.add(_RuleDraft())),
            dimmed: true,
          ),
        ],
      ),
    );
  }

  // ── Карточка: два режима ───────────────────────────────────────────────

  Widget _ruleCard(_RuleDraft d) => d.editing ? _editCard(d) : _viewCard(d);

  /// Текст правила для шапки и просмотра: читаемая фраза или серая
  /// подпись типа, если настройка не закончена.
  (String, bool) _cardText(_RuleDraft d) {
    final rule = d.build();
    return rule == null
        ? (ruleTypeText(d.type), false)
        : (ruleToText(rule), true);
  }

  /// ПРОСМОТР: текст правила + иконка удаления; тап по тексту — правка.
  Widget _viewCard(_RuleDraft d) {
    final (text, complete) = _cardText(d);
    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 2),
      padding: const EdgeInsets.fromLTRB(2, 1, 2, 1),
      decoration: BoxDecoration(
        border: Border.all(color: AppAppearance.textSecondary, width: 0.5),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => setState(() => d.editing = true),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: AppAppearance.titleFontSize,
                    color: complete
                        ? AppAppearance.textPrimary
                        : AppAppearance.textSecondary,
                  ),
                ),
              ),
            ),
          ),
          SmallIconButton(
            tooltip: 'Удалить повтор',
            icon: Icons.delete_outline,
            onPressed: () => _edit(() => _drafts.remove(d)),
          ),
        ],
      ),
    );
  }

  /// ПРАВКА: галочка слева, текст правила, корзинка справа. Клик по
  /// галочке или тексту сворачивает в просмотр. Ниже — настройка.
  Widget _editCard(_RuleDraft d) {
    final (text, complete) = _cardText(d);
    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 2),
      padding: const EdgeInsets.fromLTRB(2, 1, 2, 1),
      decoration: BoxDecoration(
        border: Border.all(color: AppAppearance.textSecondary, width: 0.5),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SmallIconButton(
                tooltip: 'Готово — вернуться к тексту',
                icon: Icons.check,
                onPressed: () => setState(() => d.editing = false),
              ),
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => d.editing = false),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                    child: Text(
                      text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppAppearance.titleFontSize,
                        color: complete
                            ? AppAppearance.textPrimary
                            : AppAppearance.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
              SmallIconButton(
                tooltip: 'Удалить повтор',
                icon: Icons.delete_outline,
                onPressed: () => _edit(() => _drafts.remove(d)),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 2,
                    runSpacing: 2,
                    children: [
                      for (final t in RecurrenceType.values)
                        SegmentChip(
                          active: d.type == t,
                          text: _typeLabel(t),
                          onTap: () => _edit(() => d.switchType(t)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                ..._modeRows(d),
                _endRow(d),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _typeLabel(RecurrenceType t) => switch (t) {
    RecurrenceType.daily => 'ежедневно',
    RecurrenceType.weekly => 'еженедельно',
    RecurrenceType.monthly => 'ежемесячно',
    RecurrenceType.yearly => 'ежегодно',
  };

  /// Режимы типа — ВСЕ ВИДНЫ одновременно, настройки не скрываются.
  List<Widget> _modeRows(_RuleDraft d) {
    switch (d.type) {
      case RecurrenceType.daily:
        return [
          _radioRowInline(
            before: 'каждый',
            after: 'день',
            checked: d.mode == RecurrenceMode.everyN,
            onCheck: () => _edit(() => d.mode = RecurrenceMode.everyN),
            n: d.nDailyEvery,
            onN: (v) =>
                _editMode(d, RecurrenceMode.everyN, () => d.nDailyEvery = v),
          ),
          _radioRow(
            'каждый будний день (пн–пт)',
            d.mode == RecurrenceMode.weekdays,
            () => _edit(() => d.mode = RecurrenceMode.weekdays),
          ),
          _radioRowInline(
            before: 'вернуть через',
            after: 'дней после завершения',
            checked: d.mode == RecurrenceMode.afterComplete,
            onCheck: () => _edit(() => d.mode = RecurrenceMode.afterComplete),
            n: d.nDailyAfter,
            onN: (v) => _editMode(d, RecurrenceMode.afterComplete, () {
              d.nDailyAfter = v;
            }),
          ),
        ];
      case RecurrenceType.weekly:
        return [
          _radioRowInline(
            before: 'каждую',
            after: 'неделю в дни',
            checked: d.mode == RecurrenceMode.everyN,
            onCheck: () => _edit(() => d.mode = RecurrenceMode.everyN),
            n: d.nWeeklyEvery,
            onN: (v) =>
                _editMode(d, RecurrenceMode.everyN, () => d.nWeeklyEvery = v),
          ),
          _weekdaySegments(d, RecurrenceMode.everyN, d.weeklyDays),
          _radioRowInline(
            before: 'вернуть через',
            after: 'недель после завершения',
            checked: d.mode == RecurrenceMode.afterComplete,
            onCheck: () => _edit(() => d.mode = RecurrenceMode.afterComplete),
            n: d.nWeeklyAfter,
            onN: (v) => _editMode(d, RecurrenceMode.afterComplete, () {
              d.nWeeklyAfter = v;
            }),
          ),
        ];
      case RecurrenceType.monthly:
        return [
          _monthlyDaysRow(d),
          _monthlyDaysOptionsRow(d),
          _monthlyNthRow(d),
          _radioRowInline(
            before: 'вернуть через',
            after: 'месяцев после завершения',
            checked: d.mode == RecurrenceMode.afterComplete,
            onCheck: () => _edit(() => d.mode = RecurrenceMode.afterComplete),
            n: d.nMonthlyAfter,
            onN: (v) => _editMode(d, RecurrenceMode.afterComplete, () {
              d.nMonthlyAfter = v;
            }),
          ),
        ];
      case RecurrenceType.yearly:
        return [
          _yearDaysRow(d),
          _yearDaysOptionsRow(d),
          _yearNthRow(d),
          _yearNthMonthsRow(d),
          _radioRowInline(
            before: 'вернуть через',
            after: 'лет после завершения',
            checked: d.mode == RecurrenceMode.afterComplete,
            onCheck: () => _edit(() => d.mode = RecurrenceMode.afterComplete),
            n: d.nYearlyAfter,
            onN: (v) => _editMode(d, RecurrenceMode.afterComplete, () {
              d.nYearlyAfter = v;
            }),
          ),
        ];
    }
  }

  // ── Ежемесячные строки ─────────────────────────────────────────────────

  /// ЕЖЕМЕСЯЧНО, «числа месяца»: радио + кнопки 1..31 без названия.
  Widget _monthlyDaysRow(_RuleDraft d) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _radioIcon(
            d.mode == RecurrenceMode.dayNofM,
            () => _edit(() => d.mode = RecurrenceMode.dayNofM),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Wrap(
                spacing: 2,
                runSpacing: 2,
                children: [
                  for (var i = 1; i <= 31; i++)
                    SegmentChip(
                      active: d.monthDays.contains(i),
                      text: '$i',
                      onTap: () => _editMode(d, RecurrenceMode.dayNofM, () {
                        d.monthDays.contains(i)
                            ? d.monthDays.remove(i)
                            : d.monthDays.add(i);
                      }),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// ЕЖЕМЕСЯЧНО, числа месяца — вторая строка: с начала/конца +
  /// «каждого N месяца» (интервал от января; N=1 — каждый месяц).
  Widget _monthlyDaysOptionsRow(_RuleDraft d) {
    return Padding(
      padding: const EdgeInsets.only(left: 20, bottom: 2),
      child: Wrap(
        spacing: 4,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          CompactDropdown<bool>(
            value: d.monthDaysFromEnd,
            text: (v) => v ? 'с конца месяца' : 'с начала месяца',
            items: const [false, true],
            onChanged: (v) => _editMode(
              d,
              RecurrenceMode.dayNofM,
              () => d.monthDaysFromEnd = v,
            ),
          ),
          const Text(
            'каждого',
            style: TextStyle(fontSize: AppAppearance.titleFontSize),
          ),
          _inlineN(
            value: d.nMonthlyInterval,
            onChanged: (v) => _editMode(
              d,
              RecurrenceMode.dayNofM,
              () => d.nMonthlyInterval = v,
            ),
          ),
          const Text(
            'месяца',
            style: TextStyle(fontSize: AppAppearance.titleFontSize),
          ),
        ],
      ),
    );
  }

  /// ЕЖЕМЕСЯЧНО, «номер-день месяца»: радио + номер + кнопки дней
  /// недели + «каждого N месяца» — одной строкой (перенос при тесноте).
  Widget _monthlyNthRow(_RuleDraft d) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _radioIcon(
            d.mode == RecurrenceMode.nthWeekdayM,
            () => _edit(() => d.mode = RecurrenceMode.nthWeekdayM),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Wrap(
                spacing: 4,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _dropNth(
                    d.monthNth ?? Nth.first,
                    (v) => _editMode(
                      d,
                      RecurrenceMode.nthWeekdayM,
                      () => d.monthNth = v,
                    ),
                  ),
                  ..._weekdayChips(
                    d,
                    RecurrenceMode.nthWeekdayM,
                    d.monthWeekdays,
                  ),
                  const Text(
                    'каждого',
                    style: TextStyle(fontSize: AppAppearance.titleFontSize),
                  ),
                  _inlineN(
                    value: d.nMonthlyNthInterval,
                    onChanged: (v) => _editMode(
                      d,
                      RecurrenceMode.nthWeekdayM,
                      () => d.nMonthlyNthInterval = v,
                    ),
                  ),
                  const Text(
                    'месяца',
                    style: TextStyle(fontSize: AppAppearance.titleFontSize),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Ежегодные строки ───────────────────────────────────────────────────

  /// ЕЖЕГОДНО, «число месяца»: радио + кнопки 1..31 без названия.
  Widget _yearDaysRow(_RuleDraft d) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _radioIcon(
            d.mode == RecurrenceMode.dayOfMonth,
            () => _edit(() => d.mode = RecurrenceMode.dayOfMonth),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Wrap(
                spacing: 2,
                runSpacing: 2,
                children: [
                  for (var i = 1; i <= 31; i++)
                    SegmentChip(
                      active: d.yearDays.contains(i),
                      text: '$i',
                      onTap: () => _editMode(d, RecurrenceMode.dayOfMonth, () {
                        d.yearDays.contains(i)
                            ? d.yearDays.remove(i)
                            : d.yearDays.add(i);
                      }),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// ЕЖЕГОДНО, числа месяца — вторая строка: с начала/конца +
  /// кнопки месяцев (мультивыбор).
  Widget _yearDaysOptionsRow(_RuleDraft d) {
    return Padding(
      padding: const EdgeInsets.only(left: 20, bottom: 2),
      child: Wrap(
        spacing: 4,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          CompactDropdown<bool>(
            value: d.yearDaysFromEnd,
            text: (v) => v ? 'с конца месяца' : 'с начала месяца',
            items: const [false, true],
            onChanged: (v) => _editMode(
              d,
              RecurrenceMode.dayOfMonth,
              () => d.yearDaysFromEnd = v,
            ),
          ),
          ..._monthChips(d, RecurrenceMode.dayOfMonth, d.yearMonths),
        ],
      ),
    );
  }

  /// ЕЖЕГОДНО, «номер-день месяца»: радио + номер + кнопки дней недели.
  Widget _yearNthRow(_RuleDraft d) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _radioIcon(
            d.mode == RecurrenceMode.nthWeekday,
            () => _edit(() => d.mode = RecurrenceMode.nthWeekday),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Wrap(
                spacing: 4,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _dropNth(
                    d.yearNth ?? Nth.first,
                    (v) => _editMode(
                      d,
                      RecurrenceMode.nthWeekday,
                      () => d.yearNth = v,
                    ),
                  ),
                  ..._weekdayChips(
                    d,
                    RecurrenceMode.nthWeekday,
                    d.yearWeekdays,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// ЕЖЕГОДНО, номер-день месяца — вторая строка: кнопки месяцев.
  Widget _yearNthMonthsRow(_RuleDraft d) {
    return Padding(
      padding: const EdgeInsets.only(left: 20, bottom: 2),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: _monthChips(d, RecurrenceMode.nthWeekday, d.yearNthMonths),
      ),
    );
  }

  // ── Мелкие контролы ────────────────────────────────────────────────────

  /// Иконка радиокнопки без текста (названия режимов заменены
  /// контролами).
  Widget _radioIcon(bool checked, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Icon(
        checked ? Icons.radio_button_checked : Icons.radio_button_off,
        size: 14,
        color: AppAppearance.textPrimary,
      ),
    );
  }

  Widget _radioRow(String label, bool checked, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Icon(
              checked ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 14,
              color: AppAppearance.textPrimary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
          ],
        ),
      ),
    );
  }

  /// Радиострока с полем N в тексте. Дети — Wrap: при узком окне
  /// переносятся по словам (согласовано).
  Widget _radioRowInline({
    required String before,
    required String after,
    required bool checked,
    required VoidCallback onCheck,
    required int n,
    required ValueChanged<int> onN,
  }) {
    return InkWell(
      onTap: onCheck,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Wrap(
          spacing: 4,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(
              checked ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 14,
              color: AppAppearance.textPrimary,
            ),
            Text(
              before,
              style: const TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
            _inlineN(value: n, onChanged: onN),
            Text(
              after,
              style: const TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
          ],
        ),
      ),
    );
  }

  /// Маленькое числовое поле, ВСТРОЕННОЕ в текст радиостроки.
  Widget _inlineN({required int value, required ValueChanged<int> onChanged}) {
    return SizedBox(
      width: 40,
      height: 20,
      child: TextField(
        controller: TextEditingController(text: '$value'),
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

  /// Дни недели — сегменты с МНОЖЕСТВЕННЫМ выбором (еженедельное).
  Widget _weekdaySegments(_RuleDraft d, RecurrenceMode m, Set<int> days) {
    return Padding(
      padding: const EdgeInsets.only(left: 20, bottom: 2),
      child: Row(
        children: [
          for (var i = 1; i <= 7; i++)
            SegmentChip(
              active: days.contains(i),
              text: _weekdayShort[i - 1],
              onTap: () => _editMode(d, m, () {
                days.contains(i) ? days.remove(i) : days.add(i);
              }),
            ),
        ],
      ),
    );
  }

  /// Кнопки дней недели с МНОЖЕСТВЕННЫМ выбором — «номер-день
  /// месяца» в ежемесячных и ежегодных (как дети чужого Wrap).
  List<Widget> _weekdayChips(
    _RuleDraft d,
    RecurrenceMode m,
    Set<int> selected,
  ) => [
    for (var i = 1; i <= 7; i++)
      SegmentChip(
        active: selected.contains(i),
        text: _weekdayShort[i - 1],
        onTap: () => _editMode(d, m, () {
          selected.contains(i) ? selected.remove(i) : selected.add(i);
        }),
      ),
  ];

  /// Кнопки месяцев янв..дек (мультивыбор) — как дети чужого Wrap.
  List<Widget> _monthChips(_RuleDraft d, RecurrenceMode m, Set<int> months) => [
    for (var i = 1; i <= 12; i++)
      SegmentChip(
        active: months.contains(i),
        text: _monthShort[i - 1],
        onTap: () => _editMode(d, m, () {
          months.contains(i) ? months.remove(i) : months.add(i);
        }),
      ),
  ];

  // ── Выпадающие списки (компактные, через меню) ─────────────────────────

  Widget _dropNth(Nth value, ValueChanged<Nth> onChanged) =>
      CompactDropdown<Nth>(
        value: value,
        text: (n) => switch (n) {
          Nth.first => 'первый',
          Nth.second => 'второй',
          Nth.third => 'третий',
          Nth.fourth => 'четвёртый',
          Nth.last => 'последний',
        },
        items: Nth.values,
        onChanged: onChanged,
      );

  /// Окончание правила: всегда / после N раз / до даты. Одна строка,
  /// переносится при узком окне.
  Widget _endRow(_RuleDraft d) {
    return Padding(
      padding: const EdgeInsets.only(left: 20, bottom: 2),
      child: Wrap(
        spacing: 4,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text(
            'Окончание:',
            style: TextStyle(fontSize: AppAppearance.titleFontSize),
          ),
          // «всегда»
          InkWell(
            onTap: () => _edit(() => d.endKind = RecurrenceEndKind.never),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    d.endKind == RecurrenceEndKind.never
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    size: 14,
                    color: AppAppearance.textPrimary,
                  ),
                  const SizedBox(width: 3),
                  const Text(
                    'всегда',
                    style: TextStyle(fontSize: AppAppearance.titleFontSize),
                  ),
                ],
              ),
            ),
          ),
          // «после N раз»
          InkWell(
            onTap: () => _edit(() => d.endKind = RecurrenceEndKind.after),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    d.endKind == RecurrenceEndKind.after
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    size: 14,
                    color: AppAppearance.textPrimary,
                  ),
                  const SizedBox(width: 3),
                  const Text(
                    'после',
                    style: TextStyle(fontSize: AppAppearance.titleFontSize),
                  ),
                  _inlineN(
                    value: d.endCount,
                    onChanged: (v) => _edit(() {
                      d.endKind = RecurrenceEndKind.after;
                      d.endCount = v;
                    }),
                  ),
                  Text(
                    ruPlural(d.endCount, 'раз', 'раза', 'раз'),
                    style: const TextStyle(
                      fontSize: AppAppearance.titleFontSize,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // «до даты» — тап по радио выбирает, тап по кнопке задаёт дату
          // (и тоже выбирает).
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => _edit(() => d.endKind = RecurrenceEndKind.until),
                child: Icon(
                  d.endKind == RecurrenceEndKind.until
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  size: 14,
                  color: AppAppearance.textPrimary,
                ),
              ),
              TextButton(
                onPressed: () => _pickEndDate(d),
                child: Text(
                  d.endDate == null
                      ? 'выбрать дату'
                      : 'до ${_fmtDate(d.endDate!)}',
                  style: const TextStyle(fontSize: AppAppearance.titleFontSize),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickEndDate(_RuleDraft d) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: d.endDate ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null) return;
    _edit(() {
      d.endKind = RecurrenceEndKind.until;
      d.endDate = DateTime(date.year, date.month, date.day);
    });
  }

  String _fmtDate(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}.${two(d.month)}.${d.year}';
  }
}

/// Черновик одного правила повтора. Mutable: правки идут в черновик,
/// в задачу правила попадают только через onChanged, а в базу — при
/// выходе из редактора.
///
/// У КАЖДОГО РЕЖИМА — СВОИ поля: правка одного режима не задевает
/// соседние. При смене типа данные сохраняются.
/// Черновик одного правила повтора. Mutable: правки идут в черновик,
/// в задачу правила попадают только через onChanged, а в базу — при
/// выходе из редактора.
///
/// У КАЖДОГО РЕЖИМА — СВОИ поля: правка одного режима не задевает
/// соседние. При смене типа данные сохраняются.
class _RuleDraft {
  _RuleDraft() {
    editing = true; // новый повтор сразу открывается в правке
  }

  /// Разобрать сохранённое правило в поля ЕГО режима.
  _RuleDraft.fromRule(RecurrenceRule r) {
    type = r.type;
    mode = r.mode;
    switch (r.mode) {
      case RecurrenceMode.everyN:
        switch (r.type) {
          case RecurrenceType.daily:
            nDailyEvery = r.n;
          case RecurrenceType.weekly:
            nWeeklyEvery = r.n;
            weeklyDays.addAll(r.days);
          case RecurrenceType.monthly:
            // Режим «N-я неделя месяца» из интерфейса убран (решение):
            // загружаем в «номер-день месяца» — ближайший по смыслу.
            mode = RecurrenceMode.nthWeekdayM;
            monthNth = r.nth ?? Nth.first;
            monthWeekdays.addAll(r.days);
            nMonthlyNthInterval = r.months.isEmpty && r.n > 1 ? r.n : 1;
          case RecurrenceType.yearly:
            break;
        }
      case RecurrenceMode.weekdays:
        break;
      case RecurrenceMode.dayNofM:
        monthDays.addAll(r.days.where((x) => x > 0));
        monthDaysFromEnd = r.fromEnd;
        // Месяцы старых правил сохраняем как есть (интерфейс их не
        // правит) — при сохранении не потеряются.
        monthsDayNofM.addAll(r.months);
        nMonthlyInterval = r.months.isEmpty && r.n > 1 ? r.n : 1;
      case RecurrenceMode.nthWeekdayM:
        monthNth = r.nth ?? Nth.first;
        monthWeekdays.addAll(r.nthWeekdays);
        monthsNthWd.addAll(r.months);
        nMonthlyNthInterval = r.months.isEmpty && r.n > 1 ? r.n : 1;
      case RecurrenceMode.dayOfMonth:
        yearDays.addAll(r.days.where((x) => x > 0));
        yearDaysFromEnd = r.fromEnd;
        yearMonths.addAll(r.months);
      case RecurrenceMode.nthWeekday:
        yearNth = r.nth ?? Nth.first;
        yearWeekdays.addAll(r.nthWeekdays);
        yearNthMonths.addAll(r.months);
      case RecurrenceMode.afterComplete:
        switch (r.type) {
          case RecurrenceType.daily:
            nDailyAfter = r.n;
          case RecurrenceType.weekly:
            nWeeklyAfter = r.n;
          case RecurrenceType.yearly:
            nYearlyAfter = r.n;
          case RecurrenceType.monthly:
            nMonthlyAfter = r.n;
        }
    }
    endKind = r.end?.kind ?? RecurrenceEndKind.never;
    endCount = r.end?.count ?? 1;
    endDate = r.end?.date;
    doneCount = r.doneCount;
  }

  /// Режим карточки: true — правка, false — просмотр.
  bool editing = false;

  RecurrenceType type = RecurrenceType.daily;
  RecurrenceMode mode = RecurrenceMode.everyN;

  // ─ Ежедневно ──
  int nDailyEvery = 1;
  int nDailyAfter = 1;

  // ─ Еженедельно ──
  int nWeeklyEvery = 1;
  final Set<int> weeklyDays = {};
  int nWeeklyAfter = 1;

  // ─ Ежемесячно (у каждого режима своё) ──
  final Set<int> monthDays = {}; // «числа месяца»
  bool monthDaysFromEnd = false;
  int nMonthlyInterval = 1; // «каждого N месяца»
  final Set<int> monthsDayNofM = {}; // месяцы СТАРЫХ правил; UI не правит
  Nth? monthNth; // номер «номер-дня месяца»
  final Set<int> monthWeekdays = {}; // дни недели (несколько)
  final Set<int> monthsNthWd = {}; // месяцы СТАРЫХ правил; UI не правит
  int nMonthlyNthInterval = 1; // «каждого N месяца»
  int nMonthlyAfter = 1;

  // ─ Ежегодно ──
  final Set<int> yearDays = {}; // «число месяца»
  bool yearDaysFromEnd = false;
  final Set<int> yearMonths = {}; // месяцы «числа месяца»
  Nth? yearNth;
  final Set<int> yearWeekdays = {}; // дни недели «номер-дня месяца»
  final Set<int> yearNthMonths = {}; // месяцы «номер-дня месяца»
  int nYearlyAfter = 1;

  // ─ Окончание ──
  RecurrenceEndKind endKind = RecurrenceEndKind.never;
  int endCount = 1; // «после N раз»
  DateTime? endDate; // «до даты»
  int doneCount = 0; // счётчик из сохранённого правила (не правится)

  /// Смена типа: режим сбрасывается на первый, ВВЕДЁННОЕ НЕ СТИРАЕТСЯ.
  void switchType(RecurrenceType t) {
    type = t;
    mode = RecurrenceMode.everyN;
  }

  /// Собрать правило АКТИВНОГО режима. null — данных мало: такое
  /// правило молча не сохраняется, а в шапке виден серой подписью типа.
  RecurrenceRule? build() {
    // Окончание: «до даты» без даты = пока «всегда».
    RecurrenceEnd? end;
    switch (endKind) {
      case RecurrenceEndKind.never:
        end = null;
      case RecurrenceEndKind.after:
        end = RecurrenceEnd.after(endCount < 1 ? 1 : endCount);
      case RecurrenceEndKind.until:
        end = endDate == null ? null : RecurrenceEnd.until(endDate!);
    }

    switch (type) {
      case RecurrenceType.daily:
        switch (mode) {
          case RecurrenceMode.everyN:
            return RecurrenceRule(
              type: type,
              mode: mode,
              n: nDailyEvery,
              end: end,
              doneCount: doneCount,
            );
          case RecurrenceMode.weekdays:
            return RecurrenceRule(
              type: type,
              mode: mode,
              end: end,
              doneCount: doneCount,
            );
          case RecurrenceMode.afterComplete:
            return RecurrenceRule(
              type: type,
              mode: mode,
              n: nDailyAfter,
              end: end,
              doneCount: doneCount,
            );
          default:
            return null;
        }
      case RecurrenceType.weekly:
        switch (mode) {
          case RecurrenceMode.everyN:
            if (weeklyDays.isEmpty) return null;
            return RecurrenceRule(
              type: type,
              mode: mode,
              n: nWeeklyEvery,
              days: weeklyDays.toList(),
              end: end,
              doneCount: doneCount,
            );
          case RecurrenceMode.afterComplete:
            return RecurrenceRule(
              type: type,
              mode: mode,
              n: nWeeklyAfter,
              end: end,
              doneCount: doneCount,
            );
          default:
            return null;
        }
      case RecurrenceType.monthly:
        switch (mode) {
          case RecurrenceMode.dayNofM:
            if (monthDays.isEmpty) return null;
            return RecurrenceRule(
              type: type,
              mode: mode,
              n: nMonthlyInterval,
              days: monthDays.toList(),
              months: monthsDayNofM.toList(),
              fromEnd: monthDaysFromEnd,
              end: end,
              doneCount: doneCount,
            );
          case RecurrenceMode.nthWeekdayM:
            if (monthWeekdays.isEmpty) return null;
            return RecurrenceRule(
              type: type,
              mode: mode,
              n: nMonthlyNthInterval,
              nth: monthNth ?? Nth.first,
              days: monthWeekdays.toList(),
              months: monthsNthWd.toList(),
              end: end,
              doneCount: doneCount,
            );
          case RecurrenceMode.afterComplete:
            return RecurrenceRule(
              type: type,
              mode: mode,
              n: nMonthlyAfter,
              end: end,
              doneCount: doneCount,
            );
          default:
            return null;
        }
      case RecurrenceType.yearly:
        switch (mode) {
          case RecurrenceMode.dayOfMonth:
            if (yearDays.isEmpty || yearMonths.isEmpty) return null;
            return RecurrenceRule(
              type: type,
              mode: mode,
              days: yearDays.toList(),
              months: yearMonths.toList(),
              fromEnd: yearDaysFromEnd,
              end: end,
              doneCount: doneCount,
            );
          case RecurrenceMode.nthWeekday:
            if (yearWeekdays.isEmpty || yearNthMonths.isEmpty) {
              return null;
            }
            return RecurrenceRule(
              type: type,
              mode: mode,
              nth: yearNth ?? Nth.first,
              days: yearWeekdays.toList(),
              months: yearNthMonths.toList(),
              end: end,
              doneCount: doneCount,
            );
          case RecurrenceMode.afterComplete:
            return RecurrenceRule(
              type: type,
              mode: mode,
              n: nYearlyAfter,
              end: end,
              doneCount: doneCount,
            );
          default:
            return null;
        }
    }
  }
}
