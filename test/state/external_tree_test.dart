// Проверки сеансового движка виртуального дерева: пути алиасов с
// кэшем и сбросом, ленивые листинги, неудачи и повторы,
// принудительное перечитывание (refresh), развернутость. Шлюз — фейк в
// обёртке со счётчиком: видно, ходили ли «на диск» или из кэша.

import 'dart:typed_data' show Uint8List;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:py_tasks2/core/db/app_database.dart' show AppDatabase;
import 'package:py_tasks2/core/db/folder_alias_repository.dart'
    show FolderAliasRepository;
import 'package:py_tasks2/core/external/external_gateway.dart';
import 'package:py_tasks2/core/external/file_fingerprint.dart'
    show FileFingerprint;
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/state/external_tree.dart';

/// Шлюз-обёртка со счётчиком листингов.
class _CountingGateway implements ExternalFolderGateway {
  _CountingGateway(this.inner);

  final ExternalFolderGateway inner;
  int listCalls = 0;

  @override
  Future<bool> rootAvailable(String path) => inner.rootAvailable(path);

  @override
  Future<List<ExternalEntry>?> listDirectory(String path) async {
    listCalls++;
    return inner.listDirectory(path);
  }

  @override
  Future<FileFingerprint?> fingerprintOf(String path) =>
      inner.fingerprintOf(path);

  @override
  Future<Uint8List?> readBytes(String path, int limit) =>
      inner.readBytes(path, limit);

  @override
  Future<String?> readText(String path) => inner.readText(path);
}

void main() {
  late AppDatabase db;
  late FolderAliasRepository aliases;
  late FakeFolderGateway fake;
  late _CountingGateway gateway;
  late ProviderContainer container;
  late ExternalTree tree;

  ExternalEntry folder(String name) => ExternalEntry(
        name: name,
        isFolder: true,
        size: 0,
        modified: DateTime(2026, 1, 1),
      );
  ExternalEntry file(String name) => ExternalEntry(
        name: name,
        isFolder: false,
        size: 5,
        modified: DateTime(2026, 1, 1),
      );

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    aliases = FolderAliasRepository(db);
    fake = FakeFolderGateway(folders: {});
    gateway = _CountingGateway(fake);
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        externalGatewayProvider.overrideWithValue(gateway),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(db.close);
    addTearDown(() =>
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);
    tree = container.read(externalTreeProvider.notifier);
  });

  group('пути алиасов', () {
    test('resolveRoot: корень, подпапка, чужой алиас', () async {
      await aliases.create('project');
      await aliases.setPath('project', r'C:\Books');

      expect(await tree.resolveRoot('project'), r'C:\Books');
      expect(await tree.resolveRoot('project/docs/2026'),
          p.joinAll([r'C:\Books', 'docs', '2026']));
      expect(await tree.resolveRoot('ghost'), isNull);
    });

    test('алиас есть, путь не выбран — null', () async {
      await aliases.create('project');
      expect(await tree.resolveRoot('project'), isNull);
    });

    test('параллельные вызовы ждут один запрос (старт программы)',
        () async {
      // Строки списка стартуют одновременно; раньше второй вызов
      // возвращался с пустым кэшем — превью не появлялось до
      // пересоздания строки (баг «видно только после редактора»).
      await aliases.create('project');
      await aliases.setPath('project', r'C:\B');

      final results = await Future.wait([
        tree.resolveRoot('project'),
        tree.resolveRoot('project'),
        tree.resolveRoot('project'),
      ]);
      expect(results, [r'C:\B', r'C:\B', r'C:\B']);
    });

    test('пути читаются один раз, дальше — кэш', () async {
      await aliases.create('project');
      await aliases.setPath('project', r'C:\B');
      await tree.resolveRoot('project');

      // Смена пути МИМО кэша (напрямую в базе) — кэш держит старое.
      await aliases.setPath('project', r'C:\New');
      expect(await tree.resolveRoot('project'), r'C:\B');
    });

    test('invalidateAliases: сброс и перечитывание', () async {
      await aliases.create('project');
      await aliases.setPath('project', r'C:\B');
      await tree.resolveRoot('project');

      await aliases.setPath('project', r'C:\New');
      tree.invalidateAliases();
      expect(await tree.resolveRoot('project'), r'C:\New');
    });
  });

  group('листинги', () {
    test('ensure грузит один раз, второй — из кэша', () async {
      fake.folders[r'C:\B'] = [folder('docs'), file('a.txt')];

      await tree.ensure(r'C:\B');
      expect(
        tree.state.listings[r'C:\B']!.map((e) => e.name),
        ['docs', 'a.txt'],
      );
      final calls = gateway.listCalls;

      await tree.ensure(r'C:\B');
      expect(gateway.listCalls, calls);
    });

    test('недоступная папка — в failed, авто-повтора нет', () async {
      await tree.ensure(r'C:\nowhere');
      expect(tree.state.failed, contains(r'C:\nowhere'));
      final calls = gateway.listCalls;

      await tree.ensure(r'C:\nowhere');
      expect(gateway.listCalls, calls);
    });

    test('retry — осознанный повтор', () async {
      await tree.ensure(r'C:\B'); // в фейке ещё пусто — неудача
      expect(tree.state.failed, contains(r'C:\B'));

      fake.folders[r'C:\B'] = [folder('docs')];
      await tree.retry(r'C:\B');
      expect(tree.state.listings.containsKey(r'C:\B'), isTrue);
      expect(tree.state.failed, isNot(contains(r'C:\B')));
    });

    test('refresh перечитывает листинг: имена с диска, а не из кэша',
        () async {
      fake.folders[r'C:\B'] = [file('old.txt')];
      await tree.ensure(r'C:\B');
      expect(tree.state.listings[r'C:\B']!.map((e) => e.name), ['old.txt']);
      final calls = gateway.listCalls;

      // Внешняя программа переименовала файл — кэш сеанса устарел.
      fake.folders[r'C:\B'] = [file('new.txt')];
      await tree.refresh(r'C:\B');

      expect(gateway.listCalls, calls + 1);
      expect(tree.state.listings[r'C:\B']!.map((e) => e.name), ['new.txt']);
    });

    test('refresh снимает прежнюю неудачу', () async {
      await tree.ensure(r'C:\B'); // в фейке пусто — неудача
      expect(tree.state.failed, contains(r'C:\B'));

      fake.folders[r'C:\B'] = [folder('docs')];
      await tree.refresh(r'C:\B');

      expect(tree.state.failed, isNot(contains(r'C:\B')));
      expect(tree.state.listings[r'C:\B']!.map((e) => e.name), ['docs']);
    });

    test('refresh пропавшей папки убирает устаревший листинг', () async {
      fake.folders[r'C:\B'] = [file('a.txt')];
      await tree.ensure(r'C:\B');

      fake.folders.remove(r'C:\B');
      await tree.refresh(r'C:\B');

      // Имена исчезнувшей папки не показываем как живые.
      expect(tree.state.listings.containsKey(r'C:\B'), isFalse);
      expect(tree.state.failed, contains(r'C:\B'));
    });
  });

  group('развернутость', () {
    test('toggle: развернуть грузит, свернуть кэш не теряет', () async {
      fake.folders[r'C:\B'] = [folder('docs')];

      await tree.toggle(r'C:\B');
      expect(tree.state.expanded, contains(r'C:\B'));
      expect(tree.state.listings.containsKey(r'C:\B'), isTrue);

      await tree.toggle(r'C:\B');
      expect(tree.state.expanded, isNot(contains(r'C:\B')));
      expect(tree.state.listings.containsKey(r'C:\B'), isTrue);
    });

    test('разворачивание неудавшейся папки перечитывает её', () async {
      await tree.ensure(r'C:\B'); // неудача
      fake.folders[r'C:\B'] = [folder('docs')];

      await tree.toggle(r'C:\B');
      expect(tree.state.listings.containsKey(r'C:\B'), isTrue);
      expect(tree.state.failed, isNot(contains(r'C:\B')));
    });
  });
}