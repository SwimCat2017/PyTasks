// ─────────────────────────────────────────────────────────────────────────
// database_factory.dart — открывает базу ФАЙЛОМ НА ДИСКЕ
//
// Тестам база нужна «в памяти» (закрыл — исчезла), приложению — на диске.
// Этот файл знает, где живёт настоящий файл py_tasks.db.
//
// Папку выбрали «Документы»: файл видно проводником — легко скопировать
// или посмотреть руками. Позже место можно сменить в одном месте — здесь.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io';

import 'package:drift/drift.dart'; // LazyDatabase
import 'package:drift/native.dart'; // NativeDatabase
import 'package:path/path.dart' as p; // join — склеить папку и имя файла
import 'package:path_provider/path_provider.dart'; // где папка документов

import '../config.dart'; // databaseFileName
import 'app_database.dart';

/// Путь к рабочей базе на диске. Один источник правды — используется
/// и openDatabaseOnDisk(), и сервисом резервных копий (backup_service).
/// Папка — «Документы» (см. шапку файла).
Future<File> databaseFile() async {
  final dir = await getApplicationDocumentsDirectory();
  return File(p.join(dir.path, databaseFileName));
}

/// Открывает базу файлом на диске — для настоящего приложения.
/// (Тестам это не нужно: там AppDatabase(NativeDatabase.memory()).)
AppDatabase openDatabaseOnDisk() {
  return AppDatabase(LazyDatabase(() async {
    final file = await databaseFile();
    // ВАЖНО: если зависнет здесь, значит проблема в библиотеке SQLite
    return NativeDatabase.createInBackground(file);
  }));
}