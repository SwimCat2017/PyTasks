// Проверки «деревянной» части репозитория: перемещения (включая защиту
// от закольцовки и ребаланс ключей), мягкое удаление поддерева
// и восстановление.

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/note_repository.dart';
import 'package:py_tasks2/core/id/id_codec.dart';

void main() {
  late AppDatabase db;
  late NoteRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = NoteRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  /// Помощник: заголовки детей родителя — по порядку.
  Future<List<String>> titlesOf(int? parentId) async {
    final kids = await repo.childrenOf(parentId);
    return kids.map((n) => n.title).toList();
  }

  group('Перемещение', () {
    test('заметка переезжает в папку между соседями, ключ — средний', () async {
      final folder = await repo.createNote(title: 'Папка');
      await repo.createNote(parentId: folder.id, title: 'A'); // ключ 'V'
      await repo.createNote(parentId: folder.id, title: 'B'); // ключ 'W'
      final note = await repo.createNote(title: 'Ноут'); // пока в корне

      await repo.moveNote(note.uuid, newParentId: folder.id, position: 1);

      expect(await titlesOf(folder.id), ['A', 'Ноут', 'B']);
      expect(await titlesOf(null), isNot(contains('Ноут')));

      final moved = await repo.findByUuid(note.uuid);
      expect(moved!.parentId, folder.id);
      // Между 'V' и 'W' средней цифры нет — ключ удлиняется до 'VV'.
      expect(moved.sortKey, 'VV');
      expect(moved.version, 2); // перемещение — тоже изменение

      // В дневнике: было (корень) → стало (в папке).
      final ops = await db.select(db.opJournal).get();
      expect(ops.last.opType, OpTypes.move);
      final payload = jsonDecode(ops.last.payload) as Map<String, dynamic>;
      expect(payload['before']['parentUuid'], isNull);
      expect(payload['after']['parentUuid'], bytesToUuid(folder.uuid));
    });

    test('нельзя переместить заметку в саму себя', () async {
      final note = await repo.createNote(title: 'Я');
      expect(
        () => repo.moveNote(note.uuid, newParentId: note.id),
        throwsArgumentError,
      );
    });

    test('нельзя переместить папку в её собственного потомка', () async {
      final folder = await repo.createNote(title: 'Папка');
      final child = await repo.createNote(parentId: folder.id, title: 'Внутри');
      final grand = await repo.createNote(
        parentId: child.id,
        title: 'Ещё глубже',
      );

      // Все три попытки закольцевать дерево обязаны провалиться.
      expect(
        () => repo.moveNote(folder.uuid, newParentId: child.id),
        throwsArgumentError,
      );
      expect(
        () => repo.moveNote(folder.uuid, newParentId: grand.id),
        throwsArgumentError,
      );
      // И дерево не пострадало: папка по-прежнему в корне.
      expect(await titlesOf(null), ['Папка']);
    });

    test('перемещение к несуществующему родителю — ошибка', () async {
      final note = await repo.createNote(title: 'X');
      expect(
        () => repo.moveNote(note.uuid, newParentId: 9999),
        throwsArgumentError,
      );
    });

    test('перемещение на то же место — не действие', () async {
      await repo.createNote(title: 'A');
      final b = await repo.createNote(title: 'B');

      // B и так стоит на позиции 1 — просим то же самое.
      await repo.moveNote(b.uuid, newParentId: null, position: 1);

      final ops = await db.select(db.opJournal).get();
      expect(ops.length, 2); // только два создания — дневник не вырос

      final unchanged = await repo.findByUuid(b.uuid);
      expect(unchanged!.version, 1);
    });

    test('много вставок на одно и то же место не ломают порядок', () async {
      await repo.createNote(title: 'Край');
      for (var i = 1; i <= 50; i++) {
        final n = await repo.createNote(title: 'x$i');
        await repo.moveNote(n.uuid, newParentId: null, position: 0);
      }

      final kids = await repo.childrenOf(null);
      expect(kids.length, 51);
      expect(kids.first.title, 'x50'); // последняя вставленная — первая
      expect(kids.last.title, 'Край');
      // У строк «зазор не кончается»: ключи уникальны и не разбухают.
      final keys = kids.map((n) => n.sortKey).toList();
      expect(keys.toSet().length, keys.length);
      expect(keys.every((k) => k.length < 25), isTrue);
    });

    test('много вставок «между» двумя соседями не ломают порядок', () async {
      await repo.createNote(title: 'A');
      await repo.createNote(title: 'B');
      await repo.createNote(title: 'C');
      for (var i = 1; i <= 50; i++) {
        final n = await repo.createNote(title: 'x$i');
        await repo.moveNote(n.uuid, newParentId: null, position: 1);
      }

      final kids = await repo.childrenOf(null);
      expect(kids.first.title, 'A');
      expect(kids[kids.length - 2].title, 'B');
      expect(kids.last.title, 'C');
      final keys = kids.map((n) => n.sortKey).toList();
      expect(keys.toSet().length, keys.length);
      expect(keys.every((k) => k.length < 25), isTrue);
    });
  });

  group('Удаление и восстановление', () {
    test('удаление прячет всё поддерево; в дневнике — список жертв', () async {
      final folder = await repo.createNote(title: 'Папка');
      final a = await repo.createNote(parentId: folder.id, title: 'A');
      final g = await repo.createNote(parentId: a.id, title: 'G'); // внук
      final other = await repo.createNote(title: 'Соседняя');

      await repo.deleteNote(folder.uuid);

      expect(await titlesOf(null), ['Соседняя']); // папка исчезла из корня
      expect((await repo.findByUuid(folder.uuid))!.deletedAt, isNotNull);
      expect((await repo.findByUuid(a.uuid))!.deletedAt, isNotNull);
      expect(
        (await repo.findByUuid(g.uuid))!.deletedAt,
        isNotNull,
      ); // внук тоже
      expect((await repo.findByUuid(other.uuid))!.deletedAt, isNull);

      final ops = await db.select(db.opJournal).get();
      expect(ops.last.opType, OpTypes.delete);
      final payload = jsonDecode(ops.last.payload) as Map<String, dynamic>;
      // Жертвы перечислены сверху вниз: папка, ребёнок, внук.
      expect(payload['uuids'], [
        bytesToUuid(folder.uuid),
        bytesToUuid(a.uuid),
        bytesToUuid(g.uuid),
      ]);
    });

    test('удалённое нельзя удалить повторно', () async {
      final n = await repo.createNote(title: 'X');
      await repo.deleteNote(n.uuid);
      expect(() => repo.deleteNote(n.uuid), throwsStateError);
    });

    test('восстановление возвращает заметку; дети — по отдельности', () async {
      final folder = await repo.createNote(title: 'Папка');
      final a = await repo.createNote(parentId: folder.id, title: 'A');

      await repo.deleteNote(folder.uuid); // удалены и папка, и A
      await repo.restoreNote(folder.uuid);

      // Папка вернулась, но её ребёнок всё ещё удалён.
      expect(await titlesOf(null), ['Папка']);
      expect((await repo.findByUuid(a.uuid))!.deletedAt, isNotNull);

      await repo.restoreNote(a.uuid);
      expect((await repo.findByUuid(a.uuid))!.deletedAt, isNull);
      expect(await titlesOf(folder.id), ['A']);
    });

    test('восстановить ребёнка при удалённом родителе нельзя', () async {
      final folder = await repo.createNote(title: 'Папка');
      final a = await repo.createNote(parentId: folder.id, title: 'A');

      await repo.deleteNote(folder.uuid);

      expect(() => repo.restoreNote(a.uuid), throwsStateError);
    });

    test('одиночное удаление затрагивает только саму заметку', () async {
      final folder = await repo.createNote(title: 'Папка');
      await repo.createNote(parentId: folder.id, title: 'A');

      await repo.deleteNote(folder.uuid, withSubtree: false);

      expect((await repo.findByUuid(folder.uuid))!.deletedAt, isNotNull);
      // Ребёнок жив: удалили только папку.
      expect(
        (await repo.findByUuid((await repo.childrenOf(folder.id)).single.uuid))!
            .deletedAt,
        isNull,
      );

      final ops = await db.select(db.opJournal).get();
      final payload = jsonDecode(ops.last.payload) as Map<String, dynamic>;
      expect(payload['uuids'].length, 1);
    });
  });
}
