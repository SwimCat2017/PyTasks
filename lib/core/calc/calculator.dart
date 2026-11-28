// ─────────────────────────────────────────────────────────────────────────
// calculator.dart — калькулятор: разбор строки выражения и вывод ответа
//
// Чистые функции без Flutter: окно (ui/calculator_dialog.dart) только
// показывает строку и ответ. Разбор — рекурсивный спуск по приоритетам:
//   + -   (ниже всего),  * /   (выше),  унарный минус,  ^ (право-
//   ассоциативный: 2^3^2 = 512), скобки и числа. Дробная часть — точка
//   или запятая, пробелы игнорируются.
//
// Любая ошибка — мусор в строке, деление на ноль, NaN/бесконечность,
// слишком длинное выражение или глубокая вложенность скобок — даёт
// ПУСТОЙ ответ. Никаких исключений и зависаний: программа не должна
// страдать из-за введённого текста.
//
// Вывод: на экране — разделитель тысяч пробелом и запятая в дробной
// части («1 234 567,5»); в буфер обмена — то же число без разделителей
// тысяч, запятая остаётся («1234567,5»).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

/// Предел длины введённой строки: страховка от зависания на гигантском
/// вводе. Разумное выражение короче на порядки.
const int calcMaxExpressionLength = 400;

/// Предел вложенности скобок: глубже — ответ пустой, а не переполнение
/// стека рекурсивного разбора.
const int calcMaxDepth = 40;

/// Значение выражения или null, если вычислить нельзя.
double? evaluateCalcExpression(String source) {
  if (source.length > calcMaxExpressionLength) return null;
  final parser = _CalcParser(source);
  final value = parser.parse();
  if (value == null || !value.isFinite) return null;
  return value;
}

/// Ответ для экрана: разделители тысяч и запятая. Не вычислилось — ''.
String calcDisplayAnswer(String source) {
  final value = evaluateCalcExpression(source);
  return value == null ? '' : formatCalcNumber(value, thousands: true);
}

/// Ответ для буфера обмена: без разделителей тысяч, запятая остаётся.
/// Не вычислилось — ''.
String calcClipboardAnswer(String source) {
  final value = evaluateCalcExpression(source);
  return value == null ? '' : formatCalcNumber(value, thousands: false);
}

/// Число без хвостовых нулей и без экспоненты (для обычных величин),
/// с разделителем тысяч [thousands] и запятой в дробной части.
String formatCalcNumber(double value, {bool thousands = true}) {
  if (!value.isFinite) return '';
  if (value == 0) return '0'; // ловит и -0.0
  // Очень маленькие и очень большие величины double сам переводит в
  // экспоненту: разделять тысячи там нечего, оставляем как есть.
  if (value.abs() >= 1e21 || value.abs() < 1e-10) {
    return value.toString().replaceAll('.', ',');
  }
  var text = value.toStringAsFixed(10);
  if (text.contains('.')) {
    text = text.replaceFirst(RegExp(r'0+$'), '');
    if (text.endsWith('.')) text = text.substring(0, text.length - 1);
  }
  final negative = text.startsWith('-');
  if (negative) text = text.substring(1);
  final dot = text.indexOf('.');
  var integer = dot < 0 ? text : text.substring(0, dot);
  final fraction = dot < 0 ? '' : text.substring(dot + 1);
  if (thousands) {
    final buffer = StringBuffer();
    for (var i = 0; i < integer.length; i++) {
      if (i > 0 && (integer.length - i) % 3 == 0) buffer.write(' ');
      buffer.write(integer[i]);
    }
    integer = buffer.toString();
  }
  final body = fraction.isEmpty ? integer : '$integer,$fraction';
  return negative ? '-$body' : body;
}

// ── Разбор выражения ─────────────────────────────────────────────────────

class _CalcParser {
  _CalcParser(this._source);

  final String _source;
  int _pos = 0;
  int _depth = 0;

  double? parse() {
    final value = _expression();
    if (value == null) return null;
    _skipSpaces();
    if (_pos != _source.length) return null; // лишние символы — ошибка
    return value;
  }

  /// Сложение и вычитание — самый низкий приоритет.
  double? _expression() {
    final first = _term();
    if (first == null) return null;
    double value = first; // уже не null: в цикле промоушен не сохраняется
    while (true) {
      _skipSpaces();
      final op = _peek();
      if (op == '+') {
        _pos++;
        final right = _term();
        if (right == null) return null;
        value = value + right;
      } else if (op == '-') {
        _pos++;
        final right = _term();
        if (right == null) return null;
        value = value - right;
      } else {
        return value;
      }
    }
  }

  /// Умножение и деление.
  double? _term() {
    final first = _unary();
    if (first == null) return null;
    double value = first; // уже не null: в цикле промоушен не сохраняется
    while (true) {
      _skipSpaces();
      final op = _peek();
      if (op == '*') {
        _pos++;
        final right = _unary();
        if (right == null) return null;
        value = value * right;
      } else if (op == '/') {
        _pos++;
        final right = _unary();
        // Деление на ноль — не «бесконечность», а «не вычислить».
        if (right == null || right == 0) return null;
        value = value / right;
      } else {
        return value;
      }
    }
  }

  /// Унарные плюс и минус: -2^2 = -4.
  double? _unary() {
    _skipSpaces();
    final op = _peek();
    if (op == '+') {
      _pos++;
      return _unary();
    }
    if (op == '-') {
      _pos++;
      final value = _unary();
      return value == null ? null : -value;
    }
    return _power();
  }

  /// Степень — правая ассоциация: 2^3^2 = 2^(3^2).
  double? _power() {
    final base = _primary();
    if (base == null) return null;
    _skipSpaces();
    if (_peek() != '^') return base;
    _pos++;
    final exponent = _unary();
    if (exponent == null) return null;
    final value = math.pow(base, exponent).toDouble();
    return value.isFinite ? value : null;
  }

  /// Скобки и числа.
  double? _primary() {
    _skipSpaces();
    if (_peek() == '(') {
      if (_depth >= calcMaxDepth) return null;
      _pos++;
      _depth++;
      final value = _expression();
      _depth--;
      if (value == null) return null;
      _skipSpaces();
      if (_peek() != ')') return null;
      _pos++;
      return value;
    }
    return _number();
  }

  double? _number() {
    _skipSpaces();
    final start = _pos;
    var hasDigits = false;
    while (_pos < _source.length && _isDigit(_source[_pos])) {
      _pos++;
      hasDigits = true;
    }
    if (_pos < _source.length &&
        (_source[_pos] == '.' || _source[_pos] == ',')) {
      _pos++;
      while (_pos < _source.length && _isDigit(_source[_pos])) {
        _pos++;
        hasDigits = true;
      }
    }
    if (!hasDigits) {
      _pos = start;
      return null;
    }
    final text = _source.substring(start, _pos).replaceAll(',', '.');
    return double.tryParse(text);
  }

  static bool _isDigit(String ch) {
    final code = ch.codeUnitAt(0);
    return code >= 0x30 && code <= 0x39;
  }

  void _skipSpaces() {
    while (_pos < _source.length) {
      final ch = _source[_pos];
      if (ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r') {
        _pos++;
      } else {
        return;
      }
    }
  }

  String _peek() => _pos < _source.length ? _source[_pos] : '';
}
