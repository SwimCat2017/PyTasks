// Регрессионный тест на баг, найденный при ревью: раньше при «плотных»
// вставках срабатывала перенумерация СОСЕДЕЙ, о которой дневник не знал.
// Отмена возвращала только саму заметку — и порядок ломался.
//
// Со строковыми ключами перенумерации нет вовсе: перемещение меняет ключ
// ровно одной заметки. Этот тест следит, чтобы так было и дальше.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/note_repository.dart';
import 'package:py_tasks2/core/db/undo_manager.dart';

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

  test(
    'отмена перемещения среди плотных вставок возвращает всё до ключа',
    () async {
      // Подготовка: A, B и 20 заметок в одно и то же «тесное» место —
      // раньше именно здесь числовой зазор истончался до ребаланса.
      await repo.createNote(title: 'A');
      await repo.createNote(title: 'B');
      for (var i = 1; i <= 20; i++) {
        final n = await repo.createNote(title: 'x$i');
        await repo.moveNote(n.uuid, newParentId: null, position: 1);
      }
      final x21 = await repo.createNote(title: 'x21'); // создаётся в конец

      await um.init(); // подготовка не участвует в отмене

      // Эталон: заголовок и ключ каждой заметки.
      Future<List<(String, String)>> snapshot() async =>
          (await repo.childrenOf(null))
              .map((n) => (n.title, n.sortKey))
              .toList();

      final before = await snapshot();

      // Перемещение: x21 — сразу после A, самое «тесное» место.
      await um.run(
        () => repo.moveNote(x21.uuid, newParentId: null, position: 1),
      );

      await um.undo();
      expect(
        await snapshot(),
        before,
        reason: 'после отмены — и порядок, и ключи — как до перемещения',
      );

      // И туда-обратно ещё раз — повтор тоже обязан быть точным.
      await um.redo();
      await um.undo();
      expect(await snapshot(), before);
    },
  );
}
