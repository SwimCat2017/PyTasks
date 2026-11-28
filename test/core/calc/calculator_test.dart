// Проверки калькулятора: приоритеты и скобки, степень, унарный минус,
// «не вычислить» (пустой ответ, без падений), форматирование тысяч и
// дробной части, копирование без разделителей тысяч.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/calc/calculator.dart';

void main() {
  group('приоритеты и скобки', () {
    test('сложение и умножение', () {
      expect(evaluateCalcExpression('2+2'), 4);
      expect(evaluateCalcExpression('2+3*4'), 14);
      expect(evaluateCalcExpression('(2+3)*4'), 20);
      expect(evaluateCalcExpression('2 * (3 + 4) / 7'), 2);
    });

    test('степень правоассоциативна и выше унарного минуса', () {
      expect(evaluateCalcExpression('2^3^2'), 512);
      expect(evaluateCalcExpression('-2^2'), -4);
      expect(evaluateCalcExpression('2^-3'), closeTo(0.125, 1e-12));
      expect(evaluateCalcExpression('(1+1)^10'), 1024);
    });

    test('дробная часть — точка или запятая, пробелы игнорируются', () {
      expect(evaluateCalcExpression('0,1+0,2'), closeTo(0.3, 1e-12));
      expect(evaluateCalcExpression(' 1.5 * 2 '), 3);
    });
  });

  group('нельзя вычислить — пустой ответ', () {
    const bad = [
      '',
      '   ',
      '2+',
      '(1+2',
      '2**3',
      'abc',
      '2 3',
      '1/0',
      '0/0',
      '2..3',
      ')',
    ];
    for (final source in bad) {
      test('«$source»', () {
        expect(evaluateCalcExpression(source), isNull);
        expect(calcDisplayAnswer(source), '');
        expect(calcClipboardAnswer(source), '');
      });
    }

    test('переполнение степени', () {
      expect(evaluateCalcExpression('10^400'), isNull);
      expect(calcDisplayAnswer('10^400'), '');
    });

    test('длинная строка и глубокая вложенность не зависают', () {
      final long = '1' * (calcMaxExpressionLength + 1);
      expect(evaluateCalcExpression(long), isNull);

      final deep =
          '${'(' * (calcMaxDepth + 1)}1${')' * (calcMaxDepth + 1)}';
      expect(evaluateCalcExpression(deep), isNull);
    });
  });

  group('вывод', () {
    test('целое — без дробной части', () {
      expect(calcDisplayAnswer('4/2'), '2');
    });

    test('дробная часть — запятая', () {
      expect(calcDisplayAnswer('10/4'), '2,5');
      expect(calcDisplayAnswer('1/3'), '0,3333333333');
    });

    test('тысячи — пробелом, знак остаётся перед числом', () {
      expect(calcDisplayAnswer('1234567'), '1 234 567');
      expect(calcDisplayAnswer('-1234567'), '-1 234 567');
      expect(calcDisplayAnswer('1000*1000'), '1 000 000');
    });

    test('в буфер обмена — без разделителей тысяч', () {
      expect(calcClipboardAnswer('1234567.5'), '1234567,5');
      expect(calcClipboardAnswer('-1234567'), '-1234567');
    });

    test('погрешность double не показывается', () {
      expect(calcDisplayAnswer('0,1+0,2'), '0,3');
    });

    test('ноль и отрицательный ноль', () {
      expect(formatCalcNumber(0), '0');
      expect(formatCalcNumber(-0.0), '0');
      expect(calcDisplayAnswer('0-0'), '0');
      expect(calcDisplayAnswer('0*5'), '0');
    });

    test('очень большое число — экспонента без разделителей', () {
      final text = calcDisplayAnswer('2^100');
      expect(text, isNotEmpty);
      expect(text, contains('e'));
      expect(text, isNot(contains(' ')));
    });
  });
}
