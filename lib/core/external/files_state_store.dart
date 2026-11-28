// ─────────────────────────────────────────────────────────────────────────
// files_state_store.dart — состояние внешних файлов: чтение и запись
//
// Одна строка files_states — один файл. ИДЕНТИЧНОСТЬ — ОТПЕЧАТОК файла
// (FileFingerprint.key «размер:SHA-256 головы 64 КБ», core/external/
// file_fingerprint.dart): он не зависит ни от имени, ни от папки, ни от
// типа файла — картинка, книга, pdf узнаются одинаково. Файл переехал,
// переименован или скопирован — состояние находится по отпечатку.
// Ключ («алиас/подпуть/имя.txt») — первичный в таблице, но
// ИНФОРМАЦИОННЫЙ: последний путь, где файл видели; обновляется при
// открытии. Поиск свойств, оценки и позиции чтения идёт по отпечатку.
//
// Отпечаток хранится в существующей колонке fileHash (схема не меняется:
// schemaVersion остаётся 7). Старые строки с текстовым хэшем больше не
// находятся — потеря данных принята (согласовано, решение 7 плана).
//
// Позиция чтения — «фоновое» состояние: пишется ЧАСТО и МОЛЧА (каждое
// листание читалки), БЕЗ дневника — отменять листание нечем и незачем.
// Оценка-звёзды, название и описание — редкие осознанные действия: через
// op_journal, один Ctrl+Z (запись — в той же транзакции, что и изменение).
//
// Читалка не знает ни про шлюз, ни про алиасы: ей дают замыкание
// «ключ → текст» и замыкание «отпечаток файла». Этот стор — только про
// таблицу и настройки читалки.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;

import '../db/app_database.dart';
import '../id/id_codec.dart';

// ── Ключ ───────────────────────────────────────────────────────────────────

/// Ключ файла: «алиас/подпуть/имя.txt». Прямые слэши, сегменты без
/// пробелов по краям, пустых сегментов нет. Похоже на normalizeExternalFolder
/// (external_ref.dart), но тут — путь ДО ФАЙЛА, поэтому своя функция:
/// семантика «папка или файл» у той нам неизвестна и копировать её рискованно.
String normalizeFileKey(String alias, String subpath, String fileName) {
  final raw = '$alias/$subpath/$fileName';
  final parts = raw
      .split('/')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  return parts.join('/');
}

// ── Мелкие модели ───────────────────────────────────────────────────────────

// (Класс ReaderPrefs удалён: настройки читалки теперь живут в
// ReaderSettings (core/reader/reader_settings.dart) — единое место
// правды, ключи reader.*. См. state/reader_settings.dart.)

/// Разобранный stateJson: позиция и кэши. Мусор в JSON → нули: чтение
/// не ломается, книга просто открывается с начала.
class FileReading {
  const FileReading({this.pos = 0, this.frac = 0.0, this.updatedAt});

  /// Позиция чтения: символ с начала текста.
  final int pos;

  /// Кэш доли прочитанного (0..1) — строке списка не пересчитывать.
  final double frac;

  /// Когда позиция обновлялась (ISO-строкой в JSON).
  final DateTime? updatedAt;
}

/// Разбор stateJson строки files_states (терпимо к мусору).
FileReading fileReadingOf(FileState row) {
  try {
    final m = jsonDecode(row.stateJson);
    if (m is Map<String, dynamic>) {
      return FileReading(
        pos: (m['pos'] as num?)?.toInt() ?? 0,
        frac: ((m['frac'] as num?) ?? 0).toDouble(),
        updatedAt: DateTime.tryParse(m['upd'] as String? ?? ''),
      );
    }
  } catch (_) {
    // битый JSON — читаем с начала, базу не лечим здесь
  }
  return const FileReading();
}

// ── Сам стор ────────────────────────────────────────────────────────────────

class FilesStateStore {
  FilesStateStore(this._db);

  final AppDatabase _db;

  // ── Кэш оценок для списков (синхронизация по отпечатку) ────────────────

  /// Версия оценок: +1 при каждом изменении (правка в просмотре/читалке,
  /// свойства, отмена/повтор, синхронизация). Строки списков слушают и
  /// перерисовывают звёзды, базу не перечитывая.
  final ValueNotifier<int> ratingsRevision = ValueNotifier(0);

  /// fileKey → отпечаток (кэш сеанса). Заполняют открытие файла
  /// (openFile) и запрос оценки строкой списка (ratingFor): файл в
  /// нескольких местах — отпечаток один, оценка одна.
  final Map<String, String> _fingerprintByKey = {};

  /// отпечаток → оценка (кэш сеанса): правка в любом месте меняет все
  /// строки.
  final Map<String, int> _ratingByFingerprint = {};

  /// Незавершённые чтения отпечатка: защита от двойного чтения головы
  /// одного файла (один файл в двух списках, раскрытых одновременно).
  final Map<String, Future<String?>> _fingerprintReads = {};

  Future<FileState?> _byKeyRow(String fileKey) async {
    final query = _db.select(_db.filesStates)
      ..where((t) => t.fileKey.equals(fileKey));
    return query.getSingleOrNull();
  }

  // ── Поиск ───────────────────────────────────────────────────────────────

  /// Строка по ключу — для СПИСКА (быстро, без чтения файла и головы).
  /// Файл переехал, но ещё не открывался — строка ещё под старым ключом;
  /// после первого открытия ключ догонит реальность.
  Future<FileState?> byKey(String fileKey) => _byKeyRow(fileKey);

  /// Строки по ключам ПАЧКОЙ — один запрос на папку: панель менеджера
  /// показывает звёзды существующих строк, не читая головы файлов.
  Future<Map<String, FileState>> byKeys(Iterable<String> fileKeys) async {
    final keys = fileKeys.toSet().toList();
    if (keys.isEmpty) return const {};
    final rows = await (_db.select(_db.filesStates)
          ..where((t) => t.fileKey.isIn(keys)))
        .get();
    return {for (final r in rows) r.fileKey: r};
  }

  /// Названия из свойств для пачки ключей: fileKey → title (null — не
  /// задано). Один запрос; используется подписями превью в строке списка
  /// и блоке «Закреплено» — файлы без картинки подписываются названием.
  Future<Map<String, String?>> titlesOf(Iterable<String> fileKeys) async {
    final rows = await byKeys(fileKeys);
    return {
      for (final e in rows.entries) e.key: e.value.title,
    };
  }

  /// Строка по отпечатку (последняя по updatedAt — на случай дублей от
  /// будущей синхронизации: по построению строка одна, дубль — аномалия).
  Future<FileState?> byHash(String fileFingerprint) async {
    final query = _db.select(_db.filesStates)
      ..where((t) => t.fileHash.equals(fileFingerprint))
      ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])
      ..limit(1);
    return query.getSingleOrNull();
  }

  /// Оценка файла ДЛЯ СПИСКА — по отпечатку, не по пути. Файл в
  /// нескольких местах («копия», «переехал») — оценка одна; поменяли в
  /// одном месте — строки во всех местах покажут новую. Отпечаток ещё не
  /// спрошен — он читается замыканием (шлюз остаётся снаружи: здесь
  /// только таблица), строка ищется по отпечатку. Кэш сеанса:
  /// fileKey → отпечаток, отпечаток → оценка. Не читается — 0, и до конца
  /// сеанса не перечитываем (листинг не должен долбить шлюз).
  Future<int> ratingFor(
    String fileKey,
    Future<String?> Function(String fileKey) fingerprintOf,
  ) async {
    final known = _fingerprintByKey[fileKey];
    if (known != null) return _ratingByFingerprint[known] ?? 0;
    var pending = _fingerprintReads[fileKey];
    if (pending == null) {
      pending = fingerprintOf(fileKey);
      _fingerprintReads[fileKey] = pending;
    }
    String? fingerprint;
    try {
      fingerprint = await pending;
    } finally {
      _fingerprintReads.remove(fileKey);
    }
    if (fingerprint == null || fingerprint.isEmpty) {
      _fingerprintByKey[fileKey] = ''; // «не читается» — тоже результат
      return 0;
    }
    _fingerprintByKey[fileKey] = fingerprint;
    final row = await byHash(fingerprint);
    final v = row?.rating ?? 0;
    _ratingByFingerprint[fingerprint] = v;
    return v;
  }

  /// Оценка из кэша — синхронно: для перерисовки строк по ratingsRevision
  /// и для «спрошенное не переспрашивать». fileKey не спрошен или файл не
  /// читается — 0 (звёзд нет).
  int ratingOfCached(String fileKey) =>
      _ratingByFingerprint[_fingerprintByKey[fileKey] ?? ''] ?? 0;

  // ── Открытие: разрешение «кто это» ─────────────────────────────────────

  /// Открытие файла. [fileHash] — ОТПЕЧАТОК файла (FileFingerprint.key),
  /// не хэш текста: картинка и pdf узнаются так же, как книга. Порядок
  /// разрешения:
  ///
  /// 1. ПО ОТПЕЧАТКУ — содержимое уже знакомо, где бы файл ни лежал
  ///    сейчас. Ключ строки отличается — файл переехал (или открыли
  ///    копию): строка СЛЕДУЕТ за последним путём. Путь занят чужой
  ///    строкой — ОБМЕН ключами через временный NUL-ключ: обе строки
  ///    сохраняют состояние, чужая поправит ключ при своём следующем
  ///    открытии. Так «одинаковых книг несколько» живут одной строкой —
  ///    название и оценка одни на все копии («последнее найденное»,
  ///    согласовано).
  /// 2. ПО КЛЮЧУ — путь тот же, содержимое ДРУГОЕ: «новая книга на старой
  ///    полке». Название и оценка остаются (их берегли для полки),
  ///    позиция чтения — заново.
  /// 3. НИ ТО НИ ТО — новый файл, новая строка.
  Future<FileState> openFile({
    required String fileKey,
    required String fileHash,
  }) async {
    final resolved = await _db.transaction(() async {
      final now = DateTime.now();

      // 1. По хэшу.
      final byHash = await (_db.select(_db.filesStates)
            ..where((t) => t.fileHash.equals(fileHash)))
          .get();
      if (byHash.isNotEmpty) {
        // Дубль с тем же хэшем (аномалия будущей синхронизации) — берём
        // последнюю и ключи не разводим: дешевле, чем чинить дубли здесь.
        byHash.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        final row = byHash.first;
        if (row.fileKey != fileKey) {
          final occupant = await _byKeyRow(fileKey);
          if (occupant != null && occupant.fileHash != fileHash) {
            // Обмен: наша строка → NUL-ключ, заниматель → её старый ключ,
            // наша строка → fileKey. Всё в одной транзакции.
            final tmp = '\u0000$fileKey';
            await (_db.update(_db.filesStates)
                  ..where((t) => t.fileHash.equals(fileHash)))
                .write(FilesStatesCompanion(fileKey: Value(tmp)));
            await (_db.update(_db.filesStates)
                  ..where((t) => t.fileKey.equals(fileKey)))
                .write(FilesStatesCompanion(fileKey: Value(row.fileKey)));
            await (_db.update(_db.filesStates)
                  ..where((t) => t.fileKey.equals(tmp)))
                .write(FilesStatesCompanion(
              fileKey: Value(fileKey),
              updatedAt: Value(now),
            ));
          } else {
            await (_db.update(_db.filesStates)
                  ..where((t) => t.fileHash.equals(fileHash)))
                .write(FilesStatesCompanion(
              fileKey: Value(fileKey),
              updatedAt: Value(now),
            ));
          }
          return await _byKeyRow(fileKey) ?? row;
        }
        return row;
      }

      // 2. По ключу: содержимое на этом пути сменилось.
      final byKey = await _byKeyRow(fileKey);
      if (byKey != null) {
        await (_db.update(_db.filesStates)
              ..where((t) => t.fileKey.equals(fileKey)))
            .write(FilesStatesCompanion(
          fileHash: Value(fileHash),
          stateJson: Value('{}'), // новая книга — с начала
          updatedAt: Value(now),
        ));
        return await _byKeyRow(fileKey) ?? byKey;
      }

      // 3. Новый файл.
      await _db.into(_db.filesStates).insert(
            FilesStatesCompanion.insert(
              fileKey: fileKey,
              fileHash: fileHash,
              createdAt: now,
              updatedAt: now,
            ),
          );
      return (await _byKeyRow(fileKey))!;
    });
    // Открытие пополняет кэш списков: fileKey → отпечаток, отпечаток →
    // оценка. Строка показывает звёзды без чтения файла (пока содержимое
    // то же), а файл в нескольких местах синхронизирован сразу.
    _fingerprintByKey[fileKey] = fileHash;
    _ratingByFingerprint[fileHash] = resolved.rating;
    return resolved;
  }

  // ── Позиция чтения (без журнала) ───────────────────────────────────────

  /// Позиция: символ с начала + кэш доли прочитанного + момент. Пишется
  /// при КАЖДОМ листании читалки и при её закрытии — миниатюрный UPDATE
  /// без записи дневника: дешевле риска «читал, закрыл, открыл — а книга
  /// на старом месте». Поиск строки — ПО ОТПЕЧАТКУ ([fileFingerprint]),
  /// если он известен: файл мог переехать между открытием и записью
  /// позиции (другое окно/устройство), ключ уже чужой, а отпечаток тот
  /// же. Строки нет — пишем и её (с отпечатком, если он есть).
  Future<void> savePosition(
    String fileKey, {
    required int position,
    required int totalChars,
    String? fileFingerprint,
  }) async {
    var frac = 0.0;
    if (totalChars > 0) {
      frac = position / totalChars;
      if (frac < 0) frac = 0;
      if (frac > 1) frac = 1;
    }
    final now = DateTime.now();
    final state = jsonEncode({
      'pos': position,
      'frac': frac,
      'upd': now.toIso8601String(),
    });
    final fingerprint = (fileFingerprint ?? '').trim();
    var written = 0;
    if (fingerprint.isNotEmpty) {
      written = await (_db.update(_db.filesStates)
            ..where((t) => t.fileHash.equals(fingerprint)))
          .write(FilesStatesCompanion(
        stateJson: Value(state),
        updatedAt: Value(now),
      ));
    }
    if (written == 0) {
      written = await (_db.update(_db.filesStates)
            ..where((t) => t.fileKey.equals(fileKey)))
          .write(FilesStatesCompanion(
        stateJson: Value(state),
        updatedAt: Value(now),
      ));
    }
    if (written == 0) {
      await _db.into(_db.filesStates).insert(
            FilesStatesCompanion.insert(
              fileKey: fileKey,
              fileHash: fingerprint, // пусто — отпечаток придёт открытием
              stateJson: Value(state),
              createdAt: now,
              updatedAt: now,
            ),
          );
    }
  }

  // ── Оценка, название и описание (с журналом) ───────────────────────────

  /// Оценка звёздами 0–5. Изменение и запись дневника — одной транзакцией
  /// (как у заметок): один Ctrl+Z. entityUuid — отпечаток файла (UTF-8
  /// байты): файл переехал между оценкой и отменой — отмена всё равно его
  /// найдёт. После транзакции — кэш и побудка слушателей: файл может быть
  /// показан строками в нескольких местах — звёзды меняются везде сразу.
  /// Строка ищется по ключу: вызывающий открывает файл до правки, и ключ
  /// строки к этому моменту уже отражает реальный путь (openFile).
  Future<void> setRating(String fileKey, int value) async {
    var v = value;
    if (v < 0) v = 0;
    if (v > 5) v = 5;
    String? fingerprint;
    var applied = false;
    await _db.transaction(() async {
      final row = await _byKeyRow(fileKey);
      if (row == null || row.rating == v) return; // не изменение — не действие
      fingerprint = row.fileHash;
      applied = true;
      await (_db.update(_db.filesStates)
            ..where((t) => t.fileKey.equals(fileKey)))
          .write(FilesStatesCompanion(
        rating: Value(v),
        updatedAt: Value(DateTime.now()),
      ));
      await _writeFileOp(OpTypes.fileRating, row, row.rating, v);
    });
    final h = fingerprint;
    if (!applied || h == null) return;
    _ratingByFingerprint[h] = v;
    ratingsRevision.value++;
  }

  /// Правленное название (null/пустое — показывать имя файла).
  /// Тоже осознанное действие: через журнал, отменяется.
  Future<void> setTitle(String fileKey, String? value) async {
    final trimmed = (value ?? '').trim();
    final v = trimmed.isEmpty ? null : trimmed;
    await _db.transaction(() async {
      final row = await _byKeyRow(fileKey);
      if (row == null) return;
      if ((row.title ?? '') == (v ?? '')) return; // не изменение — не действие
      await (_db.update(_db.filesStates)
            ..where((t) => t.fileKey.equals(fileKey)))
          .write(FilesStatesCompanion(
        title: Value(v),
        updatedAt: Value(DateTime.now()),
      ));
      await _writeFileOp(OpTypes.fileTitle, row, row.title, v);
    });
  }

  /// Название, описание и оценка ОДНОЙ операцией (экран свойств файла
  /// сохраняет всё сразу): изменения — в одной транзакции, записи
  /// дневника — с общим txId, один Ctrl+Z на все три поля. Аргументы —
  /// желаемые значения (null = имени файла / описания нет; оценка 0–5,
  /// null = не трогать); записи пишутся только для полей, отличающихся
  /// от текущих. Строки нет — не действие (экран свойств заводит
  /// строку открытием до сохранения). Оценка менялась — кэш списков и
  /// побудка слушателей, как в setRating: файл может быть показан
  /// строками в нескольких местах.
  Future<void> setFileProps(
    String fileKey, {
    required String? title,
    required String? description,
    int? rating,
  }) async {
    final newTitle = _nullIfBlank(title);
    final newDesc = _nullIfBlank(description);
    // -1 = «не трогать» (rating null): sentinel, чтобы не таскать
    // nullable внутрь замыкания транзакции.
    var stars = -1;
    if (rating != null) {
      stars = rating < 0 ? 0 : (rating > 5 ? 5 : rating);
    }
    final tx = bytesToBase32(newIdBytes());
    String? ratingFingerprint;
    await _db.transaction(() async {
      final row = await _byKeyRow(fileKey);
      if (row == null) return;
      if ((row.title ?? '') != (newTitle ?? '')) {
        await (_db.update(_db.filesStates)
              ..where((t) => t.fileKey.equals(fileKey)))
            .write(FilesStatesCompanion(
          title: Value(newTitle),
          updatedAt: Value(DateTime.now()),
        ));
        await _writeFileOp(
          OpTypes.fileTitle, row, row.title, newTitle, txId: tx,
        );
      }
      if ((row.description ?? '') != (newDesc ?? '')) {
        await (_db.update(_db.filesStates)
              ..where((t) => t.fileKey.equals(fileKey)))
            .write(FilesStatesCompanion(
          description: Value(newDesc),
          updatedAt: Value(DateTime.now()),
        ));
        await _writeFileOp(
          OpTypes.fileDescription, row, row.description, newDesc, txId: tx,
        );
      }
      if (stars >= 0 && row.rating != stars) {
        ratingFingerprint = row.fileHash;
        await (_db.update(_db.filesStates)
              ..where((t) => t.fileKey.equals(fileKey)))
            .write(FilesStatesCompanion(
          rating: Value(stars),
          updatedAt: Value(DateTime.now()),
        ));
        await _writeFileOp(
          OpTypes.fileRating, row, row.rating, stars, txId: tx,
        );
      }
    });
    // Оценка изменилась — кэш и побудка списков (как в setRating).
    final h = ratingFingerprint;
    if (h != null) {
      _ratingByFingerprint[h] = stars;
      ratingsRevision.value++;
    }
  }

  /// Пустое или из одних пробелов — null («нет значения»); иначе тримнутое.
  static String? _nullIfBlank(String? value) {
    final trimmed = (value ?? '').trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _writeFileOp(
    String opType,
    FileState row,
    Object? from,
    Object? to, {
    String? txId,
  }) async {
    await _db.into(_db.opJournal).insert(
          OpJournalCompanion.insert(
            // ВНИМАНИЕ (точка интеграции): deviceId в дневнике — байты
            // base32-строки из settings. Если note_repository кодирует
            // иначе (файла под рукой нет) — поправить ТОЛЬКО эту строку,
            // формат должен совпадать с записями заметок.
            deviceId: base32ToBytes(await _db.deviceId()),
            opType: opType,
            entityUuid: Uint8List.fromList(utf8.encode(row.fileHash)),
            payload: Value(jsonEncode({
              'key': row.fileKey,
              'hash': row.fileHash,
              'from': from,
              'to': to,
            })),
            txId: txId ?? bytesToBase32(newIdBytes()),
            createdAt: DateTime.now(),
          ),
        );
  }

  /// Применить файловую запись дневника: ОТМЕНА (inverse: true — вернуть
  /// «было») или ПОВТОР/СИНХРОНИЗАЦИЯ (inverse: false — применить «стало»).
  /// По ОТПЕЧАТКУ, не по ключу: файл мог переехать между действием и
  /// отменой. Своих записей в журнал НЕ пишет: компенсирующую запись
  /// дневника пишет стек отмены своим обычным порядком (как для заметок).
  Future<void> applyFileOp(
    String opType,
    Map<String, dynamic> payload, {
    required bool inverse,
  }) async {
    final fingerprint = payload['hash'];
    if (fingerprint is! String || fingerprint.isEmpty) return;
    final value = inverse ? payload['from'] : payload['to'];
    final now = DateTime.now();
    switch (opType) {
      case OpTypes.fileRating:
        var v = value is int ? value : 0;
        if (v < 0) v = 0;
        if (v > 5) v = 5;
        await (_db.update(_db.filesStates)
              ..where((t) => t.fileHash.equals(fingerprint)))
            .write(FilesStatesCompanion(rating: Value(v), updatedAt: Value(now)));
        // Отмена/повтор/синхронизация оценки: обновить кэш и разбудить
        // списки — Ctrl+Z перерисовывает звёзды при открытом списке.
        _ratingByFingerprint[fingerprint] = v;
        ratingsRevision.value++;
      case OpTypes.fileTitle:
        final v = value is String ? value : null; // null = имя файла
        await (_db.update(_db.filesStates)
              ..where((t) => t.fileHash.equals(fingerprint)))
            .write(FilesStatesCompanion(title: Value(v), updatedAt: Value(now)));
      case OpTypes.fileDescription:
        final v = value is String ? value : null; // null = описания нет
        await (_db.update(_db.filesStates)
              ..where((t) => t.fileHash.equals(fingerprint)))
            .write(
              FilesStatesCompanion(
                description: Value(v),
                updatedAt: Value(now),
              ),
            );
    }
  }

  // (Настройки читалки переехали в ReaderSettingsNotifier —
  // state/reader_settings.dart. Ключи reader.font/reader.bionic
  // больше не используются: единое место правды — reader.* в
  // ReaderSettings. Согласовано 2026-11-18.)
}
