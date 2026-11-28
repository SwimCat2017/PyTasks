// ─────────────────────────────────────────────────────────────────────────
// backup_settings_test.dart — провайдер бэкапов (без файловой системы)
//
// Проверки:
//   • build() — notConfigured;
//   • load() без настройки — notConfigured;
//   • setFolder с существующей папкой — ok, путь сохраняется;
//   • setFolder с несуществующей папкой — unavailable;
//   • setFolder(null) — сброс в notConfigured;
//   • runAutoBackup без папки — false, без ошибок.
//
// БД — NativeDatabase.memory(). Реальная ФС — временная папка.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/state/app_state.dart' show appDatabaseProvider;
import 'package:py_tasks2/state/backup_settings.dart';

Future<(ProviderContainer, AppDatabase)> _make() async {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final c = ProviderContainer(
    overrides: [appDatabaseProvider.overrideWithValue(db)],
  );
  addTearDown(c.dispose);
  return (c, db);
}

void main() {
  test('build() — notConfigured', () async {
    final (c, _) = await _make();
    final s = c.read(backupSettingsProvider);
    expect(s.status, BackupFolderStatus.notConfigured);
    expect(s.folderPath, isNull);
    expect(s.entries, isEmpty);
  });

  test('load() на пустой базе — notConfigured', () async {
    final (c, _) = await _make();
    await c.read(backupSettingsProvider.notifier).load();
    expect(
      c.read(backupSettingsProvider).status,
      BackupFolderStatus.notConfigured,
    );
  });

  test('setFolder с существующей папкой — ok, путь сохранён', () async {
    final (c, db) = await _make();
    final tmp = await Directory.systemTemp.createTemp('bak_settings_');
    addTearDown(() => tmp.delete(recursive: true));

    await c.read(backupSettingsProvider.notifier).setFolder(tmp.path);
    final s = c.read(backupSettingsProvider);
    expect(s.status, BackupFolderStatus.ok);
    expect(s.folderPath, tmp.path);

    // Строка в settings есть.
    final row = await (db.select(db.settings)
          ..where((s) => s.key.equals(BackupSettings.folderKey)))
        .getSingle();
    expect(row.value, tmp.path);
  });

  test('setFolder с несуществующей папкой — unavailable', () async {
    final (c, _) = await _make();
    await c.read(backupSettingsProvider.notifier).setFolder(
          '/path/that/does/not/exist/${DateTime.now().microsecondsSinceEpoch}',
        );
    expect(
      c.read(backupSettingsProvider).status,
      BackupFolderStatus.unavailable,
    );
  });

  test('setFolder(null) — сброс в notConfigured', () async {
    final (c, db) = await _make();
    final tmp = await Directory.systemTemp.createTemp('bak_reset_');
    addTearDown(() => tmp.delete(recursive: true));

    await c.read(backupSettingsProvider.notifier).setFolder(tmp.path);
    expect(c.read(backupSettingsProvider).status, BackupFolderStatus.ok);

    await c.read(backupSettingsProvider.notifier).setFolder(null);
    expect(
      c.read(backupSettingsProvider).status,
      BackupFolderStatus.notConfigured,
    );

    // Строки в settings нет.
    final rows = await (db.select(db.settings)
          ..where((s) => s.key.equals(BackupSettings.folderKey)))
        .get();
    expect(rows, isEmpty);
  });

  test('runAutoBackup без папки — false, без ошибок', () async {
    final (c, _) = await _make();
    final ok = await c.read(backupSettingsProvider.notifier).runAutoBackup();
    expect(ok, isFalse);
    expect(c.read(backupSettingsProvider).lastError, isNull);
  });
}