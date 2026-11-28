// Шлюз к внешним папкам. Фейк — без диска: сортировка, недоступность,
// отпечаток из памяти. Настоящая реализация — группа «санити» во
// временном каталоге машины: тонкая обёртка dart:io заслужила одну
// живую проверку. Это ОБЫЧНЫЕ test (не testWidgets): настоящий
// асинхронный ввод-вывод в ускоренном времени виджет-тестов виснет.

import 'dart:io' show Directory, File;

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:py_tasks2/core/external/external_gateway.dart';

void main() {
  group('Фейк (без диска)', () {
    test('сортировка: папки впереди, по алфавиту без регистра', () async {
      final gw = FakeFolderGateway(folders: {
        '/root': [
          ExternalEntry(
            name: 'b.txt',
            isFolder: false,
            size: 1,
            modified: DateTime(2025, 1, 1),
          ),
          ExternalEntry(
            name: 'Z',
            isFolder: true,
            size: 0,
            modified: DateTime(2025, 1, 1),
          ),
          ExternalEntry(
            name: 'a.txt',
            isFolder: false,
            size: 1,
            modified: DateTime(2025, 1, 1),
          ),
          ExternalEntry(
            name: 'B',
            isFolder: true,
            size: 0,
            modified: DateTime(2025, 1, 1),
          ),
        ],
      });

      final list = await gw.listDirectory('/root');
      expect(list!.map((e) => e.name), ['B', 'Z', 'a.txt', 'b.txt']);
      expect(list.take(2).map((e) => e.isFolder), everyElement(true));
      expect(list.skip(2).map((e) => e.isFolder), everyElement(false));
    });

    test('чужая папка: список null, корень недоступен', () async {
      final gw = FakeFolderGateway(folders: {'/root': []});
      expect(await gw.listDirectory('/nope'), isNull);
      expect(await gw.rootAvailable('/nope'), isFalse);
    });

    test('свой корень доступен; пустая папка — пустой список, не null',
        () async {
      final gw = FakeFolderGateway(folders: {'/root': []});
      expect(await gw.rootAvailable('/root'), isTrue);
      expect(await gw.listDirectory('/root'), isEmpty);
    });

    test('отпечаток из памяти: «hello» целиком', () async {
      const helloSha = '2cf24dba5fb0a30e26e83b2ac5b9e29e'
          '1b161e5c1fa7425e73043362938b9824';
      final gw = FakeFolderGateway(
        files: {'/f/hello.txt': 'hello'.codeUnits},
      );
      final fp = await gw.fingerprintOf('/f/hello.txt');
      expect(fp!.key, '5:$helloSha');
    });

    test('файла нет — отпечаток null', () async {
      final gw = FakeFolderGateway(files: {});
      expect(await gw.fingerprintOf('/f/ghost.txt'), isNull);
    });
  });

  group('IoFolderGateway, санити на настоящем диске', () {
    late Directory dir;
    final gw = const IoFolderGateway();

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('external_gw');
    });

    tearDown(() async {
      // Временный каталог в системной папке машины, где идут тесты;
      // прибираем за собой.
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    });

    test('список настоящего каталога и отпечаток настоящего файла',
        () async {
      await Directory(p.join(dir.path, 'B')).create();
      await Directory(p.join(dir.path, 'a')).create();
      await File(p.join(dir.path, 'b.txt')).writeAsString('hello');
      await File(p.join(dir.path, 'Z.txt')).writeAsString('длиннее');

      expect(await gw.rootAvailable(dir.path), isTrue);
      final list = await gw.listDirectory(dir.path);
      expect(list!.map((e) => e.name), ['a', 'B', 'b.txt', 'Z.txt']);
      expect(list[0].isFolder, isTrue);
      expect(list[3].isFolder, isFalse);
      expect(list[2].size, 5); // «hello» — 5 байт

      const helloSha = '2cf24dba5fb0a30e26e83b2ac5b9e29e'
          '1b161e5c1fa7425e73043362938b9824';
      final fp = await gw.fingerprintOf(p.join(dir.path, 'b.txt'));
      expect(fp!.key, '5:$helloSha');
    });

    test('изменение за головой отпечаток не меняет, в голове — меняет',
        () async {
      final base = List<int>.filled(70000, 9);
      final afterHead = List<int>.filled(70000, 9)..[69999] = 1;
      final insideHead = List<int>.filled(70000, 9)..[100] = 1;
      await File(p.join(dir.path, 'base.bin')).writeAsBytes(base);
      await File(p.join(dir.path, 'after.bin')).writeAsBytes(afterHead);
      await File(p.join(dir.path, 'inside.bin')).writeAsBytes(insideHead);

      final baseKey =
          (await gw.fingerprintOf(p.join(dir.path, 'base.bin')))!.key;
      expect(
        (await gw.fingerprintOf(p.join(dir.path, 'after.bin')))!.key,
        baseKey,
      );
      expect(
        (await gw.fingerprintOf(p.join(dir.path, 'inside.bin')))!.key,
        isNot(baseKey),
      );
    });

    test('несуществующие пути — «недоступно», без исключений', () async {
      final ghost = p.join(Directory.systemTemp.path, 'gw_no_such_dir');
      expect(await gw.rootAvailable(ghost), isFalse);
      expect(await gw.listDirectory(ghost), isNull);
      expect(await gw.fingerprintOf(p.join(ghost, 'x.txt')), isNull);
    });
  });
}