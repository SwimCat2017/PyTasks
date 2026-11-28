// ─────────────────────────────────────────────────────────────────────────
// undo_manager.dart — отмена и повтор действий (Ctrl+Z / Ctrl+Y)
//
// КАК ЭТО РАБОТАЕТ (простыми словами)
//   1. После каждого действия пользователя менеджер спрашивает у
//      дневника (op_journal): «что нового?» — и превращает новые
//      записи в карточки.
//   2. ЗАПИСИ ОДНОГО ДЕЙСТВИЯ имеют общий txId — склеиваются в ОДНУ
//      ГРУППУ = один шаг отмены. Отмена прокручивает карточки группы
//      в обратном порядке, повтор — в прямом.
//   3. Отменённая группа переезжает в стопку «что повторить».
//      Новое действие пользователя выбрасывает её целиком.
//
// Отмена — тоже действие: она записывается в дневник (задел под
// синхронизацию). Чтобы собственные записи откатчика не попали в
// стопку, после каждой отмены они помечаются прочитанными.
// Отмена живёт только в текущем сеансе: при запуске (init) вся
// старая история помечается прочитанной.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart'; // OrderingTerm — «как сортировать»

import '../config.dart';
import '../external/files_state_store.dart';
import '../id/id_codec.dart';
import 'app_database.dart';
import 'note_repository.dart';
import 'review_repository.dart';

class UndoManager {
  // Стор файлов — третий, НЕобязательный параметр: провайдер даёт
  // общую копию на приложение (кэши и будильник оценок — одни), а
  // прежние вызовы из двух аргументов (тесты) получают свой стор над
  // той же базой — файловых записей там не водится.
  UndoManager(this._repo, this._db, [FilesStateStore? filesStore]) {
    _files = filesStore ?? FilesStateStore(_db);
    coalesceWindow = Duration(seconds: coalesceWindowSeconds);
  }

  final NoteRepository _repo;
  final AppDatabase _db;

  /// Состояние внешних файлов (files_states): файловые записи дневника
  /// (оценка, название, описание) откатываются через него — про файлы
  /// NotesRepository не знает.
  late final FilesStateStore _files;

  /// Обзоры (review_repository): карточки отмены обзоров идут через него.
  /// Своего состояния репозиторий не держит — экземпляр на базе.
  late final ReviewRepository _reviews = ReviewRepository(_db);

  /// Окно склейки правок: подряд идущие правки одной заметки в
  /// пределах этого времени — ОДИН шаг отмены. Поле, а не константа:
  /// тестам нужно уметь выключать склейку (Duration.zero).
  late Duration coalesceWindow;

  /// До какой строки дневника мы уже прочитали.
  int _lastSeq = 0;

  final List<UndoGroup> _undoStack = [];
  final List<UndoGroup> _redoStack = [];

  /// Сколько шагов можно отменить/повторить — пригодится кнопкам.
  int get undoDepth => _undoStack.length;
  int get redoDepth => _redoStack.length;
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  /// Вызывается один раз при запуске: вся история ДО этого момента —
  /// из прошлых сеансов, в отмену она не попадает.
  Future<void> init() async {
    _lastSeq = await _maxSeq();
  }

  /// Файловая запись дневника (книги, картинки, свойства файла)?
  /// У таких entityUuid — отпечаток файла (FileFingerprint.key) в UTF-8
  /// байтах, а не UUID заметки (pull() декодирует его строкой), и
  /// откатываются они через FilesStateStore, минуя NoteRepository.
  static bool _isFileOp(String opType) =>
      opType == OpTypes.fileRating ||
      opType == OpTypes.fileTitle ||
      opType == OpTypes.fileDescription;

  /// Выполнить действие пользователя и забрать его след из дневника.
  /// Все записи дневника внутри получают ОДИН txId (репозиторий
  /// ставит его между beginTx/endTx) — при чтении они склеятся в
  /// один шаг отмены: одно действие = один Ctrl+Z.
  Future<T> run<T>(Future<T> Function() action) async {
    _repo.beginTx();
    try {
      final result = await action();
      await pull();
      return result;
    } finally {
      _repo.endTx();
    }
  }

  /// Забирает из дневника новые записи, склеивает по txId в группы
  /// и кладёт в стопку отмены.
  Future<void> pull() async {
    final fresh =
        await (_db.select(_db.opJournal)
              ..where((t) => t.seq.isBiggerThanValue(_lastSeq))
              ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
            .get();
    if (fresh.isEmpty) return;

    var current = <UndoCard>[];
    String? currentTx;
    for (final entry in fresh) {
      final card = UndoCard(
        opType: entry.opType,
        // Файловые записи: entityUuid — ОТПЕЧАТОК файла (UTF-8 байты),
        // а не 16-байтовый UUID заметки. Декодируем строкой, иначе
        // bytesToUuid падает («Ожидалось 16 байт»).
        entityUuid: _isFileOp(entry.opType)
            ? utf8.decode(entry.entityUuid)
            : bytesToUuid(entry.entityUuid),
        payload: jsonDecode(entry.payload) as Map<String, dynamic>,
        createdAt: entry.createdAt,
      );
      if (currentTx != null && entry.txId == currentTx) {
        current.add(card); // та же группа — докладываем
      } else {
        if (current.isNotEmpty) _pushGroup(UndoGroup(current));
        current = [card];
        currentTx = entry.txId;
      }
    }
    if (current.isNotEmpty) _pushGroup(UndoGroup(current));
    _lastSeq = fresh.last.seq;
  }

  void _pushGroup(UndoGroup group) {
    // Склейка правок: одиночная правка одной заметки в пределах окна
    // присоединяется к предыдущей такой же. «Было» — от первой,
    // «стало» — от последней.
    if (group.isSingleUpdate &&
        _undoStack.isNotEmpty &&
        coalesceWindow > Duration.zero) {
      final top = _undoStack.last;
      if (top.isSingleUpdate &&
          top.cards.first.entityUuid == group.cards.first.entityUuid &&
          group.createdAt.difference(top.createdAt) <= coalesceWindow) {
        top.cards.first.mergeWith(group.cards.first);
        return;
      }
    }

    _undoStack.add(group);
    _redoStack.clear(); // новое действие обнуляет «повтор»

    // Стопка не растёт бесконечно: старейшие шаги выпадают.
    while (_undoStack.length > maxUndoSteps) {
      _undoStack.removeAt(0);
    }
  }

  /// Отменить последнее действие. false — если отменять нечего.
  Future<bool> undo() async {
    if (_undoStack.isEmpty) return false;
    final group = _undoStack.removeLast();
    for (final card in group.cards.reversed) {
      await card.undo(_repo, _files, _reviews);
    }
    _redoStack.add(group);
    _lastSeq = await _maxSeq(); // собственные следы — мимо стопки
    return true;
  }

  /// Повторить последнее отменённое действие. false — если нечего.
  Future<bool> redo() async {
    if (_redoStack.isEmpty) return false;
    final group = _redoStack.removeLast();
    for (final card in group.cards) {
      await card.redo(_repo, _files, _reviews);
    }
    _undoStack.add(group);
    _lastSeq = await _maxSeq();
    return true;
  }

  /// Номер последней строки дневника (0 — дневник пуст).
  Future<int> _maxSeq() async {
    final last =
        await (_db.select(_db.opJournal)
              ..orderBy([(t) => OrderingTerm.desc(t.seq)])
              ..limit(1))
            .getSingleOrNull();
    return last?.seq ?? 0;
  }
}

/// Один шаг отмены: записи дневника одного действия пользователя
/// (общий txId). Из одной записи — выглядит как прежняя карточка.
class UndoGroup {
  UndoGroup(this.cards);

  final List<UndoCard> cards;

  bool get isSingleUpdate =>
      cards.length == 1 && cards.first.opType == OpTypes.update;

  DateTime get createdAt => cards.first.createdAt;
}

/// Карточка отмены: одна атомарная операция из дневника и умение
/// выполнить её наоборот. Хранит uuid строкой — так карточки легко
/// сравнивать при склейке. У файловых операций (книги, картинки,
/// свойства файла) вместо uuid — отпечаток файла (см.
/// UndoManager._isFileOp); склейка их не касается
/// (склеиваются только одиночные update заметок).
class UndoCard {
  UndoCard({
    required this.opType,
    required this.entityUuid,
    required this.payload,
    required this.createdAt,
  });

  final String opType; // create / update / move / delete / restore / ...
  final String entityUuid;
  Map<String, dynamic> payload; // содержимое записи дневника
  DateTime createdAt; // сдвигается вперёд при склейке

  /// Склейка правок: «стало» берём от новой карточки, «было» остаётся.
  void mergeWith(UndoCard next) {
    payload['after'] = next.payload['after'];
    createdAt = next.createdAt;
  }

  Uint8List get _uuid => uuidToBytes(entityUuid);

  /// Выполнить обратное действие.
  Future<void> undo(
    NoteRepository repo,
    FilesStateStore files,
    ReviewRepository reviews,
  ) async {
    switch (opType) {
      case OpTypes.create:
        {
          await repo.deleteIfAlive(_uuid, withSubtree: true);
          break;
        }
      case OpTypes.update:
        {
          final before = payload['before'] as Map<String, dynamic>;
          await repo.updateIfAlive(
            _uuid,
            title: before['title'] as String?,
            content: before['content'] as String?,
          );
          break;
        }
      case OpTypes.move:
        {
          final before = payload['before'] as Map<String, dynamic>;
          await repo.placeNote(
            _uuid,
            parentUuid: before['parentUuid'] as String?,
            sortKey: before['sortKey'] as String,
          );
          break;
        }
      case OpTypes.delete:
        {
          for (final u in (payload['uuids'] as List<dynamic>)) {
            await repo.restoreIfDeleted(uuidToBytes(u as String));
          }
          break;
        }
      case OpTypes.restore:
        {
          await repo.deleteIfAlive(_uuid, withSubtree: true);
          break;
        }
      case OpTypes.attr:
        {
          final fieldCode = payload['fieldCode'] as int;
          await repo.applyNoteAttr(
            _uuid,
            fieldCode,
            payload['before'] as String?,
          );
          break;
        }
      case OpTypes.check:
        {
          await repo.setDone(_uuid, done: false);
          break;
        }
      case OpTypes.uncheck:
        {
          await repo.setDone(_uuid, done: true);
          break;
        }
      case OpTypes.habitMark:
      case OpTypes.habitUnmark:
        {
          // Вернуть «было»: null — отметки не было (удалить строку).
          final date = DateTime.parse(payload['date'] as String);
          await repo.setCompletion(
            _uuid,
            date,
            payload['before'] as int?,
          );
          break;
        }
      case OpTypes.fileRating:
      case OpTypes.fileTitle:
      case OpTypes.fileDescription:
        {
          // Файлы (книги, картинки, свойства): вернуть «было» ПО
          // ОТПЕЧАТКУ — файл мог переехать между действием и отменой
          // (entityUuid тут — отпечаток файла, не uuid заметки, потому
          // NotesRepository не годится).
          await files.applyFileOp(opType, payload, inverse: true);
          break;
        }
      case OpTypes.reviewCreate:
        {
          // Создание обзора отменяется мягким удалением (блоки целы —
          // повтор вернёт обзор целиком).
          await reviews.deleteIfAlive(_uuid);
          break;
        }
      case OpTypes.reviewUpdate:
        {
          // Одно сохранение — одна карточка: возвращаем состояние
          // обзора ЦЕЛИКОМ (тип, дата, блоки и их порядок).
          await reviews.applyState(
            _uuid,
            ReviewState.fromJson(payload['before']),
          );
          break;
        }
      case OpTypes.reviewDelete:
        {
          await reviews.restoreIfDeleted(_uuid);
          break;
        }
      case OpTypes.reviewRestore:
        {
          await reviews.deleteIfAlive(_uuid);
          break;
        }
    }
  }

  /// Повторить действие ещё раз.
  Future<void> redo(
    NoteRepository repo,
    FilesStateStore files,
    ReviewRepository reviews,
  ) async {
    switch (opType) {
      case OpTypes.create:
        {
          await repo.restoreIfDeleted(_uuid);
          break;
        }
      case OpTypes.update:
        {
          final after = payload['after'] as Map<String, dynamic>;
          await repo.updateIfAlive(
            _uuid,
            title: after['title'] as String?,
            content: after['content'] as String?,
          );
          break;
        }
      case OpTypes.move:
        {
          final after = payload['after'] as Map<String, dynamic>;
          await repo.placeNote(
            _uuid,
            parentUuid: after['parentUuid'] as String?,
            sortKey: after['sortKey'] as String,
          );
          break;
        }
      case OpTypes.delete:
        {
          final first = (payload['uuids'] as List<dynamic>).first as String;
          await repo.deleteIfAlive(uuidToBytes(first), withSubtree: true);
          break;
        }
      case OpTypes.restore:
        {
          await repo.restoreIfDeleted(_uuid);
          break;
        }
      case OpTypes.attr:
        {
          final fieldCode = payload['fieldCode'] as int;
          await repo.applyNoteAttr(
            _uuid,
            fieldCode,
            payload['after'] as String?,
          );
          break;
        }
      case OpTypes.check:
        {
          await repo.setDone(_uuid, done: true);
          break;
        }
      case OpTypes.uncheck:
        {
          await repo.setDone(_uuid, done: false);
          break;
        }
      case OpTypes.habitMark:
      case OpTypes.habitUnmark:
        {
          // Повторить «стало»: null — отметку снова убрать.
          final date = DateTime.parse(payload['date'] as String);
          await repo.setCompletion(
            _uuid,
            date,
            payload['after'] as int?,
          );
          break;
        }
      case OpTypes.fileRating:
      case OpTypes.fileTitle:
      case OpTypes.fileDescription:
        {
          // Файлы (книги, картинки, свойства): применить «стало» по
          // отпечатку (повтор/синхронизация).
          await files.applyFileOp(opType, payload, inverse: false);
          break;
        }
      case OpTypes.reviewCreate:
        {
          await reviews.restoreIfDeleted(_uuid);
          break;
        }
      case OpTypes.reviewUpdate:
        {
          await reviews.applyState(
            _uuid,
            ReviewState.fromJson(payload['after']),
          );
          break;
        }
      case OpTypes.reviewDelete:
        {
          await reviews.deleteIfAlive(_uuid);
          break;
        }
      case OpTypes.reviewRestore:
        {
          await reviews.restoreIfDeleted(_uuid);
          break;
        }
    }
  }
}