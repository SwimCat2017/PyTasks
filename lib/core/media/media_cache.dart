// ─────────────────────────────────────────────────────────────────────────
// media_cache.dart — дисковый кэш тумбнейлов
//
// Ключ — (alias, relPath, size, mtime, bucket): если файл изменился,
// mtime сдвинется — тумбнейл перегенерируется; bucket — корзина ширины
// (64/128/…/2048), чтобы маленькая ячейка не отдавалась на весь экран.
//
// Формат файла — JPEG (кодирует MediaThumb через пакет image): диск
// дешевле, чем PNG, а качество для превью достаточное.
//
//   <appCacheDir>/media_thumbs/<a>/<b>/<hash>.<ext>
// где a,b — первые два hex-символа хэша, hash — FNV-1a 64 в hex.
// Иерархия нужна, чтобы в одной папке не было 100k файлов.
//
// Авто-LRU: у каждого файла метка доступа = mtime файла (при чтении
// обновляем его через setLastModified). Раз в несколько минут после
// записи кэш проверяет общий размер и сносит самые давно читанные
// файлы, пока не влезет в лимит ([maxBytes], по умолчанию 1 ГБ —
// настройка программы media.cacheLimitMb). Лимит можно менять на ходу.
// Проверка идёт ФОНОМ: обход кэша не должен задерживать показ тумбнейла.
//
// СБРОС ПО ФАЙЛУ: invalidate сносит тумбнейлы файла во всех корзинах —
// нужно, когда у видео сменилась обложка, выбранная человеком
// (media_custom_previews.dart): иначе ячейки отдали бы старый кадр.
//
// Логика на диске — без БД, без UI, без платформенных вызовов кроме
// path_provider. Тестируется через Directory.systemTemp.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async' show Future, unawaited;
import 'dart:io' show Directory, File;
import 'dart:typed_data' show Uint8List;

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart' show getApplicationCacheDirectory;

import '../debug_trace.dart'; // ВРЕМЕННО: трассировка
import 'media_thumb_source.dart' show kMediaThumbBuckets;
import 'media_types.dart' show MediaKind;

/// Один дисковый кэш на приложение. Живёт в кэш-каталоге платформы.
///
/// Методы асинхронные — все трогают диск. Исключения наружу не летят:
/// не смогли прочитать/записать/удалить — соответствующий метод
/// отдаёт null или счётчик 0 (кэш — производное, ронять экран из-за
/// него нельзя).
class MediaCache {
  MediaCache({
    required Directory root,
    int? maxBytes,
    Duration? trimInterval,
    bool autoTrim = true,
  })  : _root = root,
        _maxBytes = _normalizeMaxBytes(maxBytes),
        _trimInterval = trimInterval ?? const Duration(minutes: 5),
        _autoTrim = autoTrim;

  /// Корень кэша. Создаётся лениво при первой записи.
  final Directory _root;

  static const String _subdir = 'media_thumbs';

  /// Лимит по умолчанию: 1 ГБ (согласовано в плане медиа).
  static const int defaultMaxBytes = 1024 * 1024 * 1024;

  /// Как часто проверяем лимит после записи. Каждая запись — не повод
  /// обходить весь кэш.
  final Duration _trimInterval;

  /// Авто-подрезка на записи. false — только вручную ([enforceLimit]),
  /// для тестов, которым нужен предсказуемый кэш.
  final bool _autoTrim;

  /// Если файл не трогали дольше — обновляем метку доступа при чтении.
  /// Без порога читаемая ячейка писала бы метаданные на каждый кадр.
  static const Duration _touchInterval = Duration(hours: 1);

  int _maxBytes;
  DateTime? _lastTrim;
  bool _trimRunning = false;
  Future<void>? _trimInFlight;

  /// ВРЕМЕННО: «имя|корзина» → сколько раз записывали за сеанс.
  /// Позволяет увидеть многократное кэширование одного и того же.
  final Map<String, int> _saves = <String, int>{};

  /// ВРЕМЕННО: файл (без корзины) → сколько раз его писали. > 1 —
  /// одна картинка кэшируется в разных корзинах/под разными ключами.
  final Map<String, int> _fileSaves = <String, int>{};

  /// Текущая фоновая уборка кэша (null — уборки не было). Нужна тестам:
  /// [save] запускает подрезку, но НЕ ждёт её, чтобы не задерживать
  /// показ тумбнейла.
  Future<void>? get trimInFlight => _trimInFlight;

  /// Текущий лимит кэша в байтах. Значение ≤ 0 трактуется как дефолт.
  int get maxBytes => _maxBytes;

  set maxBytes(int v) => _maxBytes = _normalizeMaxBytes(v);

  /// Открыть кэш в системном каталоге приложения (нужен path_provider).
  static Future<MediaCache> open({int? maxBytes}) async {
    final cacheDir = await getApplicationCacheDirectory();
    final cache = MediaCache(
      root: Directory(p.join(cacheDir.path, _subdir)),
      maxBytes: maxBytes,
    );
    // ВРЕМЕННО: где кэш и с каким лимитом — сразу видно, тот ли каталог
    // и хватает ли места (ошибки записи печатаются отдельно).
    trace(
      'cache',
      'открыт root="${cache._root.path}" '
          'лимит=${cache.maxBytes ~/ 1024 ~/ 1024}МБ',
    );
    return cache;
  }

  /// Открыть в заданном каталоге — для тестов (Directory.systemTemp).
  static MediaCache inDirectory(
    Directory dir, {
    int? maxBytes,
    Duration? trimInterval,
    bool autoTrim = true,
  }) =>
      MediaCache(
        root: dir,
        maxBytes: maxBytes,
        trimInterval: trimInterval,
        autoTrim: autoTrim,
      );

  /// Путь к файлу тумбнейла. Создавать папки не нужно — это делает
  /// [save]. Возвращает null, если файла нет (или он не читается).
  Future<File?> fileFor({
    required String alias,
    required String relPath,
    required int size,
    required int mtimeMs,
    required MediaKind kind,
    required int bucket,
  }) async {
    final f = _filePath(alias, relPath, size, mtimeMs, kind, bucket);
    if (await f.exists()) return f;
    return null;
  }

  /// Прочитать тумбнейл (или null, если нет / не читается).
  /// Если файл давно не трогали — обновляет метку доступа для LRU.
  Future<Uint8List?> read({
    required String alias,
    required String relPath,
    required int size,
    required int mtimeMs,
    required MediaKind kind,
    required int bucket,
  }) async {
    final f = _filePath(alias, relPath, size, mtimeMs, kind, bucket);
    // ВРЕМЕННО: чтение из кэша — stat, сами байты и обновление метки LRU.
    final t0 = traceNowMs();
    try {
      final st = await f.stat(); // бросает, если файла нет
      final tStat = traceNowMs();
      final bytes = await f.readAsBytes();
      final tRead = traceNowMs();
      var touchMs = 0;
      final now = DateTime.now();
      if (now.difference(st.modified) > _touchInterval) {
        final tTouch = traceNowMs();
        await _touch(f);
        touchMs = traceNowMs() - tTouch;
      }
      mediaTrace.readHit++;
      mediaTrace.readMs += traceNowMs() - t0;
      // ВРЕМЕННО
      trace(
        'cache',
        'read $relPath b=$bucket -> HIT ${bytes.length}B '
            'stat=${tStat - t0}мс read=${tRead - tStat}мс '
            'touch=${touchMs}мс',
      );
      return bytes;
    } catch (e) {
      mediaTrace.readMiss++;
      mediaTrace.readMs += traceNowMs() - t0;
      // ВРЕМЕННО: не только «miss», но и время с причиной (нет файла,
      // нет прав, битый путь — видно, что именно).
      trace(
        'cache',
        'read $relPath b=$bucket -> MISS ${traceNowMs() - t0}мс ($e)',
      );
      return null;
    }
  }

  /// Записать тумбнейл. Папки создаются по мере надобности. Ошибки
  /// глотаем (кэш — производное). После записи — проверка лимита
  /// (не чаще [_trimInterval]); её НЕ ждём: обход кэша на десятках
  /// тысяч файлов не должен задерживать показ тумбнейла. Результат —
  /// в [trimInFlight] (для тестов).
  Future<void> save({
    required String alias,
    required String relPath,
    required int size,
    required int mtimeMs,
    required MediaKind kind,
    required int bucket,
    required Uint8List bytes,
  }) async {
    final f = _filePath(alias, relPath, size, mtimeMs, kind, bucket);
    // ВРЕМЕННО: запись — отдельными шагами и с проверкой «файл уже был»:
    // повторная запись того же тумбнейла видна прямо здесь.
    final t0 = traceNowMs();
    var existed = false;
    try {
      existed = await f.exists();
      await f.parent.create(recursive: true);
      await f.writeAsBytes(bytes, flush: false);
    } catch (e) {
      mediaTrace.saveFail++;
      // ВРЕМЕННО: раньше ошибка глоталась молча — при «кэш не пишется»
      // именно эта строка объясняет, почему генерация повторяется.
      trace(
        'cache',
        'save FAIL $relPath b=$bucket ${traceNowMs() - t0}мс ($e)',
      );
      // Молча: следующий заход попробует снова.
      return;
    }
    final ms = traceNowMs() - t0;
    mediaTrace.saveOk++;
    mediaTrace.saveMs += ms;
    if (existed) mediaTrace.saveRepeat++;
    final saveKey = '$alias|$relPath b=$bucket';
    final count = (_saves[saveKey] ?? 0) + 1;
    _saves[saveKey] = count;
    final fileKey = '$alias|$relPath';
    final fileCount = (_fileSaves[fileKey] ?? 0) + 1;
    _fileSaves[fileKey] = fileCount;
    // ВРЕМЕННО
    trace(
      'cache',
      'save $relPath b=$bucket ${bytes.length}B ${ms}мс'
          '${existed ? ' ПОВТОР (файл уже был)' : ''}'
          '${count > 1 ? ' запись#$count' : ''}'
          '${fileCount > 1 ? ' файл#запись#$fileCount' : ''}',
    );
    unawaited(_maybeTrim());
  }

  /// Снести тумбнейлы файла во ВСЕХ корзинах. Нужно, когда у файла
  /// сменилась обложка, выбранная человеком (media_custom_previews.dart):
  /// без этого ячейки отдавали бы старый кадр из кэша.
  /// Возвращает число удалённых файлов; ошибки глотаем.
  Future<int> invalidate({
    required String alias,
    required String relPath,
    required int size,
    required int mtimeMs,
    required MediaKind kind,
  }) async {
    var removed = 0;
    for (final bucket in kMediaThumbBuckets) {
      final f = _filePath(alias, relPath, size, mtimeMs, kind, bucket);
      try {
        if (!await f.exists()) continue;
        await f.delete();
        removed++;
      } catch (_) {
        // Файл занят/нет прав — его перезапишет следующая генерация.
      }
    }
    // ВРЕМЕННО: сколько тумбнейлов снесено под новую обложку.
    trace('cache', 'invalidate $relPath удалено=$removed');
    return removed;
  }

  /// Полный размер кэша в байтах. Для кнопки «Очистить кэш».
  /// Нечитаемые файлы считаем за 0.
  Future<int> totalSize() async {
    final files = await _listFiles();
    var sum = 0;
    for (final e in files) {
      sum += e.size;
    }
    return sum;
  }

  /// Свести кэш к лимиту: снести самые давно читанные файлы, пока
  /// общий размер больше [maxBytes]. Возвращает число удалённых файлов.
  /// Ошибки глотаем — это уборка, а не данные.
  Future<int> enforceLimit() async {
    // ВРЕМЕННО: «старт» печатается ДО обхода — если обход длинный,
    // видно, что именно шло всё это время.
    final t0 = traceNowMs();
    trace('cache', 'trim старт');
    final files = await _listFiles();
    final tList = traceNowMs();
    trace('cache', 'trim скан files=${files.length} ${tList - t0}мс');
    mediaTrace.trimFiles += files.length;
    var total = 0;
    for (final e in files) {
      total += e.size;
    }
    final limit = _maxBytes;
    if (total <= limit) {
      mediaTrace.trimRuns++;
      mediaTrace.trimMs += traceNowMs() - t0;
      // ВРЕМЕННО
      trace(
        'cache',
        'trim ok files=${files.length} total=${total ~/ 1024}КБ '
            'limit=${limit ~/ 1024}КБ ${traceNowMs() - t0}мс',
      );
      return 0;
    }
    // Древние — первыми. Совпадающее время не важно: порядок в этом
    // случае произвольный, сумма всё равно доводится до лимита.
    files.sort((a, b) => a.modified.compareTo(b.modified));
    var removed = 0;
    for (final e in files) {
      if (total <= limit) break;
      try {
        await e.file.delete();
        total -= e.size;
        removed++;
      } catch (_) {
        // Не смогли удалить (занят/нет прав) — идём дальше.
      }
    }
    mediaTrace.trimRuns++;
    mediaTrace.trimMs += traceNowMs() - t0;
    // ВРЕМЕННО
    trace(
      'cache',
      'trim cut files=${files.length} del=$removed '
          'total=${total ~/ 1024}КБ ${traceNowMs() - t0}мс',
    );
    return removed;
  }

  /// Удалить всё содержимое кэша. Корень тоже сносим — пересоздастся
  /// при следующей записи. Ошибки глотаем.
  Future<void> clear() async {
    try {
      if (await _root.exists()) {
        await _root.delete(recursive: true);
      }
    } catch (_) {}
  }

  // ── Внутреннее ─────────────────────────────────────────────────────────

  File _filePath(
    String alias,
    String relPath,
    int size,
    int mtimeMs,
    MediaKind kind,
    int bucket,
  ) {
    final key = '$alias\u0000$relPath\u0000$size\u0000$mtimeMs\u0000$bucket';
    final h = _fnv1a64Hex(key);
    final ext = _extFor(kind);
    return File(p.join(
      _root.path,
      h.substring(0, 2),
      h.substring(2, 4),
      '$h$ext',
    ));
  }

  /// Формат тумбнейла. Картинки, видео и PDF — JPEG (кадр видео снимаем
  /// в JPEG, страницу PDF рендерим сразу в JPEG); аудио — только
  /// иконка-заглушка, на диск ничего не пишется.
  static String _extFor(MediaKind k) {
    switch (k) {
      case MediaKind.image:
        return '.jpg';
      case MediaKind.video:
        return '.jpg';
      case MediaKind.audio:
        return '.png';
      case MediaKind.pdf:
        return '.jpg';
      case MediaKind.file:
        // Файл без кадра: тумбнейл не генерится, ветка недостижима.
        return '.png';
    }
  }

  static int _normalizeMaxBytes(int? v) {
    if (v == null || v <= 0) return defaultMaxBytes;
    return v;
  }

  /// Обновить метку доступа (для LRU). Ошибки не важны.
  static Future<void> _touch(File f) async {
    try {
      await f.setLastModified(DateTime.now());
    } catch (_) {}
  }

  /// Проверка лимита не чаще [_trimInterval]. Запускается без ожидания
  /// из [save]; будущее доступно как [trimInFlight].
  Future<void> _maybeTrim() async {
    if (!_autoTrim) return;
    // Идёт уборка — вторую не запускаем: на большом кэше обход
    // занимает минуты, иначе они наслаивались бы друг на друга.
    if (_trimRunning) return;
    final now = DateTime.now();
    final last = _lastTrim;
    if (last != null && now.difference(last) < _trimInterval) return;
    _lastTrim = now;
    _trimRunning = true;
    final job = enforceLimit();
    _trimInFlight = job;
    try {
      await job;
    } finally {
      _trimRunning = false;
    }
  }

  /// Все файлы кэша с размерами и метками доступа (mtime). Ошибки
  /// листинга/stat глотаем: уборка не должна падать.
  Future<List<_CacheFile>> _listFiles() async {
    final out = <_CacheFile>[];
    // ВРЕМЕННО: прогресс обхода — на большом кэше именно он «съедает»
    // минуты, и видно, сколько уже пройдено.
    final t0 = traceNowMs();
    try {
      if (!await _root.exists()) return out;
      await for (final e in _root.list(recursive: true, followLinks: false)) {
        if (e is! File) continue;
        try {
          final st = await e.stat();
          out.add(_CacheFile(e, st.size, st.modified));
          if (out.length % 1000 == 0) {
            trace(
              'cache',
              '_listFiles ${out.length} файлов ${traceNowMs() - t0}мс',
            );
          }
        } catch (_) {}
      }
    } catch (_) {}
    return out;
  }
}

/// Файл кэша: размер и время последнего доступа (mtime).
class _CacheFile {
  _CacheFile(this.file, this.size, this.modified);

  final File file;
  final int size;
  final DateTime modified;
}

/// FNV-1a 64-бит → 16 hex-символов. Быстро, без зависимостей,
/// коллизии для ключей этого размера практически невозможны.
String _fnv1a64Hex(String s) {
  // 64-битная арифметика: у Dart int — 64 знаковые на VM, но в web
  // станет double. Проект собирается на Windows/Android (VM), но
  // чтобы не полагаться, считаем в BigInt-подобном виде через два
  // 32-битных полуслова.
  const int fnvOffset = 0xcbf29ce484222325;
  const int fnvPrime = 0x100000001b3;
  // На VM int — 64-битный, работаем напрямую; переполнение — по модулю 2^64.
  var h = fnvOffset;
  for (final b in s.codeUnits) {
    h ^= b;
    h = (h * fnvPrime) & 0xFFFFFFFFFFFFFFFF;
  }
  return h.toUnsigned(64).toRadixString(16).padLeft(16, '0');
}
