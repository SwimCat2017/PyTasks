// Проверки алиасов внешних папок: имя, создание, путь, удаление.
// Репозиторий гоняется напрямую поверх базы в памяти — провайдеров
// и AppState в этом шаге нет: он автономный.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/folder_alias_repository.dart';

void main() {
  late AppDatabase db;
  late FolderAliasRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = FolderAliasRepository(db);
    addTearDown(db.close);
  });

  test('создание и список: по алфавиту, включён по умолчанию', () async {
    await repo.create('project');
    await repo.create('books');

    final list = await repo.list();
    expect(list.map((a) => a.name), ['books', 'project']);
    expect(list.first.isEnabled, true); // задел: включён по умолчанию
  });

  test('имя: что можно и что нельзя', () {
    expect(FolderAliasRepository.isValidName(''), isFalse);
    expect(FolderAliasRepository.isValidName('my books'), isFalse);
    expect(FolderAliasRepository.isValidName('a/b'), isFalse);
    expect(FolderAliasRepository.isValidName('a\\b'), isFalse);
    expect(FolderAliasRepository.isValidName('my.books'), isFalse);
    expect(FolderAliasRepository.isValidName('books'), isTrue);
    expect(FolderAliasRepository.isValidName('книги_2026'), isTrue);
    expect(FolderAliasRepository.isValidName('pro-ject'), isTrue);
  });

  test('плохое имя — исключение, алиас не создаётся', () async {
    expect(() => repo.create('my books'), throwsArgumentError);
    expect(await repo.list(), isEmpty);
  });

  test('уникальность имени без учёта регистра', () async {
    await repo.create('project');
    expect(() => repo.create('Project'), throwsArgumentError);
    expect(await repo.list(), hasLength(1));
  });

  test('путь: не выбран → записан → заменён', () async {
    await repo.create('project');

    expect(await repo.pathOf('project'), isNull);

    await repo.setPath('project', 'C:\\Projects\\PY2608Tasks');
    expect(await repo.pathOf('project'), 'C:\\Projects\\PY2608Tasks');

    await repo.setPath('project', 'D:\\Other');
    expect(await repo.pathOf('project'), 'D:\\Other');
  });

  test('путь читается без учёта регистра имени', () async {
    await repo.create('project');
    await repo.setPath('project', 'C:\\Projects');
    expect(await repo.pathOf('Project'), 'C:\\Projects');
  });

  test('пустой путь = «не выбран»: ключ убирается', () async {
    await repo.create('project');
    await repo.setPath('project', 'C:\\Projects');
    await repo.setPath('project', '   ');
    expect(await repo.pathOf('project'), isNull);
  });

  test('путь несуществующему алиасу не пишется', () async {
    expect(() => repo.setPath('ghost', 'C:\\Nowhere'), throwsArgumentError);
    expect(await repo.pathOf('ghost'), isNull);
  });

  test('путь живёт в settings рядом с прочими ключами', () async {
    await repo.create('project');
    await repo.setPath('project', 'C:\\Projects');

    final rows = await db.select(db.settings).get();
    final keys = rows.map((r) => r.key).toSet();
    // device_id пишет сама база при открытии; наш ключ — рядом с ним.
    expect(keys, containsAll(['device_id', 'alias.path.project']));
  });

  test('удаление алиаса уносит и путь', () async {
    await repo.create('project');
    await repo.setPath('project', 'C:\\Projects');

    await repo.delete('project');

    expect(await repo.list(), isEmpty);
    expect(await repo.pathOf('project'), isNull);
  });

  test('пересоздание после удаления: путь снова не выбран', () async {
    await repo.create('project');
    await repo.setPath('project', 'C:\\Projects');
    await repo.delete('project');

    await repo.create('project');

    expect(await repo.list(), hasLength(1));
    expect(await repo.pathOf('project'), isNull);
  });

  test('watchAll: список обновляется сам', () async {
    expect(await repo.watchAll().first, isEmpty);

    await repo.create('books');
    final afterCreate = await repo.watchAll().first;
    expect(afterCreate.map((a) => a.name), ['books']);

    await repo.delete('books');
    expect(await repo.watchAll().first, isEmpty);
  });
}