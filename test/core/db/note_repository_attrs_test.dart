// Проверки параметров задач: установка, чтение, удаление, и — главное —
// отмена и повтор через дневник.

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/note_repository.dart';
import 'package:py_tasks2/core/db/undo_manager.dart';
import 'package:py_tasks2/core/view/view_elements.dart';

void main() {
  late AppDatabase db;
  late NoteRepository repo;
  late UndoManager um;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = NoteRepository(db);
    um = UndoManager(repo, db);
    await um.init();
  });

  tearDown(() async {
    await db.close();
  });

  group('Установка и чтение параметров', () {
    test('установили — читается обратно', () async {
      final note = await repo.createNote(title: 'X');
      await repo.applyNoteAttr(note.uuid, ViewFieldCodes.showCheckbox, viewOn);

      final attrs = await repo.attrsOf(note.id);
      expect(attrs[ViewFieldCodes.showCheckbox], viewOn);
    });

    test('то же значение — не действие, дневник не растёт', () async {
      final note = await repo.createNote(title: 'X');
      await repo.applyNoteAttr(note.uuid, ViewFieldCodes.showCheckbox, viewOn);
      final before = (await db.select(db.opJournal).get()).length;

      await repo.applyNoteAttr(note.uuid, ViewFieldCodes.showCheckbox, viewOn);

      final after = (await db.select(db.opJournal).get()).length;
      expect(after, before);
    });

    test('смена значения: было → стало', () async {
      final note = await repo.createNote(title: 'X');
      await repo.applyNoteAttr(note.uuid, ViewFieldCodes.showCheckbox, viewOn);
      await repo.applyNoteAttr(note.uuid, ViewFieldCodes.showCheckbox, viewOff);

      final attrs = await repo.attrsOf(note.id);
      expect(attrs[ViewFieldCodes.showCheckbox], viewOff);
    });

    test('null удаляет строку — «наследовать»', () async {
      final note = await repo.createNote(title: 'X');
      await repo.applyNoteAttr(note.uuid, ViewFieldCodes.showCheckbox, viewOn);
      await repo.applyNoteAttr(note.uuid, ViewFieldCodes.showCheckbox, null);

      expect(await repo.attrsOf(note.id), isEmpty);
    });

    test('null при отсутствии строки — не действие', () async {
      final note = await repo.createNote(title: 'X');
      final before = (await db.select(db.opJournal).get()).length;
      await repo.applyNoteAttr(note.uuid, ViewFieldCodes.showCheckbox, null);
      final after = (await db.select(db.opJournal).get()).length;
      expect(after, before);
    });
  });

  group('Дневник параметров', () {
    test('payload содержит fieldCode, before, after', () async {
      final note = await repo.createNote(title: 'X');
      await repo.applyNoteAttr(note.uuid, ViewFieldCodes.showDeadline, viewOff);

      final ops = await db.select(db.opJournal).get();
      final last = ops.last;
      expect(last.opType, OpTypes.attr);
      expect(last.entityUuid, note.uuid);
      final payload = jsonDecode(last.payload) as Map<String, dynamic>;
      expect(payload['fieldCode'], ViewFieldCodes.showDeadline);
      expect(payload['before'], isNull);
      expect(payload['after'], viewOff);
    });
  });

  group('Отмена и повтор параметров', () {
    test('установку можно отменить и повторить', () async {
      final note = await repo.createNote(title: 'X');
      await um.run(() =>
          repo.applyNoteAttr(note.uuid, ViewFieldCodes.showCheckbox, viewOn));
      expect(
        (await repo.attrsOf(note.id))[ViewFieldCodes.showCheckbox],
        viewOn,
      );

      await um.undo(); // отмена → строки нет
      expect(await repo.attrsOf(note.id), isEmpty);

      await um.redo(); // повтор → снова '1'
      expect(
        (await repo.attrsOf(note.id))[ViewFieldCodes.showCheckbox],
        viewOn,
      );
    });

    test('удаление параметра отменяется — значение возвращается', () async {
      final note = await repo.createNote(title: 'X');
      await um.run(() =>
          repo.applyNoteAttr(note.uuid, ViewFieldCodes.showCheckbox, viewOn));
      await um.run(() =>
          repo.applyNoteAttr(note.uuid, ViewFieldCodes.showCheckbox, null));
      expect(await repo.attrsOf(note.id), isEmpty);

      await um.undo(); // вернули '1'
      expect(
        (await repo.attrsOf(note.id))[ViewFieldCodes.showCheckbox],
        viewOn,
      );

      await um.redo(); // снова убрали
      expect(await repo.attrsOf(note.id), isEmpty);
    });

    test('смену значения можно отменить', () async {
      final note = await repo.createNote(title: 'X');
      await um.run(() =>
          repo.applyNoteAttr(note.uuid, ViewFieldCodes.showCheckbox, viewOn));
      await um.run(() =>
          repo.applyNoteAttr(note.uuid, ViewFieldCodes.showCheckbox, viewOff));

      await um.undo(); // '0' → '1'
      expect(
        (await repo.attrsOf(note.id))[ViewFieldCodes.showCheckbox],
        viewOn,
      );
    });
  });
}