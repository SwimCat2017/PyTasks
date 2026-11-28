// Проверки репозитория: создание, порядок детей, правка текста
// и честность дневника — каждое действие оставляет правильный след.

import 'dart:convert';
import 'dart:typed_data';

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

  group('Создание заметок', () {
    test('новая заметка получает ключ 1 и полную запись в дневнике', () async {
      final note = await repo.createNote(title: 'Первая', content: 'тело');

      expect(note.title, 'Первая');
      expect(note.parentId, isNull);
      expect(note.sortKey, 'V'); // первый ключ — середина алфавита
      expect(note.version, 1);

      final ops = await db.select(db.opJournal).get();
      expect(ops.length, 1);
      expect(ops.first.opType, OpTypes.create);
      expect(ops.first.entityUuid, note.uuid);

      // В дневнике — всё, чтобы воссоздать заметку.
      final payload = jsonDecode(ops.first.payload) as Map<String, dynamic>;
      expect(payload['title'], 'Первая');
      expect(payload['content'], 'тело');
      expect(payload['parentUuid'], isNull);
    });

    test(
      'дети одного родителя получают возрастающие ключи и порядок',
      () async {
        final a = await repo.createNote(title: 'A');
        final b = await repo.createNote(title: 'B');
        final c = await repo.createNote(title: 'C');

        final children = await repo.childrenOf(null);
        expect(children.map((n) => n.title).toList(), ['A', 'B', 'C']);
        // Строки сравниваем через compareTo — как в правке 1.
        expect(b.sortKey.compareTo(a.sortKey), greaterThan(0));
        expect(c.sortKey.compareTo(b.sortKey), greaterThan(0));
      },
    );

    test('заметка под несуществующим родителем — ошибка', () async {
      expect(() => repo.createNote(parentId: 12345), throwsArgumentError);
    });

    test('у каждого родителя своя нумерация ключей', () async {
      final root = await repo.createNote(title: 'Папка');
      final child1 = await repo.createNote(parentId: root.id, title: '1');
      final child2 = await repo.createNote(parentId: root.id, title: '2');

      // Дети папки начинают с 'V' — независимо от корневых заметок.
      expect(child1.sortKey, 'V');
      expect(child2.sortKey, 'W');

      // И в списке детей папки — только дети, никакой «путаницы уровней».
      final kids = await repo.childrenOf(root.id);
      expect(kids.length, 2);
    });
  });

  group('Изменение заметок', () {
    test(
      'текст меняется, версия растёт, в дневнике «было» и «стало»',
      () async {
        final note = await repo.createNote(
          title: 'Черновик',
          content: 'старый текст',
        );

        await repo.updateNote(
          note.uuid,
          title: 'Готово',
          content: 'новый текст',
        );

        final updated = await repo.findByUuid(note.uuid);
        expect(updated!.title, 'Готово');
        expect(updated.content, 'новый текст');
        expect(updated.version, 2); // одна правка — версия 2

        final ops = await db.select(db.opJournal).get();
        expect(ops.length, 2); // create + update
        final payload = jsonDecode(ops.last.payload) as Map<String, dynamic>;
        expect(payload['before']['content'], 'старый текст');
        expect(payload['after']['content'], 'новый текст');
      },
    );

    test(
      'правка до тех же значений — не действие: ни записи, ни дневника',
      () async {
        final note = await repo.createNote(title: 'Тот же');

        await repo.updateNote(note.uuid, title: 'Тот же');

        final ops = await db.select(db.opJournal).get();
        expect(ops.length, 1); // только create

        final unchanged = await repo.findByUuid(note.uuid);
        expect(unchanged!.version, 1); // версия не тронута
      },
    );

    test('правка несуществующей заметки — ошибка', () async {
      expect(() => repo.updateNote(newIdBytes(), title: 'x'), throwsStateError);
    });
  });
}
