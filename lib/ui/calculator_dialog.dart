// ─────────────────────────────────────────────────────────────────────────
// calculator_dialog.dart — окно калькулятора
//
// Окно по центру экрана: сверху строка выражения, ниже — ответ крупным
// шрифтом, под ответом — клавиши набора пальцами (цифры, знаки, скобки,
// «⌫» и «C» — сброс в пусто). Ответ пересчитывается на каждое изменение
// строки. Тап по ответу копирует его в буфер обмена без разделителей
// тысяч (запятая в дробной части остаётся) и показывает снизу плашку
// «Результат скопирован в буфер». Не вычислилось — поле ответа пустое.
//
// Удержание 2 секунды на поле ввода — ЕДИНСТВЕННОЕ место включения
// обзоров: настройка сохраняется, кнопка «Обзор» появляется в шапке
// главного экрана (в самом окне калькулятора кнопки обзора нет).
// Калькулятор при этом не выключается — обзоры и калькулятор живут
// вместе.
//
// Сам разбор и форматирование — чистая логика в core/calc/calculator.dart;
// окно только показывает, набирает и копирует.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/calc/calculator.dart';
import '../state/app_state.dart' show appStateProvider;
import 'appearance.dart';
import 'common_controls.dart';

/// Открыть окно калькулятора.
Future<void> showCalculatorDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const CalculatorDialog(),
  );
}

/// Что делает клавиша помимо вставки текста.
enum _CalcKeyAction { clear, backspace }

/// Клавиша набора: подпись на кнопке и что она делает. [insert]
/// дописывается в выражение в позицию курсора; [action] — особое
/// действие (сброс, стирание).
class _CalcKey {
  const _CalcKey(this.label, {this.insert, this.action});

  final String label;
  final String? insert;
  final _CalcKeyAction? action;
}

/// Раскладка 4×5 (согласовано): функции сверху, цифры как на телефоне,
/// знаки — правый столбец. Подписи знаков человеческие («÷», «×»,
/// «−»), а в выражение уходит машинный символ.
const List<List<_CalcKey>> _keypadRows = [
  [
    _CalcKey('C', action: _CalcKeyAction.clear),
    _CalcKey('⌫', action: _CalcKeyAction.backspace),
    _CalcKey('(', insert: '('),
    _CalcKey(')', insert: ')'),
  ],
  [
    _CalcKey('7', insert: '7'),
    _CalcKey('8', insert: '8'),
    _CalcKey('9', insert: '9'),
    _CalcKey('÷', insert: '/'),
  ],
  [
    _CalcKey('4', insert: '4'),
    _CalcKey('5', insert: '5'),
    _CalcKey('6', insert: '6'),
    _CalcKey('×', insert: '*'),
  ],
  [
    _CalcKey('1', insert: '1'),
    _CalcKey('2', insert: '2'),
    _CalcKey('3', insert: '3'),
    _CalcKey('−', insert: '-'),
  ],
  [
    _CalcKey('0', insert: '0'),
    _CalcKey(',', insert: ','),
    _CalcKey('^', insert: '^'),
    _CalcKey('+', insert: '+'),
  ],
];

class CalculatorDialog extends ConsumerStatefulWidget {
  const CalculatorDialog({super.key});

  @override
  ConsumerState<CalculatorDialog> createState() => _CalculatorDialogState();
}

class _CalculatorDialogState extends ConsumerState<CalculatorDialog> {
  final TextEditingController _input = TextEditingController();
  final TextEditingController _answer = TextEditingController();

  /// Ответ так, как его надо положить в буфер (без разделителей тысяч).
  /// Пусто — вычислить не удалось, копировать нечего.
  String _clipboardText = '';

  /// Показана ли сейчас плашка о копировании.
  bool _copied = false;

  Timer? _copyTimer; // гасит плашку
  Timer? _holdTimer; // отсчёт удержания на поле ввода

  @override
  void initState() {
    super.initState();
    _input.addListener(_recalc);
  }

  @override
  void dispose() {
    _copyTimer?.cancel();
    _holdTimer?.cancel();
    _input.dispose();
    _answer.dispose();
    super.dispose();
  }

  /// Пересчёт ответа при каждом изменении строки. Ошибка — пустой ответ.
  void _recalc() {
    final source = _input.text;
    final display = calcDisplayAnswer(source);
    final clipboard = calcClipboardAnswer(source);
    if (display == _answer.text && clipboard == _clipboardText) return;
    setState(() {
      _answer.text = display;
      _clipboardText = clipboard;
    });
  }

  /// Копирование ответа: в буфер — без разделителей тысяч, на экран —
  /// плашка снизу. Старое сообщение сменяется новым, а не копится.
  Future<void> _copyAnswer() async {
    if (_clipboardText.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _clipboardText));
    if (!mounted) return;
    _copyTimer?.cancel();
    setState(() => _copied = true);
    _copyTimer = Timer(AppAppearance.calculatorToastDuration, () {
      if (!mounted) return;
      setState(() => _copied = false);
    });
  }

  // ── Удержание на поле ввода → обзоры ───────────────────────────────────

  /// Начало нажатия на поле ввода — запускаем отсчёт удержания.
  /// Отдельный Listener, а не onLongPress: у самого TextField есть своё
  /// долгое нажатие (выделение текста), и в арене жестов оно победило бы
  /// задолго до 2 секунд.
  void _startHold() {
    _holdTimer?.cancel();
    _holdTimer = Timer(AppAppearance.calculatorReviewsHold, _enableReviews);
  }

  void _cancelHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
  }

  /// Удержание 2 с на поле ввода включает обзоры — единственное место
  /// включения. Уже включено — не действие.
  Future<void> _enableReviews() async {
    if (!mounted) return;
    if (ref.read(appStateProvider).reviewsEnabled) return;
    await ref.read(appStateProvider.notifier).setReviewsMode(true);
  }

  // ── Клавиши набора ─────────────────────────────────────────────────────

  void _pressKey(_CalcKey key) {
    switch (key.action) {
      case _CalcKeyAction.clear:
        // Сброс — пусто и в выражении, и в ответе (ответ пересчитается
        // сам: у поля ввода есть слушатель).
        _input.clear();
      case _CalcKeyAction.backspace:
        _deleteLastChar();
      case null:
        _insert(key.insert ?? '');
    }
  }

  /// Вставить символ в позицию курсора (нет выделения — в конец).
  void _insert(String text) {
    if (text.isEmpty) return;
    final value = _input.value;
    final selection = value.selection;
    final start = selection.isValid ? selection.start : value.text.length;
    final end = selection.isValid ? selection.end : value.text.length;
    final next = value.text.replaceRange(start, end, text);
    _input.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + text.length),
    );
  }

  /// Стереть выделенное, а если выделения нет — последний символ.
  void _deleteLastChar() {
    final value = _input.value;
    final text = value.text;
    if (text.isEmpty) return;
    final selection = value.selection;
    final hasSelection = selection.isValid && !selection.isCollapsed;
    final next = hasSelection
        ? text.replaceRange(selection.start, selection.end, '')
        : text.substring(0, text.length - 1);
    _input.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  // ── Рисование ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppAppearance.calculatorWidth,
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Поле ввода: Listener — только ради удержания 2 с.
              Listener(
                onPointerDown: (_) => _startHold(),
                onPointerUp: (_) => _cancelHold(),
                onPointerCancel: (_) => _cancelHold(),
                child: TextField(
                  controller: _input,
                  autofocus: true,
                  style: const TextStyle(
                    fontSize: AppAppearance.titleFontSize,
                  ),
                  decoration: thinFieldDecoration(),
                ),
              ),
              const SizedBox(height: 6),
              // Ответ: поле только для чтения. Фокус не забирает — можно
              // сразу продолжать печатать выражение. Тап — копирование.
              Tooltip(
                message: 'Нажмите, чтобы скопировать',
                waitDuration: const Duration(milliseconds: 400),
                child: TextField(
                  controller: _answer,
                  readOnly: true,
                  canRequestFocus: false,
                  showCursor: false,
                  textAlign: TextAlign.right,
                  onTap: _copyAnswer,
                  style: const TextStyle(
                    fontSize: AppAppearance.calculatorResultFontSize,
                    color: AppAppearance.textPrimary,
                  ),
                  decoration: thinFieldDecoration(),
                ),
              ),
              const SizedBox(height: 8),
              _keypad(),
              // Полоса сообщения о копировании: место занято всегда,
              // чтобы окно не прыгало при появлении и исчезновении.
              SizedBox(
                height: AppAppearance.calculatorToastHeight,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  child: _copied
                      ? const Center(
                          child: Text(
                            'Результат скопирован в буфер',
                            key: ValueKey<String>('calcCopied'),
                            style: TextStyle(
                              fontSize: AppAppearance.previewFontSize,
                              color: AppAppearance.textSecondary,
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Клавиатура набора: ряды из [_keypadRows], клавиши равной ширины.
  Widget _keypad() {
    return Column(
      children: [
        for (var row = 0; row < _keypadRows.length; row++) ...[
          if (row > 0) const SizedBox(height: AppAppearance.calculatorKeyGap),
          Row(
            children: [
              for (var col = 0; col < _keypadRows[row].length; col++) ...[
                if (col > 0)
                  const SizedBox(width: AppAppearance.calculatorKeyGap),
                Expanded(child: _keyButton(_keypadRows[row][col])),
              ],
            ],
          ),
        ],
      ],
    );
  }

  /// Клавиша: тонкая рамка и чёрная подпись — как остальные контролы.
  /// Ключ клавиши — по подписи: тесты нажимают клавишу, а не ищут текст
  /// (цифра может стоять и в ответе).
  Widget _keyButton(_CalcKey key) {
    return SizedBox(
      height: AppAppearance.calculatorKeyHeight,
      child: InkWell(
        key: ValueKey<String>('calcKey:${key.label}'),
        onTap: () => _pressKey(key),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppAppearance.background,
            border: Border.all(color: AppAppearance.accent),
          ),
          child: Text(
            key.label,
            style: const TextStyle(
              fontSize: AppAppearance.calculatorKeyFontSize,
              color: AppAppearance.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
