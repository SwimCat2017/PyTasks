// Проверки откатчика: отмены всех видов действий, склейка правок,
// очистка повтора, граница глубины и «новый сеанс».

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/config.dart';
import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/note_repository.dart';
import 'package:py_tasks2/core/db/undo_manager.dart';
import 'package:py_tasks2/core/external/files_state_store.dart';

void main() {
  late AppDatabase db;
  late NoteRepository repo;
  late FilesStateStore files;
  late UndoManager um;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = NoteRepository(db);
    files = FilesStateStore(db);
    um = UndoManager(repo, db, files);
    await um.init();
  });

  tearDown(() async {
    await db.close();
  });

  group('Отмена и повтор', () {
    test('создание отменяется в корзину и повторяется обратно', () async {
      final note = await um.run(() => repo.createNote(title: 'Проба'));
      expect(um.undoDepth, 1);

      expect(await um.undo(), true);
      final afterUndo = await repo.findByUuid(note.uuid);
      expect(afterUndo!.deletedAt, isNotNull); // в корзине, не стёрта
      expect(await repo.childrenOf(null), isEmpty);

      expect(await um.redo(), true);
      final afterRedo = await repo.findByUuid(note.uuid);
      expect(afterRedo!.deletedAt, isNull); // вернулась

      // И это та же строка, а не копия.
      final all = await db.select(db.notes).get();
      expect(all.length, 1);
    });

    test('пустые стеки честно отвечают false', () async {
      expect(await um.undo(), false);
      expect(await um.redo(), false);
    });

    test('правки подряд склеиваются в один шаг отмены', () async {
      final note = await um.run(() => repo.createNote(title: 'Один'));
      await um.run(() => repo.updateNote(note.uuid, title: 'Два'));
      await um.run(() => repo.updateNote(note.uuid, title: 'Три'));

      expect(um.undoDepth, 2); // создание + ОДНА склеенная правка

      await um.undo(); // откат сразу к «Один»
      expect((await repo.findByUuid(note.uuid))!.title, 'Один');

      await um.redo(); // и обратно к «Три»
      expect((await repo.findByUuid(note.uuid))!.title, 'Три');
    });

    test('склейку можно выключить — правки отменяются по одной', () async {
      um.coalesceWindow = Duration.zero;
      final note = await um.run(() => repo.createNote(title: 'Один'));
      await um.run(() => repo.updateNote(note.uuid, title: 'Два'));
      await um.run(() => repo.updateNote(note.uuid, title: 'Три'));

      expect(um.undoDepth, 3);

      // Отмена третьего шага: «Три» → «Два» (откат последнего переименования).
      await um.undo();
      expect((await repo.findByUuid(note.uuid))!.title, 'Два');

      // Отмена второго шага: «Два» → «Один».
      await um.undo();
      expect((await repo.findByUuid(note.uuid))!.title, 'Один');

      // Отмена первого шага: заметка уходит в корзину.
      await um.undo();
      expect((await repo.findByUuid(note.uuid))!.deletedAt, isNotNull);

      // И повторами возвращаем всё как было.
      await um.redo();
      expect((await repo.findByUuid(note.uuid))!.deletedAt, isNull);
      await um.redo();
      expect((await repo.findByUuid(note.uuid))!.title, 'Два');
      await um.redo();
      expect((await repo.findByUuid(note.uuid))!.title, 'Три');
    });

    test('перемещение отменяется точным возвратом на старое место', () async {
      final folder = await um.run(() => repo.createNote(title: 'Папка'));
      final note = await um.run(() => repo.createNote(title: 'Ноут'));

      await um.run(
        () => repo.moveNote(note.uuid, newParentId: folder.id, position: 0),
      );

      final moved = await repo.findByUuid(note.uuid);
      expect(moved!.parentId, folder.id);
      expect(moved.sortKey, 'V'); // в папке заметка стала первой

      await um.undo(); // обратно в корень, на прежний ключ
      final back = await repo.findByUuid(note.uuid);
      expect(back!.parentId, isNull);
      expect(back.sortKey, 'W'); // точный прежний ключ в корне

      await um.redo(); // снова в папку
      final again = await repo.findByUuid(note.uuid);
      expect(again!.parentId, folder.id);
      expect(again.sortKey, 'V');
    });

    test('удаление поддерева отменяется целиком', () async {
      final folder = await um.run(() => repo.createNote(title: 'Папка'));
      final child = await um.run(
        () => repo.createNote(parentId: folder.id, title: 'Ребёнок'),
      );
      final grand = await um.run(
        () => repo.createNote(parentId: child.id, title: 'Внук'),
      );

      await um.run(() => repo.deleteNote(folder.uuid));
      await um.undo();

      // Все трое живы и на своих местах.
      expect((await repo.findByUuid(folder.uuid))!.deletedAt, isNull);
      expect((await repo.findByUuid(child.uuid))!.deletedAt, isNull);
      expect((await repo.findByUuid(grand.uuid))!.deletedAt, isNull);
      expect((await repo.findByUuid(child.uuid))!.parentId, folder.id);
      expect((await repo.findByUuid(grand.uuid))!.parentId, child.id);

      await um.redo(); // и снова всё поддерево в корзине
      expect((await repo.findByUuid(grand.uuid))!.deletedAt, isNotNull);
      expect((await repo.findByUuid(folder.uuid))!.deletedAt, isNotNull);
    });

    test('новое действие стирает возможность повтора', () async {
      final a = await um.run(() => repo.createNote(title: 'A'));
      await um.run(() => repo.updateNote(a.uuid, title: 'A2'));
      await um.undo(); // отменили правку
      expect(um.redoDepth, 1);

      await um.run(() => repo.createNote(title: 'B')); // новое действие
      expect(um.redoDepth, 0);
      expect(await um.redo(), false);
    });

    test('отмена создания с детьми: дети уходят раньше родителя', () async {
      final a = await um.run(() => repo.createNote(title: 'A'));
      final b = await um.run(() => repo.createNote(parentId: a.id, title: 'B'));

      await um.undo(); // отменяем создание B
      expect((await repo.findByUuid(b.uuid))!.deletedAt, isNotNull);
      expect((await repo.findByUuid(a.uuid))!.deletedAt, isNull);

      await um.undo(); // отменяем создание A
      expect((await repo.findByUuid(a.uuid))!.deletedAt, isNotNull);

      await um.redo(); // возвращаем A
      await um.redo(); // возвращаем B — родитель уже жив
      final restored = await repo.findByUuid(b.uuid);
      expect(restored!.deletedAt, isNull);
      expect(restored.parentId, a.id);
    });

    test('глубина стопки ограничена настройкой из config.dart', () async {
      for (var i = 0; i < maxUndoSteps + 5; i++) {
        await um.run(() => repo.createNote(title: 'n$i'));
      }
      expect(um.undoDepth, maxUndoSteps);
    });

    test('новый сеанс не наследует чужую историю', () async {
      final note = await um.run(() => repo.createNote(title: 'Было раньше'));
      await um.run(() => repo.updateNote(note.uuid, title: 'Изменено'));

      // «Перезапуск»: новый менеджер над той же базой.
      final um2 = UndoManager(repo, db);
      await um2.init();
      expect(um2.undoDepth, 0);
      await um2.pull();
      expect(um2.undoDepth, 0); // старая история в стопку не попала
    });

    test('одно действие из нескольких операций — один шаг отмены',
        () async {
      final note = await um.run(() => repo.createNote(title: 'A'));
      await um.run(() async {
        await repo.updateNote(note.uuid, title: 'B');
        await repo.setDone(note.uuid, done: true);
      });

      expect(um.undoDepth, 2); // создание + действие из двух операций

      await um.undo();
      final after = await repo.findByUuid(note.uuid);
      expect(after!.title, 'A');
      expect(after.doneAt, isNull);

      await um.redo();
      final back = await repo.findByUuid(note.uuid);
      expect(back!.title, 'B');
      expect(back.doneAt, isNotNull);
    });

  });

  group('файловые операции (книги)', () {
    test('оценка книги отменяется и повторяется', () async {
      await files.openFile(fileKey: 'b/x.txt', fileHash: 'h1');
      // Правки в читалке и на экране свойств пишут в журнал МИМО
      // run() — записи лежат, пока их не заберут (в программе это
      // делает FilesRatingsVersion.bump при закрытии экрана).
      await files.setRating('b/x.txt', 4);
      await um.pull();

      expect(um.undoDepth, 1);
      await um.undo();
      expect((await files.byKey('b/x.txt'))!.rating, 0);
      await um.redo();
      expect((await files.byKey('b/x.txt'))!.rating, 4);
    });

    test('название и описание — один шаг отмены', () async {
      await files.openFile(fileKey: 'b/x.txt', fileHash: 'h1');
      await files.setFileProps(
        'b/x.txt',
        title: 'Война и мир',
        description: 'перечитать',
      );
      await um.pull();

      expect(um.undoDepth, 1); // общий txId — одна группа
      await um.undo();
      final row = await files.byKey('b/x.txt');
      expect(row!.title, isNull);
      expect(row.description, isNull);
      await um.redo();
      final back = await files.byKey('b/x.txt');
      expect(back!.title, 'Война и мир');
      expect(back.description, 'перечитать');
    });

    test('отмена оценки не трогает задачи и наоборот', () async {
      await files.openFile(fileKey: 'b/x.txt', fileHash: 'h1');
      await um.run(() => repo.createNote(title: 'Задача'));
      await files.setRating('b/x.txt', 5);
      await um.pull();
      expect(um.undoDepth, 2);

      await um.undo(); // последняя — оценка книги
      expect((await files.byKey('b/x.txt'))!.rating, 0);
      expect((await repo.childrenOf(null)).length, 1); // задача жива

      await um.undo(); // создание задачи
      expect(await repo.childrenOf(null), isEmpty);
    });
  });
}
