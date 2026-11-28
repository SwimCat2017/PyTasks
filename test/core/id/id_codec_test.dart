// Проверки для id_codec.dart.
//
// Как читать этот файл:
//   group('название', ...) — папка проверок на одну тему;
//   test('название', ...)  — одна конкретная проверка;
//   expect(что получилось, что должно быть) — само сравнение.
//
// Запуск: в терминале проекта выполнить `flutter test`.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/id/id_codec.dart';

void main() {
  group('Создание новых номеров', () {
    test('новый номер — это всегда ровно 16 байт', () {
      final bytes = newIdBytes();
      expect(bytes.length, 16);
    });

    test('в номере стоит пометка «версия 7»', () {
      final bytes = newIdBytes();
      // По стандарту UUID версия спрятана в старших 4 битах байта №6
      // (нумерация с нуля). Сдвиг «>> 4» как раз их и достаёт.
      expect(bytes[6] >> 4, 7);
    });

    test('номера, созданные позже, больше по значению', () async {
      final first = newIdBytes();
      // Немного ждём, чтобы время создания точно отличалось.
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final second = newIdBytes();
      // Сравниваем байты как слова в словаре: первый непохожий байт
      // решает всё. Свойство «позже = больше» — главное преимущество v7.
      expect(compareBytes(first, second), lessThan(0));
    });
  });

  group('Перевод «строка ↔ байты» без потерь', () {
    test('строка → 16 байт → та же строка', () {
      const source = '01937a52-7e2b-7cc3-9f2a-3d1b8c04a9ee';
      final bytes = uuidToBytes(source);
      expect(bytesToUuid(bytes), source);
    });
  });

  group('Base32 — имена для файлов', () {
    // Алфавит продублирован здесь специально: проверка не должна
    // зависеть от внутренних деталей проверяемого кода.
    const allowed = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

    test('имя состоит из 26 разрешённых символов', () {
      final name = newIdBase32();
      expect(name.length, 26);
      for (final ch in name.split('')) {
        expect(allowed.contains(ch), isTrue,
            reason: 'символ "$ch" не входит в алфавит base32');
      }
    });

    test('байты → base32 → байты без потерь', () {
      final bytes = newIdBytes();
      final name = bytesToBase32(bytes);
      expect(base32ToBytes(name), bytes);
    });

    test('маленькие буквы тоже принимаются', () {
      final bytes = newIdBytes();
      final lower = bytesToBase32(bytes).toLowerCase();
      expect(base32ToBytes(lower), bytes);
    });
  });

  group('Защита от ерунды на входе', () {
    test('короткая строка даёт понятную ошибку, а не молчаливую порчу', () {
      expect(() => uuidToBytes('123'), throwsFormatException);
    });
  });
}

/// Сравнение двух номеров «как слов в словаре»: первый отличающийся байт
/// решает. Возвращаем -1 (a меньше), 1 (a больше) или 0 (равны).
int compareBytes(Uint8List a, Uint8List b) {
  for (var i = 0; i < a.length && i < b.length; i++) {
    if (a[i] != b[i]) return a[i] < b[i] ? -1 : 1;
  }
  return 0;
}