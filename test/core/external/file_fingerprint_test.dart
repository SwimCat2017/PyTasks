// Отпечаток файла: чистая функция, диска нет. Векторы SHA-256 («hello»,
// пустая строка) — общеизвестные значения: проверка против настоящих
// чисел, а не против самого пакета crypto.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/external/file_fingerprint.dart';

void main() {
  const helloSha = '2cf24dba5fb0a30e26e83b2ac5b9e29e'
      '1b161e5c1fa7425e73043362938b9824';
  const emptySha = 'e3b0c44298fc1c149afbf4c8996fb924'
      '27ae41e4649b934ca495991b7852b855';

  test('вектор «hello»: малый файл хэшируется целиком', () {
    final fp = FileFingerprint.fromHead(size: 5, head: 'hello'.codeUnits);
    expect(fp.key, '5:$helloSha');
  });

  test('пустой файл: вектор пустой строки', () {
    final fp = FileFingerprint.fromHead(size: 0, head: const []);
    expect(fp.key, '0:$emptySha');
  });

  test('за головой (64 КБ) содержимое не видно', () {
    final base = List<int>.filled(70000, 1);
    final afterHead = List<int>.filled(70000, 1)..[66000] = 9;
    final insideHead = List<int>.filled(70000, 1)..[100] = 9;

    final baseKey = FileFingerprint.fromHead(size: 70000, head: base).key;
    // Изменилось ПОСЛЕ первых 64 КБ — отпечаток тот же.
    expect(
      FileFingerprint.fromHead(size: 70000, head: afterHead).key,
      baseKey,
    );
    // Изменилось ВНУТРИ головы — другой.
    expect(
      FileFingerprint.fromHead(size: 70000, head: insideHead).key,
      isNot(baseKey),
    );
  });

  test('голова длиннее порога — отрезается', () {
    final whole = List<int>.filled(70000, 3);
    final cut = whole.sublist(0, FileFingerprint.headBytes);
    expect(
      FileFingerprint.fromHead(size: 70000, head: whole).key,
      FileFingerprint.fromHead(size: 70000, head: cut).key,
    );
  });

  test('размер участвует в ключе', () {
    // Ситуация синтетическая: на диске голова читается по размеру, и
    // «размер 6 при голове в 5 байт» не бывает. Тест фиксирует ФОРМАТ
    // ключа: размер — его часть.
    final a = FileFingerprint.fromHead(size: 5, head: 'hello'.codeUnits);
    final b = FileFingerprint.fromHead(size: 6, head: 'hello'.codeUnits);
    expect(a.key, isNot(b.key));
  });

  test('равенство: одинаковые данные — одно значение', () {
    final a = FileFingerprint.fromHead(size: 5, head: 'hello'.codeUnits);
    final b = FileFingerprint.fromHead(size: 5, head: 'hello'.codeUnits);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a.toString(), a.key);
  });
}