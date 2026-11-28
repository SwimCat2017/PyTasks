// ─────────────────────────────────────────────────────────────────────────
// backup_service.dart — резервные копии базы (ZIP) и восстановление
//
// Чистая логика без Riverpod и UI: тестируется в памяти (NativeDatabase
// или фейковый файл базы). Провайдер и экран — в state/backup_settings.dart
// и ui/backup_screen.dart.
//
// Что делает:
//   • createBackup(type) — снимает копию базы (VACUUM INTO) во временный
//     файл, упаковывает в ZIP, кладёт в папку бэкапов под именем
//     ГГГГММДД_<type>.zip. Тип: daily / weekly / monthly / yearly.
//   • rotate() — оставляет N последних на каждый тип и удаляет
//     «поглощённые» (свежий yearly делает ненужными старые monthly и т.д.).
//   • restoreFromZip(file) — проверяет целостность, сохраняет текущую
//     базу в .before-restore-*.zip, подменяет файл. Возвращает true/ошибку.
//
// Формат даты в имени: yyyyMMdd. Дата = ДАТА СОЗДАНИЯ (не «первый день
// периода»), согласовано 2026-11-18.
//
// Зависимость archive: ^4.7.1 — чистый Dart. flutter_archive не годится:
// он только Android/iOS/macOS, а Windows не поддерживает.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../config.dart' show databaseFileName;
import '../db/database_factory.dart' show databaseFile;

/// Тип резервной копии. Имя файла: `<yyyyMMdd>_<type.name>.zip`.
enum BackupType { daily, weekly, monthly, yearly }

/// Сколько последних файлов каждого типа хранить (до каскада).
/// Каскад может удалить ещё больше — см. rotate().
const Map<BackupType, int> backupLimits = {
  BackupType.daily: 7,
  BackupType.weekly: 4,
  BackupType.monthly: 12,
  BackupType.yearly: 10,
};

/// Один разобранный файл бэкапа.
class BackupEntry {
  const BackupEntry({
    required this.file,
    required this.type,
    required this.date, // локальная дата создания (из имени файла)
  });

  final File file;
  final BackupType type;
  final DateTime date;

  String get fileName => p.basename(file.path);
}

/// Разобрать имя `yyyyMMdd_<type>.zip`. null — не наш файл или мусор.
BackupEntry? parseBackupFileName(File file) {
  final name = p.basenameWithoutExtension(file.path);
  // Ожидаем ровно: 8 цифр, подчёркивание, тип.
  final m = RegExp(r'^(\d{8})_(daily|weekly|monthly|yearly)$').firstMatch(name);
  if (m == null) return null;
  final ds = m.group(1)!;
  final year = int.tryParse(ds.substring(0, 4));
  final month = int.tryParse(ds.substring(4, 6));
  final day = int.tryParse(ds.substring(6, 8));
  if (year == null || month == null || day == null) return null;
  final date = DateTime(year, month, day);
  if (date.year != year || date.month != month || date.day != day) {
    return null; // невалидная дата вроде 20260231
  }
  final type = BackupType.values.firstWhere((t) => t.name == m.group(2));
  return BackupEntry(file: file, type: type, date: date);
}

/// Сервис резервных копий. Экземпляр — один на приложение (провайдер),
/// но состояние не держит: все данные — на диске.
class BackupService {
  BackupService();

  // ── Создание ────────────────────────────────────────────────────────

  /// Создать бэкап [type] в папке [folder] с датой [now].
  /// Возвращает созданный файл. Если файл с таким именем уже есть —
  /// НЕ перезаписывает, возвращает существующий (согласовано: не дублируем).
  ///
  /// База снимается через VACUUM INTO (рекомендация drift для SQLite) —
  /// это консистентный снимок, не боится WAL. Затем снимок упаковывается
  /// в ZIP и удаляется.
  Future<File> createBackup({
    required Directory folder,
    required BackupType type,
    required DateTime now,
  }) async {
    final name = '${_yyyyMMdd(now)}_${type.name}.zip';
    final zipFile = File(p.join(folder.path, name));
    if (await zipFile.exists()) return zipFile;

    // 1. Снимок базы через VACUUM INTO (drift/SQLite: консистентно).
    final dbFile = await databaseFile();
    final tmpDb = File(p.join(folder.path, '.backup_snapshot_${now.microsecondsSinceEpoch}.db'));
    try {
      // VACUUM INTO требует, чтобы целевого файла не было.
      if (await tmpDb.exists()) await tmpDb.delete();
      final raw = sqlite3.open(dbFile.path);
      try {
        raw.execute('VACUUM INTO ?', [tmpDb.path]);
      } finally {
        raw.dispose();
      }

      // 2. ZIP: внутри — только файл базы (согласовано: без внешних файлов).
      final bytes = await tmpDb.readAsBytes();
      final archive = Archive()
        ..addFile(ArchiveFile(databaseFileName, bytes.length, bytes));
      final zipped = ZipEncoder().encode(archive);
      await zipFile.writeAsBytes(zipped, flush: true);

      // 3. Ротация — сразу после успешной записи.
      await rotate(folder);

      return zipFile;
    } finally {
      if (await tmpDb.exists()) {
        try {
          await tmpDb.delete();
        } catch (_) {
          // не удалили — не критично, tmp-файл переживёт один цикл.
        }
      }
    }
  }

  // ── Ротация ─────────────────────────────────────────────────────────

  /// Удалить старые бэкапы в [folder] по лимитам и каскаду.
  ///
  /// 1. Собрать все файлы, разобрать имена.
  /// 2. Для каждого типа оставить не более лимита (свежие по дате).
  /// 3. Каскад «срез времени»:
  ///    • есть yearly — удалить все daily/weekly/monthly с датой ≤ yearly;
  ///    • есть monthly — удалить все daily/weekly с датой ≤ monthly;
  ///    • есть weekly — удалить все daily с датой ≤ weekly.
  ///
  /// Возвращает имена удалённых файлов (для тестов/логов).
  Future<List<String>> rotate(Directory folder) async {
    final entries = <BackupEntry>[];
    await for (final e in folder.list()) {
      if (e is! File) continue;
      final parsed = parseBackupFileName(e);
      if (parsed != null) entries.add(parsed);
    }

    // Сортируем по возрастанию даты: «последние» — в конце.
    entries.sort((a, b) => a.date.compareTo(b.date));

    final toDelete = <BackupEntry>{};

    // 1. Лимиты по типам: оставить N самых свежих, всё старшее — в
    //    удаление.
    final byType = <BackupType, List<BackupEntry>>{};
    for (final e in entries) {
      byType.putIfAbsent(e.type, () => []).add(e);
    }
    final keep = <BackupEntry>{};
    for (final type in BackupType.values) {
      final list = byType[type] ?? const <BackupEntry>[];
      final limit = backupLimits[type]!;
      final start = list.length > limit ? list.length - limit : 0;
      keep.addAll(list.sublist(start));
      // Всё, что не вошло в keep, — за пределами лимита (удалить).
      for (var i = 0; i < start; i++) {
        toDelete.add(list[i]);
      }
    }

    // 2. Каскад «срез времени» — по тем, кто ещё в keep. Если файл
    //    уже удалён по лимиту, во второй проход он не попадает.
    //
    //    Ключевая идея: «срез» каждого уровня — самый свежий файл,
    //    который НЕ поглощён более крупным уровнем. Иначе monthly
    //    может оказаться «после yearly» и поглотить daily, которые
    //    надо было оставить (тест yearly-каскада это ловит).
    final kept = entries.where(keep.contains).toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    // Самый свежий файл типа [type], удовлетворяющий [filter]
    // (или самый свежий вообще — если filter == null).
    BackupEntry? latestAfter(
      BackupType type, {
      bool Function(BackupEntry e)? filter,
    }) {
      BackupEntry? out;
      for (final e in kept) {
        if (e.type != type) continue;
        if (filter != null && !filter(e)) continue;
        if (out == null || e.date.isAfter(out.date)) {
          out = e;
        }
      }
      return out;
    }

    final yearly = latestAfter(BackupType.yearly);
    // monthly «актуален» только если он СВЕЖЕЕ самого свежего yearly
    // (иначе он уже покрыт годом — его удалит yearly-каскад).
    final monthly = latestAfter(
      BackupType.monthly,
      filter: yearly == null ? null : (e) => e.date.isAfter(yearly.date),
    );
    // weekly актуален, если свежее и yearly, и monthly.
    final weekly = latestAfter(
      BackupType.weekly,
      filter: (e) {
        if (yearly != null && !e.date.isAfter(yearly.date)) return false;
        if (monthly != null && !e.date.isAfter(monthly.date)) return false;
        return true;
      },
    );

    // Удаляем всё, что НЕ СВЕЖЕЕ активного среза более крупного уровня.
    for (final e in kept) {
      // Yearly-каскад: всё не-yearly, что ≤ yearly.
      if (yearly != null &&
          e.type != BackupType.yearly &&
          !e.date.isAfter(yearly.date)) {
        toDelete.add(e);
      }
      // Monthly-каскад: daily/weekly ≤ активного monthly.
      else if (monthly != null &&
          (e.type == BackupType.daily || e.type == BackupType.weekly) &&
          !e.date.isAfter(monthly.date)) {
        toDelete.add(e);
      }
      // Weekly-каскад: daily ≤ активного weekly.
      else if (weekly != null &&
          e.type == BackupType.daily &&
          !e.date.isAfter(weekly.date)) {
        toDelete.add(e);
      }
    }

    final deleted = <String>[];
    for (final e in toDelete) {
      try {
        await e.file.delete();
        deleted.add(e.fileName);
      } catch (_) {
        // не удалили — не критично, попробуем в следующий раз.
      }
    }
    return deleted;
  }

  // ── Восстановление ──────────────────────────────────────────────────

  /// Восстановить базу из ZIP-файла [zipFile].
  ///
  /// Порядок:
  ///   1. Распаковать `py_tasks.db` во временный файл рядом с рабочей
  ///      базой (одна ФС — атомарное переименование).
  ///   2. Открыть временный как SQLite, `PRAGMA integrity_check` = 'ok'.
  ///      Не 'ok' — удалить временный, вернуть ошибку.
  ///   3. Сохранить текущую базу в `<folder>/.before-restore-<ts>.zip`
  ///      (чтобы можно было откатиться вручную).
  ///   4. Подменить файл: rename(old → .old), rename(tmp → old), delete(.old).
  ///
  /// Возвращает null при успехе, строку с ошибкой — при неудаче.
  /// **Перед вызовом закройте AppDatabase** (см. BackupScreen).
  Future<String?> restoreFromZip({
    required File zipFile,
    required Directory backupFolder,
  }) async {
    final current = await databaseFile();
    final tmp = File('${current.path}.restore_tmp');

    try {
      // 1. Распаковать.
      final bytes = await zipFile.readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);
      ArchiveFile? dbEntry;
      for (final f in archive) {
        if (f.name == databaseFileName) {
          dbEntry = f;
          break;
        }
      }
      if (dbEntry == null) {
        return 'В архиве нет файла базы ($databaseFileName)';
      }
      await tmp.writeAsBytes(dbEntry.content as List<int>, flush: true);

      // 2. Integrity check.
      final raw = sqlite3.open(tmp.path);
      try {
        final rows = raw.select('PRAGMA integrity_check;');
        final result = rows.isNotEmpty ? rows.first.values.first : null;
        if (result != 'ok') {
          return 'База в архиве повреждена: $result';
        }
      } finally {
        raw.dispose();
      }

      // 3. Сохранить текущую базу (best effort: если бэкап не удался,
      //    всё равно продолжаем — восстановление важнее).
      try {
        final name =
            'py_tasks.before-restore-${_yyyyMMdd(DateTime.now())}-'
            '${DateTime.now().hour.toString().padLeft(2, '0')}'
            '${DateTime.now().minute.toString().padLeft(2, '0')}.zip';
        final beforeZip = File(p.join(backupFolder.path, name));
        final curBytes = await current.readAsBytes();
        final a = Archive()
          ..addFile(ArchiveFile(databaseFileName, curBytes.length, curBytes));
        await beforeZip.writeAsBytes(ZipEncoder().encode(a), flush: true);
      } catch (_) {
        // best effort
      }

      // 4. Подмена (одна ФС — rename атомарен).
      final old = File('${current.path}.old');
      if (await old.exists()) await old.delete();
      await current.rename(old.path);
      try {
        await tmp.rename(current.path);
      } catch (e) {
        // Не удалось положить новую — вернуть старую на место.
        await old.rename(current.path);
        return 'Не удалось заменить файл базы: $e';
      }
      try {
        await old.delete();
      } catch (_) {}

      return null; // успех
    } catch (e) {
      if (await tmp.exists()) {
        try {
          await tmp.delete();
        } catch (_) {}
      }
      return 'Ошибка восстановления: $e';
    }
  }

  // ── Авто-бэкап: какие типы нужны сейчас ────────────────────────────

  /// Какие типы бэкапов надо сделать «сейчас» ([now]), чтобы покрыть
  /// текущие периоды. Пользователь мог пропускать запуски — поэтому
  /// проверяем не «вчера/позавчера», а «есть ли файл этого типа с датой
  /// ВНУТРИ текущего периода»:
  ///   • daily   — с датой = сегодня;
  ///   • weekly  — с датой в текущей ISO-неделе (пн–вс);
  ///   • monthly — с датой в текущем календарном месяце;
  ///   • yearly  — с датой в текущем календарном году.
  /// Возвращает список типов, для которых файла НЕТ (нужно создать).
  /// Ротация и лимиты — в rotate(); здесь только «надо/не надо».
  Future<List<BackupType>> dueTypes({
    required Directory folder,
    required DateTime now,
  }) async {
    final existing = await listBackups(folder);
    final due = <BackupType>[];
    for (final type in BackupType.values) {
      final has = existing.any((e) =>
          e.type == type && _inSamePeriod(e.date, now, type));
      if (!has) due.add(type);
    }
    return due;
  }

  /// Попадает ли [date] в тот же период, что и [now], для типа [type].
  /// daily — тот же день; weekly — та же ISO-неделя; monthly — тот же
  /// месяц; yearly — тот же год. Все сравнения — по локальным датам
  /// (время суток отбрасываем).
  static bool _inSamePeriod(DateTime date, DateTime now, BackupType type) {
    final d = DateTime(date.year, date.month, date.day);
    final n = DateTime(now.year, now.month, now.day);
    switch (type) {
      case BackupType.daily:
        return d == n;
      case BackupType.weekly:
        // ISO-неделя: понедельник — начало. Сравниваем «понедельник той
        // недели, в которую попала дата». Для простоты — по разнице дней
        // от понедельника.
        final dMon = d.subtract(Duration(days: d.weekday - 1));
        final nMon = n.subtract(Duration(days: n.weekday - 1));
        return dMon == nMon;
      case BackupType.monthly:
        return d.year == n.year && d.month == n.month;
      case BackupType.yearly:
        return d.year == n.year;
    }
  }

  /// Авто-бэкап: создать все недостающие типы за текущие периоды и
  /// прогнать ротацию. Ошибки (папка недоступна, база занята) —
  /// пробрасываются вызывающему: сервис не глотает, решает провайдер
  /// (тихо или показать баннер).
  ///
  /// Создание идёт в порядке «от крупного к мелкому»: сначала yearly,
  /// потом monthly, weekly, daily. Так после свежего yearly ротация уже
  /// удалит старые daily/weekly/monthly того же периода, и они не
  /// создаются заново (в dueTypes они станут «не нужны»).
  Future<List<BackupEntry>> runAutoBackup({
    required Directory folder,
    required DateTime now,
  }) async {
    final created = <BackupEntry>[];
    // Создаём крупные первыми. Если после создания yearly ротация
    // удалит старые daily этой же даты — что ж, следующий запуск
    // «досоздаст» daily (см. dueTypes). Но обычно даты разные —
    // large-периоды создаются только при первом запуске в году/месяце.
    for (final type in const [
      BackupType.yearly,
      BackupType.monthly,
      BackupType.weekly,
      BackupType.daily,
    ]) {
      final due = await dueTypes(folder: folder, now: now);
      if (!due.contains(type)) continue;
      final file = await createBackup(folder: folder, type: type, now: now);
      final parsed = parseBackupFileName(file);
      if (parsed != null) created.add(parsed);
    }
    return created;
  }

  // ── Сканирование папки ──────────────────────────────────────────────

  /// Список всех бэкапов в [folder], свежие сверху.
  Future<List<BackupEntry>> listBackups(Directory folder) async {
    final out = <BackupEntry>[];
    if (!await folder.exists()) return out;
    await for (final e in folder.list()) {
      if (e is! File) continue;
      final parsed = parseBackupFileName(e);
      if (parsed != null) out.add(parsed);
    }
    out.sort((a, b) => b.date.compareTo(a.date));
    return out;
  }

  static String _yyyyMMdd(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y$m$day';
  }
}