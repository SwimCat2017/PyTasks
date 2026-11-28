// ─────────────────────────────────────────────────────────────────────────
// external_gateway.dart — шлюз к внешним папкам: один API, под капотом —
// платформа
//
// Слой нарочно ТОНКИЙ и только читающий (файловых операций нет и,
// возможно, не будет). Пять команд: жив ли корень, что лежит в
// папке, каков отпечаток файла, прочитать начало файла, прочитать
// текст файла целиком (читалка книг). Разрешения «алиас → путь»
// здесь НЕТ: шлюз
// получает готовый абсолютный путь; алиасы и их локальные пути —
// дело вызывателя (folder_alias_repository.dart).
//
// Реализации:
//   • IoFolderGateway — dart:io. На Windows это прямой доступ; на
//     Android при «полном доступе к файлам» (MANAGE_EXTERNAL_STORAGE,
//     решено: вариант А, APK вручную) — тот же dart:io. Одна реализация
//     на обе платформы — не везение, а следствие выбора.
//   • FakeFolderGateway — папки и файлы в памяти: тесты движка не
//     трогают настоящий диск (культура проекта).
//   • Третьей реализации (SAF, content-URI) здесь нет — заведут, если
//     когда-нибудь понадобится вариант Б.
//
// Листинг — ОДИН уровень, без рекурсии: большие папки читаются лениво,
// по мере раскрытия (согласовано: файлов — тысячи).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert' show utf8;
import 'dart:io'
    show Directory, File, FileMode, FileSystemEntityType, RandomAccessFile;
import 'dart:typed_data' show Uint8List;

import 'package:path/path.dart' as p;

import 'file_fingerprint.dart';

// ── Строка списка ──────────────────────────────────────────────────────────

/// Одна запись папки: имя, папка это или файл, размер, время изменения.
class ExternalEntry {
  const ExternalEntry({
    required this.name,
    required this.isFolder,
    required this.size,
    required this.modified,
  });

  final String name;

  /// Папка (true) или файл (false).
  final bool isFolder;

  /// Размер в байтах; у папки — 0.
  final int size;

  /// Время последнего изменения.
  final DateTime modified;
}

/// Канонический порядок строк файлового слоя: папки впереди файлов,
/// внутри каждой группы — по имени без учёта регистра. Правило живёт
/// в одном месте — потребитель и фейк не разъедутся.
List<ExternalEntry> sortExternalEntries(List<ExternalEntry> entries) {
  final list = [...entries];
  list.sort((a, b) {
    if (a.isFolder != b.isFolder) return a.isFolder ? -1 : 1;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return list;
}

// ── Контракт шлюза ─────────────────────────────────────────────────────────

/// Читающий шлюз к внешним папкам. Команды толерантны к мусору: нет
/// папки/файла, нет прав, кривой путь — «недоступно» (null/false),
/// без исключений: слой смотрит во внешний мир и не имеет права падать.
abstract class ExternalFolderGateway {
  /// Жив ли корень: папка существует и читается.
  Future<bool> rootAvailable(String path);

  /// Содержимое папки (один уровень, канонический порядок) или null —
  /// папки нет / не читается / это не папка.
  Future<List<ExternalEntry>?> listDirectory(String path);

  /// Отпечаток файла (размер + SHA-256 головы) или null — не читается.
  Future<FileFingerprint?> fingerprintOf(String path);

  /// Прочитать первые [limit] байтов файла. null — не читается:
  /// файла нет, прав нет, это папка. limit <= 0 — пусто.
  Future<Uint8List?> readBytes(String path, int limit);

  /// Прочитать файл ЦЕЛИКОМ как текст (UTF-8 с допуском ошибок) —
  /// читалка книг. null — не читается: файла нет, прав нет, это папка.
  Future<String?> readText(String path);
}

// ── Настоящая реализация: dart:io ─────────────────────────────────────────

/// Шлюз поверх dart:io — Windows и Android (полный доступ) без различий.
class IoFolderGateway implements ExternalFolderGateway {
  const IoFolderGateway();

  @override
  Future<bool> rootAvailable(String path) async {
    try {
      return await Directory(path).exists();
    } catch (_) {
      return false; // кривой путь и прочие сюрпризы — «недоступен»
    }
  }

  @override
  Future<List<ExternalEntry>?> listDirectory(String path) async {
    try {
      final dir = Directory(path);
      if (!await dir.exists()) return null;

      final out = <ExternalEntry>[];
      // followLinks: симлинки раскрываются в то, на что указывают.
      // Циклов не боимся: уровень один, вглубь автоматически не идём.
      await for (final entity in dir.list(followLinks: true)) {
        final stat = await entity.stat();
        // Всё, что не папка, показываем файлом (битая ссылка тоже:
        // её отпечаток честно не прочитается). Скрытые файлы не
        // фильтруем: показываем диск как он есть.
        final isFolder = stat.type == FileSystemEntityType.directory;
        out.add(
          ExternalEntry(
            name: p.basename(entity.path),
            isFolder: isFolder,
            size: isFolder ? 0 : stat.size,
            modified: stat.modified,
          ),
        );
      }
      return sortExternalEntries(out);
    } catch (_) {
      return null; // нет прав; папку снесли между проверкой и чтением
    }
  }

  @override
  Future<FileFingerprint?> fingerprintOf(String path) async {
    RandomAccessFile? handle;
    try {
      final file = File(path);
      // Нет файла или это папка — исключение на length: «не читается».
      final size = await file.length();
      final want = size < FileFingerprint.headBytes
          ? size
          : FileFingerprint.headBytes;
      if (want == 0) {
        // Пустые файлы: содержимое одинаковое — отпечаток один.
        return FileFingerprint.fromHead(size: 0, head: const []);
      }
      handle = await file.open(mode: FileMode.read);
      final head = await handle.read(want); // ровно want байтов
      return FileFingerprint.fromHead(size: size, head: head);
    } catch (_) {
      return null;
    } finally {
      // Закрыть даже при ошибке чтения; сбой закрытия не важнее сбоя чтения.
      try {
        await handle?.close();
      } catch (_) {}
    }
  }

  @override
  Future<Uint8List?> readBytes(String path, int limit) async {
    if (limit <= 0) return Uint8List(0);
    RandomAccessFile? handle;
    try {
      handle = await File(path).open(mode: FileMode.read);
      // Ровно до limit; короче — конец файла. Папка/нет прав — null.
      return await handle.read(limit);
    } catch (_) {
      return null;
    } finally {
      try {
        await handle?.close();
      } catch (_) {}
    }
  }

  @override
  Future<String?> readText(String path) async {
    try {
      // Целиком: книги — это мегабайты, не головы. Битые байты UTF-8 —
      // допуском (знаки-замены), чтение не падает.
      return utf8.decode(
        await File(path).readAsBytes(),
        allowMalformed: true,
      );
    } catch (_) {
      return null; // нет файла/прав, это папка — «не читается»
    }
  }
}

// ── Подставной шлюз для тестов ────────────────────────────────────────────

/// Папки и файлы в памяти: по нему гоняют движок и (позже) экраны,
/// не трогая настоящий диск. Ответы — как у настоящего, включая
/// сортировку. Отпечатку отдают файл целиком: голову он отрежет сам.
class FakeFolderGateway implements ExternalFolderGateway {
  FakeFolderGateway({this.folders = const {}, this.files = const {}});

  /// Путь папки → содержимое (порядок любой: отсортируется).
  final Map<String, List<ExternalEntry>> folders;

  /// Путь файла → байты целиком.
  final Map<String, List<int>> files;

  @override
  Future<bool> rootAvailable(String path) async =>
      folders.containsKey(path);

  @override
  Future<List<ExternalEntry>?> listDirectory(String path) async {
    final entries = folders[path];
    if (entries == null) return null;
    return sortExternalEntries(entries);
  }

  @override
  Future<FileFingerprint?> fingerprintOf(String path) async {
    final bytes = files[path];
    if (bytes == null) return null;
    return FileFingerprint.fromHead(size: bytes.length, head: bytes);
  }

  @override
  Future<Uint8List?> readBytes(String path, int limit) async {
    final bytes = files[path];
    if (bytes == null) return null;
    if (limit <= 0) return Uint8List(0);
    return Uint8List.fromList(
      bytes.length <= limit ? bytes : bytes.sublist(0, limit),
    );
  }

  @override
  Future<String?> readText(String path) async {
    final bytes = files[path];
    if (bytes == null) return null;
    return utf8.decode(bytes, allowMalformed: true);
  }
}