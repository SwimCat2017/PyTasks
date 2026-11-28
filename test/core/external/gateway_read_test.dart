// Проверки чтения файла шлюзом: IoFolderGateway — по настоящему
// временному файлу, FakeFolderGateway — по памяти. Читаем «первые N
// байтов» — ровно то, что нужно просмотрщику.

import 'dart:convert' show utf8;
import 'dart:io' show Directory, File;
import 'dart:typed_data' show Uint8List;

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:py_tasks2/core/external/external_gateway.dart';

void main() {
  group('IoFolderGateway.readBytes', () {
    late Directory tmp;
    late IoFolderGateway gateway;

    setUp(() async {
      gateway = const IoFolderGateway();
      tmp = await Directory.systemTemp.createTemp('gateway_read_io');
    });

    tearDown(() async {
      await tmp.delete(recursive: true);
    });

    Future<File> write(String name, String content) async {
      final f = File(p.join(tmp.path, name));
      await f.writeAsString(content);
      return f;
    }

    test('читает маленький файл целиком', () async {
      final f = await write('a.txt', 'привет');
      expect(await gateway.readBytes(f.path, 100), utf8.encode('привет'));
    });

    test('режет по пределу', () async {
      final f = await write('b.txt', '12345678');
      expect(await gateway.readBytes(f.path, 3), utf8.encode('123'));
    });

    test('предел 0 — пусто, не ошибка', () async {
      final f = await write('c.txt', 'abc');
      expect(await gateway.readBytes(f.path, 0), isEmpty);
    });

    test('нет файла — null', () async {
      expect(
        await gateway.readBytes(p.join(tmp.path, 'nope.txt'), 10),
        isNull,
      );
    });

    test('папка — null', () async {
      expect(await gateway.readBytes(tmp.path, 10), isNull);
    });
  });

  group('FakeFolderGateway.readBytes', () {
    test('из памяти, режет по пределу', () async {
      final g = FakeFolderGateway(files: {'x/a.txt': utf8.encode('12345678')});
      expect(await g.readBytes('x/a.txt', 100), utf8.encode('12345678'));
      expect(await g.readBytes('x/a.txt', 3), utf8.encode('123'));
      expect(await g.readBytes('x/a.txt', 0), Uint8List(0));
    });

    test('нет файла — null', () async {
      final g = FakeFolderGateway(files: const {});
      expect(await g.readBytes('x/ghost.txt', 10), isNull);
    });
  });
}