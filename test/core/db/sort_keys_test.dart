// Проверки строковых ключей порядка: базовые случаи и «стресс» —
// 200 случайных вставок подряд с проверкой порядка и уникальности.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/sort_keys.dart';

void main() {
  group('Базовые ключи', () {
    test('первый ключ — середина алфавита', () {
      expect(firstSortKey(), 'V');
      expect(sortKeyBetween(null, null), 'V');
    });

    test('вставка в конец увеличивает последнюю цифру', () {
      expect(sortKeyBetween('V', null), 'W');
      expect(sortKeyBetween('W', null), 'X');
    });

    test('после максимальной цифры ключ удлиняется', () {
      expect(sortKeyBetween('z', null), 'zV');
    });

    test('вставка в начало даёт ключ меньше первого', () {
      expect(sortKeyBetween(null, 'V'), 'F'); // середина нижней половины
    });

    test('соседние «V» и «W» дают «VV»', () {
      expect(sortKeyBetween('V', 'W'), 'VV');
    });

    test('соседние «W» и «X» дают «WV»', () {
      expect(sortKeyBetween('W', 'X'), 'WV');
    });

    test('между «V» и «X» есть средняя цифра «W»', () {
      expect(sortKeyBetween('V', 'X'), 'W');
    });
  });

  group('Стресс: случайные вставки', () {
    test('200 вставок в случайные места: порядок, уникальность, длина',
        () {
      final rnd = Random(42); // фиксированное зерно — тест повторяем
      var keys = <String>[firstSortKey()];

      for (var i = 0; i < 200; i++) {
        final pos = rnd.nextInt(keys.length + 1);
        final lower = pos == 0 ? null : keys[pos - 1];
        final upper = pos == keys.length ? null : keys[pos];
        keys.insert(pos, sortKeyBetween(lower, upper));
      }

      // Ключи строго возрастают — каждый следующий больше предыдущего.
      for (var i = 1; i < keys.length; i++) {
        expect(keys[i - 1].compareTo(keys[i]), lessThan(0),
            reason: 'позиция $i: "${keys[i - 1]}" и "${keys[i]}"');
      }
      // Все ключи разные.
      expect(keys.toSet().length, keys.length);
      // Ни один не кончается на '0' и не разбухает.
      for (final k in keys) {
        expect(k.endsWith('0'), isFalse, reason: 'ключ "$k" кончается на 0');
        expect(k.length, lessThan(25), reason: 'ключ "$k" слишком длинный');
      }
    });

    test('границы в неправильном порядке — ошибка', () {
      expect(() => sortKeyBetween('W', 'V'), throwsArgumentError);
    });
  });
}