// ─────────────────────────────────────────────────────────────────────────
// media_custom_previews.dart — обложки видео, выбранные человеком
//
// Обычную обложку видео снимает media_kit на секунде mediaVideoThumbSeconds
// (media_thumb_frames.dart). Если человек нажал в плеере «превью из кадра»,
// его кадр важнее автоматического: он лежит здесь, а тумбнейл
// (media_thumb.dart) генерируется уже из него.
//
// ПОЧЕМУ ОТДЕЛЬНОЕ ХРАНИЛИЩЕ, А НЕ КЭШ ТУМБНЕЙЛОВ: кэш — производное, его
// сносят LRU и кнопка «Очистить кэш» (media_cache.dart). Обложка, выбранная
// руками, — данные пользователя: после чистки кэша она должна остаться и
// дать тумбнейл заново.
//
// ЧТО ЛЕЖИТ: один JPEG — кадр с проигрывателя, как его отдал плеер.
// Размеры корзин на диск не пишутся: ужимает сам тумбнейл (как картинку).
// Папку хранилище получает при старте (configureMediaCustomPreviews):
// в очереди генерации тумбнейлов платформенных вызовов быть не должно.
//
// КЛЮЧ — абсолютный путь файла (Windows — без регистра): один и тот же
// ролик в строке задачи, в галерее и в свойствах файла должен получить одну
// обложку, а «алиас + путь внутри алиаса» у этих мест разный.
//
// Хранилище — ChangeNotifier: ячейки превью, уже висящие на экране,
// перезапускаются, когда обложку поставили заново (иначе после выхода из
// плеера на экране остался бы старый кадр). Какая именно обложка сменилась —
// в lastChangedKey: перезапускается только ячейка этого файла.
//
// Ни БД, ни журнала, ни отмены: обложка не меняет заметку — ровно как
// PNG-превью рисунка (drawing_preview_store.dart).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io' show Directory, File, Platform;
import 'dart:typed_data' show Uint8List;

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart'
    show getApplicationSupportDirectory;

/// Хранилище обложек видео: «абсолютный путь → JPEG кадра».
///
/// Чтение и запись не бросают наружу: обложка — картинка для списка, ронять
/// из-за неё экран нельзя. Не смогли прочитать/записать — null/false,
/// тумбнейл останется автоматическим.
class MediaCustomPreviews extends ChangeNotifier {
  MediaCustomPreviews({Directory? root}) : _root = root;

  /// Корень хранилища. Задаётся один раз: конструктором (тесты) или
  /// [configure] при старте приложения. null — обложек ещё нет.
  Directory? _root;

  /// Подпапка в папке приложения. Рядом с записями, но НЕ в кэше.
  static const String subdir = 'media_previews';

  /// Формат обложки: кадр с проигрывателя — уже JPEG.
  static const String _ext = '.jpg';

  /// Ключ обложки, которую поставили последней (null — не ставили).
  String? _lastChangedKey;

  /// Ключ обложки, которую поставили последней. Ячейки превью сравнивают
  /// его со своим файлом: перезапускается только изменённая.
  String? get lastChangedKey => _lastChangedKey;

  /// Задать папку хранилища. Зовётся при старте приложения (один раз).
  void configure(Directory root) => _root = root;

  /// Ключ обложки файла: канонический абсолютный путь. На Windows — без
  /// регистра: один и тот же путь приходит из разных источников по-разному.
  static String keyOf(String absPath) {
    final canonical = p.canonicalize(absPath);
    return Platform.isWindows ? canonical.toLowerCase() : canonical;
  }

  /// Обложка файла (JPEG) или null — обложку не ставили / не читается.
  ///
  /// Чтение — СИНХРОННОЕ, хоть метод и асинхронный: его спрашивает очередь
  /// генерации тумбнейлов (media_thumb.dart), а это маленький файл под уже
  /// известным ключом. Асинхронный диск там даёт лишнее ожидание события
  /// на каждую ячейку, а в тестах (FakeAsync) настоящее I/O вообще не
  /// проходит — генерация встала бы навсегда и держала общую очередь.
  Future<Uint8List?> readFor(String absPath) async {
    final root = _root;
    if (root == null || absPath.isEmpty) return null;
    try {
      final file = _fileFor(root, absPath);
      if (!file.existsSync()) return null;
      final bytes = file.readAsBytesSync();
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      // Нет прав / файл занят — обложки просто нет.
      return null;
    }
  }

  /// Поставить обложку файла. true — записали (ячейки превью уведомлены).
  Future<bool> saveFor(String absPath, Uint8List jpeg) async {
    final root = _root;
    if (root == null || absPath.isEmpty || jpeg.isEmpty) return false;
    final file = _fileFor(root, absPath);
    try {
      await file.parent.create(recursive: true);
      await file.writeAsBytes(jpeg, flush: false);
    } catch (_) {
      // Диск занят/нет прав: обложка не сохранилась, тумбнейл — прежний.
      return false;
    }
    _lastChangedKey = keyOf(absPath);
    notifyListeners();
    return true;
  }

  // ── Внутреннее ─────────────────────────────────────────────────────────

  static File _fileFor(Directory root, String absPath) => File(
        p.join(root.path, '${_fnv1a64Hex(keyOf(absPath))}$_ext'),
      );
}

/// Общее на приложение хранилище обложек. Папку получает при старте —
/// [configureMediaCustomPreviews]; в тестах подменяется своим экземпляром
/// (root: Directory.systemTemp).
final MediaCustomPreviews mediaCustomPreviews = MediaCustomPreviews();

/// Задать папку общего хранилища обложек (папка приложения, рядом с
/// базой). Зовётся один раз при открытии медиа-инфраструктуры: раньше
/// него обложек не бывает — тумбнейлы не генерятся без кэша.
///
/// path_provider трогаем ТОЛЬКО здесь: в очереди генерации тумбнейлов
/// никаких платформенных вызовов быть не должно.
Future<void> configureMediaCustomPreviews({Directory? root}) async {
  try {
    final base = root ?? await getApplicationSupportDirectory();
    mediaCustomPreviews.configure(
      Directory(p.join(base.path, MediaCustomPreviews.subdir)),
    );
  } catch (_) {
    // Платформа не дала папку — обложки работать не будут, тумбнейлы
    // останутся автоматическими.
  }
}

/// FNV-1a 64-бит → 16 hex-символов — тот же приём, что у ключей кэша
/// тумбнейлов (media_cache.dart): имя файла обложки из длинного пути.
/// Хранилища разные, так что совпадение схемы ключей не мешает.
String _fnv1a64Hex(String s) {
  const int fnvOffset = 0xcbf29ce484222325;
  const int fnvPrime = 0x100000001b3;
  var h = fnvOffset;
  for (final b in s.codeUnits) {
    h ^= b;
    h = (h * fnvPrime) & 0xFFFFFFFFFFFFFFFF;
  }
  return h.toUnsigned(64).toRadixString(16).padLeft(16, '0');
}
