// Проверки files_state_store: ключ и ОТПЕЧАТОК файла (идентичность),
// разрешение файла при открытии (переезд, копия, обмен ключами),
// позиция БЕЗ журнала (по отпечатку), оценка и название ЧЕРЕЗ журнал,
// пачка ключей для панели менеджера.

import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/external/external_gateway.dart'
    show FakeFolderGateway;
import 'package:py_tasks2/core/external/file_fingerprint.dart';
import 'package:py_tasks2/core/external/files_state_store.dart';

void main() {
  late AppDatabase db;
  late FilesStateStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = FilesStateStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> journalCount() async {
    final rows = await db.select(db.opJournal).get();
    return rows.length;
  }

  group('ключ и отпечаток', () {
    test('normalizeFileKey: прямые слэши, без пустых сегментов', () {
      expect(normalizeFileKey('books', '/классика/', 'война.txt'),
          'books/классика/война.txt');
      expect(normalizeFileKey(' a ', ' // ', ' b.txt '), 'a/b.txt');
      expect(normalizeFileKey('alias', '', 'name.txt'), 'alias/name.txt');
    });

    test('отпечаток один на файл в любом месте и любом типе', () async {
      // Один и тот же файл лежит в двух папках: отпечаток один.
      final head = List<int>.generate(100, (i) => i);
      final gateway = FakeFolderGateway(
        files: {'/books/a/x.txt': head, '/archive/x.txt': head},
      );
      final a = await gateway.fingerprintOf('/books/a/x.txt');
      final b = await gateway.fingerprintOf('/archive/x.txt');
      expect(a, isNotNull);
      expect(a!.key, b!.key);
      // И это ровно тот отпечаток, что считается по байтам напрямую.
      expect(
        a.key,
        FileFingerprint.fromHead(size: head.length, head: head).key,
      );
    });

    test('другой размер/содержимое — другой отпечаток', () async {
      final gateway = FakeFolderGateway(
        files: {
          '/a.txt': 'hello'.codeUnits,
          '/b.txt': 'hello!'.codeUnits,
        },
      );
      final a = await gateway.fingerprintOf('/a.txt');
      final b = await gateway.fingerprintOf('/b.txt');
      expect(a!.key, isNot(b!.key));
    });
  });

  group('открытие: разрешение «кто это»', () {
    test('новый файл — новая строка с дефолтами', () async {
      final row = await store.openFile(
        fileKey: 'books/x.txt',
        fileHash: 'h1',
      );
      expect(row.fileKey, 'books/x.txt');
      expect(row.fileHash, 'h1');
      expect(row.rating, 0);
      expect(row.title, isNull);
    });

    test('повторное открытие — та же строка, не дубль', () async {
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'h1');
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'h1');
      final rows = await db.select(db.filesStates).get();
      expect(rows.length, 1);
    });

    test('файл переехал: строка следует за новым путём', () async {
      await store.openFile(fileKey: 'old/dir/x.txt', fileHash: 'h1');
      await store.setRating('old/dir/x.txt', 5);
      await store.savePosition('old/dir/x.txt', position: 777, totalChars: 9000);

      // Тот же отпечаток по новому пути: состояние уехало вместе с файлом.
      final row = await store.openFile(fileKey: 'new/dir/y.txt', fileHash: 'h1');
      expect(row.fileKey, 'new/dir/y.txt'); // ключ догнал реальность
      expect(row.rating, 5); // оценка при переезде не теряется

      final old = await store.byKey('old/dir/x.txt');
      expect(old, isNull); // старого ключа больше нет
      final all = await db.select(db.filesStates).get();
      expect(all.length, 1); // и строка по-прежнему одна
    });

    test('переехал в ДРУГУЮ папку — свойства, рейтинг и позиция на месте',
        () async {
      // Файл на диске и его отпечаток — через шлюз (как в жизни).
      final bytes = 'книга целиком, тысячи знаков'.codeUnits;
      final gateway = FakeFolderGateway(
        files: {'/shelf/a.txt': bytes},
      );
      final fpBefore = (await gateway.fingerprintOf('/shelf/a.txt'))!.key;
      const keyBefore = 'books/shelf/a.txt';
      await store.openFile(fileKey: keyBefore, fileHash: fpBefore);
      await store.setFileProps(
        keyBefore,
        title: 'Война и мир',
        description: 'эпопея',
        rating: 4,
      );
      await store.savePosition(
        keyBefore,
        position: 1234,
        totalChars: bytes.length,
        fileFingerprint: fpBefore,
      );

      // Файл перенесли в другую папку (содержимое не изменилось).
      final moved = FakeFolderGateway(
        files: {'/archive/2026/b.txt': bytes},
      );
      final fpAfter = (await moved.fingerprintOf('/archive/2026/b.txt'))!.key;
      expect(fpAfter, fpBefore); // отпечаток тот же — это тот же файл

      const keyAfter = 'books/archive/2026/b.txt';
      final row = await store.openFile(fileKey: keyAfter, fileHash: fpAfter);
      expect(row.fileKey, keyAfter);
      expect(row.title, 'Война и мир');
      expect(row.description, 'эпопея');
      expect(row.rating, 4);
      expect(fileReadingOf(row).pos, 1234); // позиция чтения тоже нашлась
    });

    test('копия на другом пути: одна строка, последний путь побеждает',
        () async {
      await store.openFile(fileKey: 'a/x.txt', fileHash: 'h');
      await store.setTitle('a/x.txt', 'Одно название на все копии');

      // Открыли ту же книгу в другом месте: строка та же, ключ — новый.
      final row = await store.openFile(fileKey: 'b/y.txt', fileHash: 'h');
      expect(row.title, 'Одно название на все копии');
      expect((await db.select(db.filesStates).get()).length, 1);
    });

    test('обмен ключами: обе строки сохраняют состояние', () async {
      // A живёт по ключу kA, B — по kB; A «переезжает» на kB.
      await store.openFile(fileKey: 'kA', fileHash: 'hA');
      await store.setRating('kA', 5);
      await store.openFile(fileKey: 'kB', fileHash: 'hB');
      await store.setRating('kB', 1);

      final row = await store.openFile(fileKey: 'kB', fileHash: 'hA');

      // A теперь на kB со своей оценкой…
      expect(row.fileHash, 'hA');
      expect(row.rating, 5);
      // …а B не потерялась: переехала на освободившийся kA со своей.
      final b = await store.byKey('kA');
      expect(b, isNotNull);
      expect(b!.fileHash, 'hB');
      expect(b.rating, 1);
      expect((await db.select(db.filesStates).get()).length, 2);
    });

    test('тот же путь, другое содержимое — «новая книга на полке»',
        () async {
      await store.openFile(fileKey: 'shelf/x.txt', fileHash: 'old');
      await store.setRating('shelf/x.txt', 4);
      await store.setTitle('shelf/x.txt', 'Любимая полка');
      await store.savePosition('shelf/x.txt', position: 500, totalChars: 1000);

      final row = await store.openFile(fileKey: 'shelf/x.txt', fileHash: 'new');
      expect(row.fileHash, 'new'); // содержимое сменилось
      expect(row.rating, 4); // но оценку и название берегли для полки
      expect(row.title, 'Любимая полка');
      expect(row.stateJson, '{}'); // а читать — заново
    });
  });

  group('позиция: часто и молча, БЕЗ журнала', () {
    test('savePosition пишет pos/frac/upd и не трогает журнал', () async {
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'h');
      await store.savePosition('books/x.txt', position: 123, totalChars: 456);

      final row = await store.byKey('books/x.txt');
      final reading = fileReadingOf(row!);
      expect(reading.pos, 123);
      expect(reading.frac, closeTo(123 / 456, 0.0001));
      expect(reading.updatedAt, isNotNull);
      expect(await journalCount(), 0); // позиция — не действие
    });

    test('frac не выходит за 0..1', () async {
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'h');
      await store.savePosition('books/x.txt', position: 999, totalChars: 100);
      expect(fileReadingOf((await store.byKey('books/x.txt'))!).frac, 1.0);
    });

    test('fileReadingOf терпим к мусору', () {
      final row = FileState(
        fileKey: 'k',
        fileHash: 'h',
        title: null,
        rating: 0,
        stateJson: '{битый json',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(fileReadingOf(row).pos, 0);
      expect(fileReadingOf(row).frac, 0.0);
    });

    test('позиция ищется по отпечатку, даже если ключ уже чужой', () async {
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'fp-1');
      // Кто-то (другое окно) уже передвинул строку на новое место.
      await store.openFile(fileKey: 'archive/x.txt', fileHash: 'fp-1');
      // Запись позиции пришла со старым ключом, но верным отпечатком.
      await store.savePosition(
        'books/x.txt',
        position: 321,
        totalChars: 1000,
        fileFingerprint: 'fp-1',
      );
      final rows = await db.select(db.filesStates).get();
      expect(rows.length, 1); // дубля не завелось
      expect(rows.single.fileKey, 'archive/x.txt');
      expect(fileReadingOf(rows.single).pos, 321);
    });
  });

  group('состояние пачкой (панель менеджера)', () {
    test('byKeys возвращает только существующие строки, одним ответом',
        () async {
      await store.openFile(fileKey: 'books/a.jpg', fileHash: 'fa');
      await store.openFile(fileKey: 'books/b.txt', fileHash: 'fb');
      await store.setRating('books/a.jpg', 3);
      await store.setRating('books/b.txt', 5);

      final map = await store.byKeys([
        'books/a.jpg',
        'books/b.txt',
        'books/c.pdf', // строки нет
      ]);
      expect(map.length, 2);
      expect(map['books/a.jpg']!.rating, 3);
      expect(map['books/b.txt']!.rating, 5);
      expect(map.containsKey('books/c.pdf'), isFalse);

      // Пустой список — пустая карта, без запроса.
      expect(await store.byKeys(const []), isEmpty);
    });
  });

  group('оценка для строки списка — по отпечатку', () {
    test('ratingFor читает отпечаток замыканием и находит оценку', () async {
      final bytes = 'картинка'.codeUnits;
      final gateway = FakeFolderGateway(files: {'/books/cover.jpg': bytes});
      final fp = (await gateway.fingerprintOf('/books/cover.jpg'))!.key;

      await store.openFile(fileKey: 'books/cover.jpg', fileHash: fp);
      await store.setRating('books/cover.jpg', 4);

      // Новый стор — кэш сеанса пуст. Открытие файла в этом же сторе уже
      // положило бы отпечаток в кэш, и замыкание не понадобилось бы.
      final listStore = FilesStateStore(db);
      var reads = 0;
      final rating = await listStore.ratingFor('books/cover.jpg', (key) async {
        reads++;
        expect(key, 'books/cover.jpg'); // ключ, а не текст
        return fp;
      });
      expect(rating, 4);
      expect(reads, 1);
      // Кэш сеанса: второй раз отпечаток не читается.
      expect(
        await listStore.ratingFor('books/cover.jpg', (_) async {
          reads++;
          return fp;
        }),
        4,
      );
      expect(reads, 1);
      expect(listStore.ratingOfCached('books/cover.jpg'), 4);
    });

    test('файл не читается — 0 и до конца сеанса не перечитываем', () async {
      var reads = 0;
      final rating = await store.ratingFor('k/missing.jpg', (_) async {
        reads++;
        return null;
      });
      expect(rating, 0);
      expect(
        await store.ratingFor('k/missing.jpg', (_) async {
          reads++;
          return null;
        }),
        0,
      );
      expect(reads, 1);
    });
  });

  group('оценка и название: ЧЕРЕЗ журнал', () {
    test('setRating меняет поле и пишет запись дневника', () async {
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'h1');
      await store.setRating('books/x.txt', 4);

      expect((await store.byKey('books/x.txt'))!.rating, 4);
      expect(await journalCount(), 1);

      final op = (await db.select(db.opJournal).get()).single;
      expect(op.opType, OpTypes.fileRating);
      // entityUuid — UTF-8 байты отпечатка: отмена найдёт файл и после
      // переезда.
      expect(utf8.decode(op.entityUuid), 'h1');
      final payload = jsonDecode(op.payload) as Map<String, dynamic>;
      expect(payload['from'], 0);
      expect(payload['to'], 4);
      expect(payload['hash'], 'h1');
      expect(payload['key'], 'books/x.txt');
      expect(op.txId, isNotEmpty);
      expect(op.deviceId, isNotEmpty);
    });

    test('повторная оценка пишет вторую запись (было → стало)', () async {
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'h1');
      await store.setRating('books/x.txt', 3);
      await store.setRating('books/x.txt', 5);

      final ops = await db.select(db.opJournal).get();
      expect(ops.length, 2);
      final last = jsonDecode(ops.last.payload) as Map<String, dynamic>;
      expect(last['from'], 3);
      expect(last['to'], 5);
    });

    test('оценка не изменилась — не действие, записи нет', () async {
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'h1');
      await store.setRating('books/x.txt', 3);
      await store.setRating('books/x.txt', 3); // то же значение
      expect(await journalCount(), 1);
    });

    test('setTitle: пустое = имени файла (null), запись с from/to', () async {
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'h1');
      await store.setTitle('books/x.txt', '  Война и мир  ');

      var row = await store.byKey('books/x.txt');
      expect(row!.title, 'Война и мир'); // тримнули

      await store.setTitle('books/x.txt', '  '); // пустое — имени файла
      row = await store.byKey('books/x.txt');
      expect(row!.title, isNull);

      final ops = await db.select(db.opJournal).get();
      expect(ops.length, 2);
      expect(ops.every((o) => o.opType == OpTypes.fileTitle), isTrue);
      final last = jsonDecode(ops.last.payload) as Map<String, dynamic>;
      expect(last['from'], 'Война и мир');
      expect(last['to'], isNull);
    });

    test('applyFileOp: отмена возвращает «было», повтор — «стало»',
        () async {
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'h1');
      await store.setRating('books/x.txt', 4);
      final op = (await db.select(db.opJournal).get()).single;
      final payload = jsonDecode(op.payload) as Map<String, dynamic>;

      // Отмена: вернуть «было».
      await store.applyFileOp(OpTypes.fileRating, payload, inverse: true);
      expect((await store.byKey('books/x.txt'))!.rating, 0);

      // Повтор/синхронизация: применить «стало».
      await store.applyFileOp(OpTypes.fileRating, payload, inverse: false);
      expect((await store.byKey('books/x.txt'))!.rating, 4);
    });

    test('applyFileOp для названия', () async {
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'h1');
      await store.setTitle('books/x.txt', 'Новое');
      final op = (await db.select(db.opJournal).get()).single;
      final payload = jsonDecode(op.payload) as Map<String, dynamic>;

      await store.applyFileOp(OpTypes.fileTitle, payload, inverse: true);
      expect((await store.byKey('books/x.txt'))!.title, isNull);
    });
  });

  // Мелкая страховка типов записи журнала: UUID-байты на месте.
  test('запись журнала: deviceId и entityUuid — байты', () async {
    await store.openFile(fileKey: 'k/x.txt', fileHash: 'hx');
    await store.setRating('k/x.txt', 2);
    final op = (await db.select(db.opJournal).get()).single;
    expect(op.deviceId, isA<Uint8List>());
    expect(op.entityUuid, isA<Uint8List>());
  });

  group('свойства: название и описание одной операцией', () {
    test('setFileProps пишет оба поля, записи — с общим txId', () async {
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'h1');
      await store.setFileProps(
        'books/x.txt',
        title: 'Война и мир',
        description: 'эпопея, перечитать медленно',
      );

      final row = await store.byKey('books/x.txt');
      expect(row!.title, 'Война и мир');
      expect(row.description, 'эпопея, перечитать медленно');

      final ops = await db.select(db.opJournal).get();
      expect(ops.length, 2);
      expect(
        ops.map((o) => o.opType).toSet(),
        {OpTypes.fileTitle, OpTypes.fileDescription},
      );
      expect(ops.first.txId, ops.last.txId); // один txId — один Ctrl+Z
    });

    test('setFileProps: запись — только для изменившихся полей', () async {
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'h1');
      await store.setFileProps('books/x.txt', title: 'Война и мир', description: null);

      // Первый вызов изменил только название — одна запись fileTitle.
      var ops = await db.select(db.opJournal).get();
      expect(ops.length, 1);
      expect(ops.single.opType, OpTypes.fileTitle);

      await store.setFileProps(
        'books/x.txt',
        title: 'Война и мир', // не изменилось — записи не будет
        description: 'эпопея',
      );

      // Второй вызов изменил только описание: приросла ОДНА запись
      // fileDescription, fileTitle не дублируется. Журнал копится, как
      // у повторной setRating («повторная оценка пишет вторую запись»).
      ops = await db.select(db.opJournal).get();
      expect(ops.length, 2);
      expect(ops.last.opType, OpTypes.fileDescription);
      expect(ops.where((o) => o.opType == OpTypes.fileTitle).length, 1);
      expect((await store.byKey('books/x.txt'))!.description, 'эпопея');
    });

    test('пустые значения = имени файла и «описания нет»', () async {
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'h1');
      await store.setFileProps(
        'books/x.txt',
        title: 'Война и мир',
        description: 'заметка',
      );
      await store.setFileProps(
        'books/x.txt',
        title: '   ',
        description: '',
      );

      final row = await store.byKey('books/x.txt');
      expect(row!.title, isNull);
      expect(row.description, isNull);
    });

    test('applyFileOp для описания: было/стало', () async {
      await store.openFile(fileKey: 'books/x.txt', fileHash: 'h1');
      await store.setFileProps(
        'books/x.txt',
        title: 'X',
        description: 'Первое',
      );
      final ops = await db.select(db.opJournal).get();
      final payload =
          jsonDecode(ops.last.payload) as Map<String, dynamic>;

      await store.applyFileOp(
        OpTypes.fileDescription,
        payload,
        inverse: true,
      );
      expect((await store.byKey('books/x.txt'))!.description, isNull);
      await store.applyFileOp(
        OpTypes.fileDescription,
        payload,
        inverse: false,
      );
      expect((await store.byKey('books/x.txt'))!.description, 'Первое');
    });
  });
}
