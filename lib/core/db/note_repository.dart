// ─────────────────────────────────────────────────────────────────────────
// note_repository.dart — единственная «дверь» к заметкам
//
// Писать в таблицы напрямую можно, но опасно: в одном месте забудем
// поднять версию, в другом — записать дневник — и данные разъедутся.
// Поэтому правило проекта: заметками управляет ТОЛЬКО этот класс.
// Он сам:
//   • выдаёт новым заметкам ключи сортировки (1, 2, 3...);
//   • поднимает версию и обновляет время изменения;
//   • пишет запись в дневник (op_journal) В ТОЙ ЖЕ ТРАНЗАКЦИИ,
//     что и само изменение: «сделал и записал» — одно целое.
//
// В ЭТОЙ ЧАСТИ: создание, чтение, список детей, правка текста.
// В СЛЕДУЮЩЕЙ: перемещение, мягкое удаление и восстановление.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert'; // jsonEncode — превращает словарь в текст дневника

import 'package:drift/drift.dart';

import '../habit/habit_config.dart' show HabitMark; // история привычек
import '../id/id_codec.dart';
import 'app_database.dart';
import 'sort_keys.dart';

class NoteRepository {
  NoteRepository(this._db);

  final AppDatabase _db;

  /// Номер устройства (16 байт). Читаем из настроек один раз,
  /// дальше держим в памяти — не дёргаем базу на каждую запись дневника.
  Uint8List? _deviceIdCache;

  /// Общий номер группового действия: все записи дневника внутри
  /// одного действия пользователя получают один txId — откатчик
  /// склеит их в один шаг отмены.
  String? _activeTxId;

  /// Начать групповое действие (вызывает UndoManager.run).
  void beginTx() => _activeTxId ??= newIdBase32();

  /// Закончить групповое действие.
  void endTx() => _activeTxId = null;

  // ── Создание ────────────────────────────────────────────────────────────

  /// Создаёт задачу. parentId — родитель (null = корень).
  /// position — место среди братьев: 0 — первой, 1 — второй...
  /// null — в конец (как раньше).
  Future<Note> createNote({
    int? parentId,
    String title = '',
    String content = '',
    int? position,
  }) {
    return _db.transaction(() async {
      Note? parent;
      if (parentId != null) {
        parent = await _findById(parentId);
        if (parent == null || parent.deletedAt != null) {
          throw ArgumentError('Родитель $parentId не найден или удалён');
        }
      }

      final now = DateTime.now();
      final uuid = newIdBytes();
      // Ключ: в конец — после последнего брата; на позицию — между соседями.
      final siblings = await childrenOf(parentId);
      final sortKey = position == null
          ? (siblings.isEmpty
                ? firstSortKey()
                : sortKeyBetween(siblings.last.sortKey, null))
          : _keyForPosition(siblings, position);

      final id = await _db
          .into(_db.notes)
          .insert(
            NotesCompanion.insert(
              uuid: uuid,
              parentId: Value(parentId),
              sortKey: Value(sortKey),
              title: Value(title),
              content: Value(content),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await _journal(
        opType: OpTypes.create,
        entityUuid: uuid,
        payload: {
          'title': title,
          'content': content,
          'parentUuid': parent == null ? null : bytesToUuid(parent.uuid),
          'sortKey': sortKey,
        },
      );

      final created = await _findById(id);
      return created!;
    });
  }

  /// Создать НЕСКОЛЬКО задач одной транзакцией, в порядке [titles]
  /// (первая строка = первая задача). Все записи дневника получают
  /// общий txId (если обёрнуты в UndoManager.run) — один Ctrl+Z на
  /// весь пакет.
  ///
  /// Куда вставать — ровно ОДИН из двух параметров:
  ///   • [parentId] + [position]: явное место среди детей
  ///     (null — в конец; 0 — первым);
  ///   • [afterTaskId]: сразу после указанной задачи. ParentId и
  ///     position вычисляются здесь по фактическим братьям в базе —
  ///     без доверия внешнему коду (который видит только видимые
  ///     строки и мог бы промахнуться из-за скрытых выполненных задач).
  ///
  /// Если заданы оба — приоритет у [afterTaskId] (position игнорируется).
  /// Пустой список — не действие: возвращает пустой результат, ни
  /// строки в журнал не пишет.
  Future<List<Note>> createNotes({
    required List<String> titles,
    int? parentId,
    int? position,
    int? afterTaskId,
  }) {
    if (titles.isEmpty) return Future.value(const <Note>[]);

    return _db.transaction(() async {
      // ВАЖНО: параметры parentId/position НЕЛЬЗЯ переприсваивать внутри
      // замыкания — тогда Dart теряет для них промоушн типа (`int?`
      // остаётся `int?` даже после `if (x != null)`), и вызовы
      // `_findById(int)` не компилируются. Поэтому эффективные значения
      // складываем в ЛОКАЛЬНЫЕ переменные, объявленные ВНУТРИ замыкания.
      int? effectiveParentId = parentId;
      int? effectivePosition = position;

      // Режим «после задачи»: parentId и position вычисляем по базе
      // (среди фактических живых братьев), а не по видимым строкам.
      if (afterTaskId != null) {
        final afterNote = await _findById(afterTaskId);
        if (afterNote == null || afterNote.deletedAt != null) {
          throw ArgumentError(
            'afterTaskId $afterTaskId не найден или удалён',
          );
        }
        effectiveParentId = afterNote.parentId;
        final allSiblings = await childrenOf(effectiveParentId);
        var p = 0;
        for (final s in allSiblings) {
          if (s.sortKey.compareTo(afterNote.sortKey) < 0) p++;
        }
        effectivePosition = p + 1; // сразу после якоря
      }

      // Снимок эффективных значений в локальные final-переменные — их
      // промоушн работает предсказуемо (final + не переприсваиваются).
      final effParentId = effectiveParentId;
      final effPosition = effectivePosition;

      // Родитель — одна проверка на всю пачку (если битый — битый для
      // всех, отказываем целиком до начала вставок).
      Note? parent;
      if (effParentId != null) {
        parent = await _findById(effParentId);
        if (parent == null || parent.deletedAt != null) {
          throw ArgumentError('Родитель $effParentId не найден или удалён');
        }
      }

      // UUID родителя — общий для всех записей журнала (payload create).
      final parentUuid = parent == null ? null : bytesToUuid(parent.uuid);

      final now = DateTime.now();
      final created = <Note>[];
      // Стартовая позиция: null — «в конец». Число — сдвигаем после
      // каждой вставки, чтобы следующая встала подряд (порядок текста).
      var pos = effPosition;

      for (final title in titles) {
        final uuid = newIdBytes();
        final siblings = await childrenOf(effParentId);
        final sortKey = pos == null
            ? (siblings.isEmpty
                  ? firstSortKey()
                  : sortKeyBetween(siblings.last.sortKey, null))
            : _keyForPosition(siblings, pos);

        final id = await _db.into(_db.notes).insert(
              NotesCompanion.insert(
                uuid: uuid,
                parentId: Value(effParentId),
                sortKey: Value(sortKey),
                title: Value(title),
                createdAt: now,
                updatedAt: now,
              ),
            );

        await _journal(
          opType: OpTypes.create,
          entityUuid: uuid,
          payload: {
            'title': title,
            'content': '',
            'parentUuid': parentUuid,
            'sortKey': sortKey,
          },
        );

        final row = await _findById(id);
        if (row != null) created.add(row);
        if (pos != null) pos++;
      }
      return created;
    });
  }

  // ── Чтение ──────────────────────────────────────────────────────────────

  /// Ищет заметку по её «паспортному» номеру (uuid). null — не нашли.
  Future<Note?> findByUuid(Uint8List uuid) {
    final query = _db.select(_db.notes)..where((n) => n.uuid.equals(uuid));
    return query.getSingleOrNull();
  }

  /// Живые (не удалённые) дети родителя, выстроенные по порядку.
  /// parentId == null — корневые заметки верхнего уровня.
  Future<List<Note>> childrenOf(int? parentId) {
    final query = _db.select(_db.notes)
      ..where((n) => n.parentId.equalsNullable(parentId) & n.deletedAt.isNull())
      // OrderingTerm.asc — «по возрастанию». Сортируем по ключу:
      // он и есть «ручной порядок», который вы задаёте перетаскиванием.
      ..orderBy([(n) => OrderingTerm.asc(n.sortKey)]);
    return query.get();
  }

  /// Живое поддерево заметки (без неё самой): дети, внуки… Порядок —
  /// сверху вниз, родитель раньше детей. Для каскада нового цикла.
  Future<List<Note>> subtreeOf(Uint8List uuid) async {
    final root = await findByUuid(uuid);
    if (root == null) return const <Note>[];
    final all = await (_db.select(_db.notes)
          ..where((n) => n.deletedAt.isNull()))
        .get();
    final byParent = <int?, List<Note>>{};
    for (final n in all) {
      byParent.putIfAbsent(n.parentId, () => []).add(n);
    }
    final out = <Note>[];
    void walk(int id) {
      for (final c in byParent[id] ?? const <Note>[]) {
        out.add(c);
        walk(c.id);
      }
    }

    walk(root.id);
    return out;
  }

  Future<Note?> _findById(int id) {
    final query = _db.select(_db.notes)..where((n) => n.id.equals(id));
    return query.getSingleOrNull();
  }

  // ── Изменение ───────────────────────────────────────────────────────────

  /// Меняет заголовок и/или текст. Передавайте только то, что меняется:
  /// updateNote(uuid, title: 'Новое имя') — текст останется прежним.
  Future<void> updateNote(Uint8List uuid, {String? title, String? content}) {
    return _db.transaction(() async {
      final note = await findByUuid(uuid);
      if (note == null || note.deletedAt != null) {
        throw StateError('Заметка ${bytesToUuid(uuid)} не найдена или удалена');
      }

      final newTitle = title ?? note.title;
      final newContent = content ?? note.content;

      // Ничего не изменилось? Тогда это не действие: ни строчки в таблицу,
      // ни записи в дневник. (Отмене это сильно упростит жизнь.)
      if (newTitle == note.title && newContent == note.content) return;

      await (_db.update(_db.notes)..where((n) => n.id.equals(note.id))).write(
        NotesCompanion(
          title: Value(newTitle),
          content: Value(newContent),
          updatedAt: Value(DateTime.now()),
          version: Value(note.version + 1), // каждая правка: +1 к версии
        ),
      );

      await _journal(
        opType: OpTypes.update,
        entityUuid: uuid,
        payload: {
          // «Было — стало»: по этим двум словарям будущая отмена вернёт
          // старые значения, а повтор — снова новые.
          'before': {'title': note.title, 'content': note.content},
          'after': {'title': newTitle, 'content': newContent},
        },
      );
    });
  }

  // ── Перемещение ──────────────────────────────────────────────────────────

  /// Перемещает заметку к новому родителю (null = корень) на позицию
  /// [position]: 0 — первой, 1 — второй, null — в конец.
  ///
  /// Заодно защищает дерево от колец: заметку нельзя положить в саму себя
  /// или в собственного потомка.
  Future<void> moveNote(
    Uint8List uuid, {
    required int? newParentId,
    int? position,
  }) {
    return _db.transaction(() async {
      final note = await findByUuid(uuid);
      if (note == null || note.deletedAt != null) {
        throw StateError('Заметка ${bytesToUuid(uuid)} не найдена или удалена');
      }

      // ── Проверки нового родителя ────────────────────────────────────────
      if (newParentId != null) {
        if (newParentId == note.id) {
          throw ArgumentError('Нельзя переместить заметку в саму себя');
        }

        // Шагаем от нового родителя вверх по предкам до самого корня.
        // Если по пути встретим нашу заметку — значит, её хотят положить
        // в её же потомка: дерево закольцуется. Запрещаем.
        var cursor = await _findById(newParentId);
        if (cursor == null || cursor.deletedAt != null) {
          throw ArgumentError('Родитель $newParentId не найден или удалён');
        }
        while (cursor != null) {
          if (cursor.id == note.id) {
            throw ArgumentError(
              'Нельзя переместить заметку внутрь её самой или её потомка',
            );
          }
          cursor = cursor.parentId == null
              ? null
              : await _findById(cursor.parentId!);
        }
      }

      // ── Готовим позицию ─────────────────────────────────────────────────
      // Живые дети нового родителя, БЕЗ самой заметки.
      final siblings = (await childrenOf(newParentId))
          .where((n) => n.id != note.id)
          .toList();

      var pos = position ?? siblings.length; // null = «в конец»
      if (pos < 0) pos = 0;
      if (pos > siblings.length) pos = siblings.length;

      // «То же самое место»? По правилу проекта — не действие:
      // ни записи в базу, ни строчки в дневнике.
      if (newParentId == note.parentId) {
        var oldPos = 0;
        for (final s in siblings) {
          // У строк нет «<» — есть compareTo: число меньше нуля значит
          // «левая строка раньше по алфавиту».
          if (s.sortKey.compareTo(note.sortKey) < 0) oldPos++;
        }
        if (pos == oldPos) return;
      }

      // Ключ для новой позиции. Место «не кончается», поэтому нужен ключ
      // ровно одной заметки — перенумерация соседей больше не нужна.
      final newKey = _keyForPosition(siblings, pos);

      await (_db.update(_db.notes)..where((n) => n.id.equals(note.id))).write(
        NotesCompanion(
          parentId: Value(newParentId),
          sortKey: Value(newKey),
          updatedAt: Value(DateTime.now()),
          version: Value(note.version + 1),
        ),
      );

      // ── Дневник ─────────────────────────────────────────────────────────
      final oldParent = note.parentId == null
          ? null
          : await _findById(note.parentId!);
      final newParent = newParentId == null
          ? null
          : await _findById(newParentId);

      await _journal(
        opType: OpTypes.move,
        entityUuid: uuid,
        payload: {
          'before': {
            'parentUuid': oldParent == null
                ? null
                : bytesToUuid(oldParent.uuid),
            'sortKey': note.sortKey,
          },
          'after': {
            'parentUuid': newParent == null
                ? null
                : bytesToUuid(newParent.uuid),
            'sortKey': newKey,
          },
        },
      );
    });
  }

  /// Ключ для позиции [pos] среди [siblings] — живых детей нового родителя
  /// БЕЗ перемещаемой заметки, уже выстроенных по порядку.
  /// pos = 0 — перед первым; pos = siblings.length — после последнего.
  String _keyForPosition(List<Note> siblings, int pos) {
    if (siblings.isEmpty) return firstSortKey();
    if (pos <= 0) return sortKeyBetween(null, siblings.first.sortKey);
    if (pos >= siblings.length) {
      return sortKeyBetween(siblings.last.sortKey, null);
    }
    return sortKeyBetween(siblings[pos - 1].sortKey, siblings[pos].sortKey);
  }

  // ── Удаление и восстановление ────────────────────────────────────────────

  /// Мягко удаляет заметку: ставит пометку deletedAt вместо стирания.
  /// [withSubtree] = true (по умолчанию) — удаляет и всю ветку под ней.
  ///
  /// В дневник пишет список «жертв» — их uuid сверху вниз (родители раньше
  /// детей): будущей отмене хватит этого списка, чтобы вернуть всех.
  Future<void> deleteNote(Uint8List uuid, {bool withSubtree = true}) {
    return _db.transaction(() async {
      final note = await findByUuid(uuid);
      if (note == null || note.deletedAt != null) {
        throw StateError(
          'Заметка ${bytesToUuid(uuid)} не найдена или уже удалена',
        );
      }

      // Обход в ширину: список «жертв» растёт, пока не кончатся потомки.
      // Так родители в списке всегда стоят раньше детей.
      final victims = <Note>[note];
      if (withSubtree) {
        for (var i = 0; i < victims.length; i++) {
          victims.addAll(await childrenOf(victims[i].id));
        }
      }

      final now = DateTime.now();
      for (final v in victims) {
        await (_db.update(_db.notes)..where((n) => n.id.equals(v.id))).write(
          NotesCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
            version: Value(v.version + 1),
          ),
        );
      }

      await _journal(
        opType: OpTypes.delete,
        entityUuid: uuid,
        payload: {
          'uuids': victims.map((v) => bytesToUuid(v.uuid)).toList(),
          'withSubtree': withSubtree,
        },
      );
    });
  }

  /// Снимает пометку удаления с одной заметки. Её дети (если удалялись
  /// вместе с ней) возвращаются отдельными вызовами — сверху вниз.
  Future<void> restoreNote(Uint8List uuid) {
    return _db.transaction(() async {
      final note = await findByUuid(uuid);
      if (note == null) {
        throw StateError('Заметка ${bytesToUuid(uuid)} не найдена');
      }
      if (note.deletedAt == null) {
        throw StateError('Заметка ${bytesToUuid(uuid)} не удалена');
      }

      // Родитель должен быть жив — иначе заметка «воскреснет» внутри
      // удалённой папки и станет невидимкой.
      if (note.parentId != null) {
        final parent = await _findById(note.parentId!);
        if (parent == null || parent.deletedAt != null) {
          throw StateError(
            'Родитель заметки удалён — сначала восстановите его',
          );
        }
      }

      await (_db.update(_db.notes)..where((n) => n.id.equals(note.id))).write(
        NotesCompanion(
          deletedAt: const Value(null), // «пусто» = снять пометку удаления
          updatedAt: Value(DateTime.now()),
          version: Value(note.version + 1),
        ),
      );

      await _journal(
        opType: OpTypes.restore,
        entityUuid: uuid,
        payload: {'uuid': bytesToUuid(uuid)},
      );
    });
  }

  // ── Служебное ───────────────────────────────────────────────────────────

  /// Пишет одну строку в дневник операций. Всегда вызывается ИЗНУТРИ
  /// транзакции самого действия — поэтому своей транзакции тут нет.
  Future<void> _journal({
    required String opType,
    required Uint8List entityUuid,
    required Map<String, Object?> payload,
  }) async {
    await _db
        .into(_db.opJournal)
        .insert(
          OpJournalCompanion.insert(
            deviceId: await _deviceIdBytes(),
            opType: opType,
            entityUuid: entityUuid,
            txId: _activeTxId ?? newIdBase32(), // у группы — общий
            payload: Value(jsonEncode(payload)), // словарь → текст JSON
            createdAt: DateTime.now(),
          ),
        );
  }

  // ── Выполнение и загрузка дерева ────────────────────────────────────────

  /// Ставит или снимает отметку «выполнено». Уже в нужном состоянии —
  /// не действие (ни в базу, ни в дневник). done = true пишет момент.
  Future<void> setDone(Uint8List uuid, {required bool done}) {
    return _db.transaction(() async {
      final note = await findByUuid(uuid);
      if (note == null) return;
      final isDone = note.doneAt != null;
      if (isDone == done) return;

      final now = DateTime.now();
      await (_db.update(_db.notes)..where((n) => n.id.equals(note.id))).write(
        NotesCompanion(
          doneAt: done ? Value(now) : const Value(null),
          updatedAt: Value(now),
          version: Value(note.version + 1),
        ),
      );

      await _journal(
        opType: done ? OpTypes.check : OpTypes.uncheck,
        entityUuid: uuid,
        payload: {'done': done},
      );
    });
  }

  /// Переключить «выполнено» на противоположное. Для чекбокса в списке.
  Future<void> toggleDone(Uint8List uuid) async {
    final note = await findByUuid(uuid);
    if (note == null) return;
    await setDone(uuid, done: note.doneAt == null);
  }

  /// Снимок всего живого дерева ОДНИМ заходом: задачи + все их параметры.
  /// AppState прогонит снимок через фильтр видимости — без походов
  /// в базу на каждом уровне, как это делал debug-экран.
  Future<TreeSnapshot> loadTree() async {
    final notes = await (_db.select(
      _db.notes,
    )..where((n) => n.deletedAt.isNull())).get();
    final attrRows = await _db.select(_db.noteAttributes).get();

    final attrsByNote = <int, Map<int, String>>{};
    for (final r in attrRows) {
      attrsByNote.putIfAbsent(r.noteId, () => {})[r.fieldCode] = r.value;
    }
    return TreeSnapshot(notes: notes, attrsByNote: attrsByNote);
  }

  Future<Uint8List> _deviceIdBytes() async {
    final cached = _deviceIdCache;
    if (cached != null) return cached;
    final bytes = base32ToBytes(await _db.deviceId());
    _deviceIdCache = bytes;
    return bytes;
  }

  // ── Параметры задач (note_attributes) ───────────────────────────────────
  //
  // Параметры — редкие свойства задачи: настройки вида (чекбокс, ползунок,
  // срок...), прогресс и пр. Хранятся по кодам полей. Трёхпозиция:
  // нет строки — «наследовать», '1' — показывать, '0' — скрыть
  // (для текста: '0' — скрыть, '-1' — полностью, 'N' — N строк).

  /// Все параметры задачи: код поля → значение. Экран списка спросит
  /// это один раз и передаст решателю вида.
  Future<Map<int, String>> attrsOf(int noteId) async {
    final rows = await (_db.select(
      _db.noteAttributes,
    )..where((a) => a.noteId.equals(noteId))).get();
    return {for (final r in rows) r.fieldCode: r.value};
  }

  /// Установить параметр задачи [fieldCode] в [value], или удалить его
  /// (value == null — «наследовать»). Записывается в дневник, поэтому
  /// отмена работает: Ctrl+Z вернёт прежнее значение.
  ///
  /// Толерантен к мягко-удалённой задаче: её параметры лежат в базе
  /// и сохраняются при восстановлении.
  Future<void> applyNoteAttr(Uint8List uuid, int fieldCode, String? value) {
    return _db.transaction(() async {
      final note = await findByUuid(uuid);
      if (note == null) return; // задачи нет — нечего менять

      final before = await _readAttr(note.id, fieldCode);

      // Не изменилось? Не действие: ни в базу, ни в дневник.
      if (before == value) return;

      if (value == null) {
        // Удалить строку — вернуть «наследовать».
        await (_db.delete(_db.noteAttributes)..where(
              (a) => a.noteId.equals(note.id) & a.fieldCode.equals(fieldCode),
            ))
            .go();
      } else {
        // Вставить или заменить (конфликт по PK noteId+fieldCode → обновить).
        await _db
            .into(_db.noteAttributes)
            .insertOnConflictUpdate(
              NoteAttributesCompanion.insert(
                noteId: note.id,
                fieldCode: fieldCode,
                value: value,
              ),
            );
      }

      await _journal(
        opType: OpTypes.attr,
        entityUuid: uuid,
        payload: {
          'fieldCode': fieldCode,
          'before': before, // null = строки не было
          'after': value, // null = строку убрали
        },
      );
    });
  }

  Future<String?> _readAttr(int noteId, int fieldCode) async {
    final row =
        await (_db.select(_db.noteAttributes)..where(
              (a) => a.noteId.equals(noteId) & a.fieldCode.equals(fieldCode),
            ))
            .getSingleOrNull();
    return row?.value;
  }

  // ── Привычки: отметки (note_completions) ────────────────────────────────
  //
  // Отметка = строка в истории (не doneAt! у привычки doneAt пуст).
  // Каждая операция — запись в дневник (habitMark/habitUnmark):
  // Ctrl+Z возвращает значение дня, сила пересчитывается из истории.

  /// Все отметки задачи, отсортированные по дате «за которую».
  Future<List<NoteCompletion>> completionsOf(int noteId) {
    final query = _db.select(_db.noteCompletions)
      ..where((c) => c.noteId.equals(noteId))
      ..orderBy([(c) => OrderingTerm.asc(c.deadlineDate)]);
    return query.get();
  }

  /// Значение отметки за конкретную ДАТУ (без времени) или null.
  Future<NoteCompletion?> completionOnDate(int noteId, DateTime date) {
    final key = _dateKey(date);
    final query = _db.select(_db.noteCompletions)
      ..where(
        (c) => c.noteId.equals(noteId) & c.deadlineDate.equals(key),
      );
    return query.getSingleOrNull();
  }

  /// Поставить/заменить отметку за дату. null в [value] — удалить
  /// отметку (вернуть «пусто»). Пишет дневник: новое значение —
  /// habitMark, удаление — habitUnmark (с прежним значением).
  Future<void> setCompletion(
    Uint8List noteUuid,
    DateTime date,
    int? value,
  ) {
    return _db.transaction(() async {
      final note = await findByUuid(noteUuid);
      if (note == null) return;

      final key = _dateKey(date);
      final existing = await completionOnDate(note.id, date);

      // Не изменилось — не действие (правило проекта).
      if (existing == null && value == null) return;
      if (existing != null && existing.value == value) return;

      if (value == null) {
        // Удалить строку.
        await (_db.delete(_db.noteCompletions)
              ..where(
                (c) =>
                    c.noteId.equals(note.id) &
                    c.deadlineDate.equals(key),
              ))
            .go();
      } else if (existing == null) {
        await _db.into(_db.noteCompletions).insert(
              NoteCompletionsCompanion.insert(
                noteId: note.id,
                doneAt: DateTime.now(),
                createdAt: DateTime.now(),
                value: value,
                deadlineDate: key,
              ),
            );
      } else {
        // Заменить значение той же даты.
        await (_db.update(_db.noteCompletions)
              ..where(
                (c) =>
                    c.noteId.equals(note.id) &
                    c.deadlineDate.equals(key),
              ))
            .write(
          NoteCompletionsCompanion(
            value: Value(value),
            doneAt: Value(DateTime.now()),
          ),
        );
      }

      await _journal(
        opType: value == null ? OpTypes.habitUnmark : OpTypes.habitMark,
        entityUuid: noteUuid,
        payload: {
          'date': key,
          'before': existing?.value, // null — отметки не было
          'after': value, // null — отметку сняли
        },
      );
    });
  }

  /// «2025-06-14» — ключ дня в истории.
  String _dateKey(DateTime d) {
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd';
  }

  /// История привычки в расчётный вид (HabitMark) — для силы/серий.
  Future<List<HabitMark>> habitMarksOf(int noteId) async {
    final rows = await completionsOf(noteId);
    return [
      for (final r in rows)
        HabitMark(date: DateTime.tryParse(r.deadlineDate) ?? r.doneAt, value: r.value),
    ];
  }


  // ── Методы для откатчика (UndoManager) ───────────────────────────────────
  //
  // «Осторожные» варианты обычных действий: не ругаются, если заметка
  // уже в нужном состоянии, а тихо пропускают. Обычные методы бросают
  // ошибки — это правильно для интерфейса, но откатчику нужна мягкость.

  /// Удаляет заметку, если она жива. Если её нет или она уже в корзине —
  /// ничего не делает. Возвращает true, если удаление произошло.
  Future<bool> deleteIfAlive(Uint8List uuid, {bool withSubtree = true}) async {
    final note = await findByUuid(uuid);
    if (note == null || note.deletedAt != null) return false;
    await deleteNote(uuid, withSubtree: withSubtree);
    return true;
  }

  /// Восстанавливает заметку из корзины, если она там и её родитель жив.
  /// Иначе — ничего не делает. Возвращает true, если восстановили.
  Future<bool> restoreIfDeleted(Uint8List uuid) async {
    final note = await findByUuid(uuid);
    if (note == null || note.deletedAt == null) return false;
    if (note.parentId != null) {
      final parent = await _findById(note.parentId!);
      if (parent == null || parent.deletedAt != null) return false;
    }
    await restoreNote(uuid);
    return true;
  }

  /// Меняет заголовок/текст живой заметки. Если заметки нет или она
  /// в корзине — ничего не делает. Если значения не изменились,
  /// updateNote сам превратит вызов в «не действие».
  Future<bool> updateIfAlive(
    Uint8List uuid, {
    String? title,
    String? content,
  }) async {
    final note = await findByUuid(uuid);
    if (note == null || note.deletedAt != null) return false;
    await updateNote(uuid, title: title, content: content);
    return true;
  }

  /// Переставляет заметку РОВНО на указанные место и ключ сортировки:
  /// никаких «позиций» и средних значений — точные значения из дневника.
  /// Это «руки» откатчика для отмены перемещений.
  ///
  /// Работает и для заметок из корзины (их место в дереве тоже помним),
  /// но живой заметке нужен живой родитель — иначе она станет невидимкой.
  Future<void> placeNote(
    Uint8List uuid, {
    required String? parentUuid,
    required String sortKey,
  }) {
    return _db.transaction(() async {
      final note = await findByUuid(uuid);
      if (note == null) return; // заметки нет — переставлять нечего

      int? parentId;
      if (parentUuid != null) {
        final parent = await findByUuid(uuidToBytes(parentUuid));
        if (parent == null) {
          throw ArgumentError('Родитель $parentUuid не найден');
        }
        if (parent.deletedAt != null && note.deletedAt == null) {
          throw ArgumentError('Живой заметке нужен живой родитель');
        }
        parentId = parent.id;

        // Защита от колец — та же, что в moveNote.
        // Тип пишем явно с вопросом: курсор означает «заметка или конец
        // цепочки». var угадал бы тип Note (без вопроса) по parent —
        // и тогда присвоить null ниже нельзя.
        Note? cursor = parent;

        while (cursor != null) {
          if (cursor.id == note.id) {
            throw ArgumentError(
              'Нельзя переместить заметку внутрь её самой или потомка',
            );
          }
          cursor = cursor.parentId == null
              ? null
              : await _findById(cursor.parentId!);
        }
      }

      // Уже стоит на этом месте? Не действие.
      if (parentId == note.parentId && sortKey == note.sortKey) return;

      final oldParent = note.parentId == null
          ? null
          : await _findById(note.parentId!);

      await (_db.update(_db.notes)..where((n) => n.id.equals(note.id))).write(
        NotesCompanion(
          parentId: Value(parentId),
          sortKey: Value(sortKey),
          updatedAt: Value(DateTime.now()),
          version: Value(note.version + 1),
        ),
      );

      await _journal(
        opType: OpTypes.move,
        entityUuid: uuid,
        payload: {
          'before': {
            'parentUuid': oldParent == null
                ? null
                : bytesToUuid(oldParent.uuid),
            'sortKey': note.sortKey,
          },
          'after': {'parentUuid': parentUuid, 'sortKey': sortKey},
        },
      );
    });
  }
}

/// Снимок живого дерева: задачи и их параметры одним пакетом.
class TreeSnapshot {
  TreeSnapshot({required this.notes, required this.attrsByNote});

  final List<Note> notes; // все живые задачи
  final Map<int, Map<int, String>> attrsByNote; // id задачи → код → значение
}
