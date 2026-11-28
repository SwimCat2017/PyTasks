import 'dart:io' show Directory;
import 'dart:typed_data' show Uint8List;

import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/media/media_cache.dart';
import 'package:py_tasks2/core/media/media_types.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('media_cache_test_');
  });

  tearDown(() async {
    try {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    } catch (_) {}
  });

  Uint8List bytes(int n) => Uint8List.fromList(List<int>.generate(n, (i) => i));

  test('save → read: тот же ключ, те же байты', () async {
    final c = MediaCache.inDirectory(tmp);
    final data = Uint8List.fromList([1, 2, 3, 4]);
    await c.save(
      alias: 'a', relPath: 'x.png', size: 4, mtimeMs: 100,
      kind: MediaKind.image, bucket: 128, bytes: data,
    );
    final got = await c.read(
      alias: 'a', relPath: 'x.png', size: 4, mtimeMs: 100,
      kind: MediaKind.image, bucket: 128,
    );
    expect(got, data);
  });

  test('read: нет файла — null', () async {
    final c = MediaCache.inDirectory(tmp);
    expect(
      await c.read(
        alias: 'a', relPath: 'none.png', size: 1, mtimeMs: 1,
        kind: MediaKind.image, bucket: 64,
      ),
      isNull,
    );
  });

  test('read: другой mtime — другой ключ, null', () async {
    final c = MediaCache.inDirectory(tmp);
    await c.save(
      alias: 'a', relPath: 'x.png', size: 4, mtimeMs: 100,
      kind: MediaKind.image, bucket: 128, bytes: Uint8List.fromList([1]),
    );
    expect(
      await c.read(
        alias: 'a', relPath: 'x.png', size: 4, mtimeMs: 101,
        kind: MediaKind.image, bucket: 128,
      ),
      isNull,
    );
  });

  test('read: другая корзина — другой ключ, null (фаза 2)', () async {
    final c = MediaCache.inDirectory(tmp);
    await c.save(
      alias: 'a', relPath: 'x.png', size: 4, mtimeMs: 100,
      kind: MediaKind.image, bucket: 128, bytes: Uint8List.fromList([1]),
    );
    expect(
      await c.read(
        alias: 'a', relPath: 'x.png', size: 4, mtimeMs: 100,
        kind: MediaKind.image, bucket: 512,
      ),
      isNull,
    );
    // Своя корзина по-прежнему на месте.
    expect(
      await c.read(
        alias: 'a', relPath: 'x.png', size: 4, mtimeMs: 100,
        kind: MediaKind.image, bucket: 128,
      ),
      isNotNull,
    );
  });

  test('файл тумбнейла — .jpg (формат кэша)', () async {
    final c = MediaCache.inDirectory(tmp);
    await c.save(
      alias: 'a', relPath: 'x.png', size: 4, mtimeMs: 100,
      kind: MediaKind.image, bucket: 256, bytes: Uint8List.fromList([1]),
    );
    final f = await c.fileFor(
      alias: 'a', relPath: 'x.png', size: 4, mtimeMs: 100,
      kind: MediaKind.image, bucket: 256,
    );
    expect(f, isNotNull);
    expect(f!.path.endsWith('.jpg'), isTrue);
  });

  test('totalSize: сумма длин файлов', () async {
    final c = MediaCache.inDirectory(tmp);
    await c.save(
      alias: 'a', relPath: '1.png', size: 3, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64, bytes: Uint8List.fromList([1, 2, 3]),
    );
    await c.save(
      alias: 'a', relPath: '2.png', size: 2, mtimeMs: 1,
      kind: MediaKind.image, bucket: 128, bytes: Uint8List.fromList([4, 5]),
    );
    expect(await c.totalSize(), 5);
  });

  test('clear: стирает всё, totalSize=0', () async {
    final c = MediaCache.inDirectory(tmp);
    await c.save(
      alias: 'a', relPath: '1.png', size: 3, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64, bytes: Uint8List.fromList([1, 2, 3]),
    );
    await c.clear();
    expect(await c.totalSize(), 0);
  });

  test('пустой кэш: totalSize=0', () async {
    final c = MediaCache.inDirectory(tmp);
    expect(await c.totalSize(), 0);
  });

  test('maxBytes: дефолт 1 ГБ, 0/отрицательное — тоже дефолт', () {
    expect(MediaCache.inDirectory(tmp).maxBytes, MediaCache.defaultMaxBytes);
    expect(MediaCache.inDirectory(tmp).maxBytes, 1024 * 1024 * 1024);
    final c = MediaCache.inDirectory(tmp, maxBytes: 0);
    expect(c.maxBytes, MediaCache.defaultMaxBytes);
    c.maxBytes = 5000;
    expect(c.maxBytes, 5000);
  });

  test('авто-LRU: перерос лимит — самые старые (давно читанные) снесены',
      () async {
    // Авто-подрезку на записи отключаем: метки доступа ставим вручную
    // и подрезаем явно.
    final c = MediaCache.inDirectory(
      tmp,
      maxBytes: 10,
      autoTrim: false,
    );
    // Три файла по 4 байта = 12 > 10.
    await c.save(
      alias: 'a', relPath: 'old.png', size: 1, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64, bytes: bytes(4),
    );
    await c.save(
      alias: 'a', relPath: 'mid.png', size: 1, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64, bytes: bytes(4),
    );
    await c.save(
      alias: 'a', relPath: 'new.png', size: 1, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64, bytes: bytes(4),
    );
    // Расставим метки доступа вручную: старый — самый давний.
    final oldF = await c.fileFor(
      alias: 'a', relPath: 'old.png', size: 1, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64,
    );
    final midF = await c.fileFor(
      alias: 'a', relPath: 'mid.png', size: 1, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64,
    );
    final newF = await c.fileFor(
      alias: 'a', relPath: 'new.png', size: 1, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64,
    );
    final now = DateTime.now();
    await oldF!.setLastModified(now.subtract(const Duration(days: 3)));
    await midF!.setLastModified(now.subtract(const Duration(days: 2)));
    await newF!.setLastModified(now);

    final removed = await c.enforceLimit();
    expect(removed, greaterThanOrEqualTo(1));
    expect(await c.totalSize(), lessThanOrEqualTo(10));
    // Самый давний — снесён, самый свежий — на месте.
    expect(await oldF.exists(), isFalse);
    expect(await newF.exists(), isTrue);
  });

  test('read обновляет метку доступа (LRU не сносит прочитанное)', () async {
    final c = MediaCache.inDirectory(
      tmp,
      maxBytes: 10,
      autoTrim: false,
    );
    await c.save(
      alias: 'a', relPath: 'a.png', size: 1, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64, bytes: bytes(4),
    );
    await c.save(
      alias: 'a', relPath: 'b.png', size: 1, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64, bytes: bytes(4),
    );
    final aF = await c.fileFor(
      alias: 'a', relPath: 'a.png', size: 1, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64,
    );
    final bF = await c.fileFor(
      alias: 'a', relPath: 'b.png', size: 1, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64,
    );
    final now = DateTime.now();
    await aF!.setLastModified(now.subtract(const Duration(days: 2)));
    await bF!.setLastModified(now);

    // Прочли «старый» — его метка стала свежей.
    await c.read(
      alias: 'a', relPath: 'a.png', size: 1, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64,
    );
    // Третьим файлом выбиваем лимит.
    await c.save(
      alias: 'a', relPath: 'c.png', size: 1, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64, bytes: bytes(4),
    );
    final removed = await c.enforceLimit();
    expect(removed, greaterThanOrEqualTo(1));
    // Снесён тот, кого давно не читали (b), а прочитанный (a) остался.
    expect(await aF.exists(), isTrue);
    expect(await bF.exists(), isFalse);
  });

  test('save сам подрезает кэш (авто-LRU), не задерживая запись', () async {
    final c = MediaCache.inDirectory(
      tmp,
      maxBytes: 4,
      trimInterval: Duration.zero,
    );
    await c.save(
      alias: 'a', relPath: '1.png', size: 1, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64, bytes: bytes(4),
    );
    // Подрезка идёт в фоне: save её не ждёт (иначе показ тумбнейла
    // ждал бы обхода всего кэша). Дождались явно — по [trimInFlight].
    await c.trimInFlight;
    await c.save(
      alias: 'a', relPath: '2.png', size: 1, mtimeMs: 1,
      kind: MediaKind.image, bucket: 64, bytes: bytes(4),
    );
    await c.trimInFlight;
    expect(await c.totalSize(), lessThanOrEqualTo(4));
  });

  test('invalidate сносит тумбнейл файла во всех корзинах', () async {
    final c = MediaCache.inDirectory(tmp);
    for (final bucket in [64, 128, 512]) {
      await c.save(
        alias: 'a', relPath: 'v.mp4', size: 7, mtimeMs: 3,
        kind: MediaKind.video, bucket: bucket, bytes: bytes(4),
      );
    }
    // Чужой файл и та же корзина, но другой mtime — не трогаем.
    await c.save(
      alias: 'a', relPath: 'other.mp4', size: 7, mtimeMs: 3,
      kind: MediaKind.video, bucket: 64, bytes: bytes(4),
    );

    final removed = await c.invalidate(
      alias: 'a', relPath: 'v.mp4', size: 7, mtimeMs: 3,
      kind: MediaKind.video,
    );

    expect(removed, 3);
    for (final bucket in [64, 128, 512]) {
      expect(
        await c.read(
          alias: 'a', relPath: 'v.mp4', size: 7, mtimeMs: 3,
          kind: MediaKind.video, bucket: bucket,
        ),
        isNull,
      );
    }
    expect(
      await c.read(
        alias: 'a', relPath: 'other.mp4', size: 7, mtimeMs: 3,
        kind: MediaKind.video, bucket: 64,
      ),
      isNotNull,
    );
  });

  test('invalidate: файла нет — ноль удалений, без ошибки', () async {
    final c = MediaCache.inDirectory(tmp);
    expect(
      await c.invalidate(
        alias: 'a', relPath: 'none.mp4', size: 0, mtimeMs: 0,
        kind: MediaKind.video,
      ),
      0,
    );
  });
}
