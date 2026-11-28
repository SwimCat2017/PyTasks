// ─────────────────────────────────────────────────────────────────────────
// backup_settings.dart — папка бэкапов, статус, авто-бэкап
//
// Провайдер папки и статуса (настроена/недоступна/ошибка) + запуск
// авто-бэкапа. Ключ settings: backup.folder (реальный путь на диске —
// как alias.path.<имя> в FolderAliasRepository; выбор — через
// file_picker.getDirectoryPath, тот же приём, что в aliases_screen).
//
// В op_journal НЕ пишем и _undo.run НЕ зовём: настройка вида (как
// позиция чтения и настройки читалки). Ротация и восстановление —
// это тоже не пользовательские данные, а файловые операции.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/backup/backup_service.dart';
import '../core/db/app_database.dart' show SettingsCompanion;
import 'app_state.dart' show appDatabaseProvider;

/// Статус папки бэкапов.
enum BackupFolderStatus {
  /// Пользователь ещё не выбирал папку.
  notConfigured,

  /// Путь сохранён, но папка недоступна (флешку вынули, путь удалён).
  unavailable,

  /// Путь сохранён и доступен.
  ok,
}

/// Снимок настроек бэкапа для UI.
class BackupState {
  const BackupState({
    required this.folderPath,
    required this.status,
    required this.entries,
    this.lastError,
  });

  /// Путь к папке бэкапов. null — не настроена.
  final String? folderPath;

  final BackupFolderStatus status;

  /// Список бэкапов в папке (свежие сверху). Пустой, если папки нет.
  final List<BackupEntry> entries;

  /// Последняя ошибка (недоступна папка, не удалось создать и т.п.).
  /// Показывается в UI серым; не блокирует работу.
  final String? lastError;

  BackupState copyWith({
    String? folderPath,
    BackupFolderStatus? status,
    List<BackupEntry>? entries,
    String? lastError,
    bool clearLastError = false,
  }) {
    return BackupState(
      folderPath: folderPath ?? this.folderPath,
      status: status ?? this.status,
      entries: entries ?? this.entries,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
    );
  }
}

final backupSettingsProvider =
    NotifierProvider<BackupSettings, BackupState>(BackupSettings.new);

class BackupSettings extends Notifier<BackupState> {
  static const String folderKey = 'backup.folder';

  final BackupService _service = BackupService();

  /// Папка «база» на устройстве: снимки кладутся в неё. Для бэкапов —
  /// только для восстановления (сохранить текущую базу перед подменой),
  /// рабочие бэкапы — в выбранной пользователем папке.

  @override
  BackupState build() => const BackupState(
        folderPath: null,
        status: BackupFolderStatus.notConfigured,
        entries: const [],
      );

  /// Прочитать настройку из БД, проверить доступность папки, обновить
  /// список бэкапов. Вызывается при старте (из main/home_screen) и при
  /// открытии экрана «Резервные копии». Тихо — ошибки не бросаем.
  Future<void> load() async {
    final raw = await _readSetting(folderKey);
    if (raw == null || raw.trim().isEmpty) {
      state = const BackupState(
        folderPath: null,
        status: BackupFolderStatus.notConfigured,
        entries: const [],
      );
      return;
    }
    final dir = Directory(raw);
    final accessible = await dir.exists();
    if (!accessible) {
      state = BackupState(
        folderPath: raw,
        status: BackupFolderStatus.unavailable,
        entries: const [],
      );
      return;
    }
    List<BackupEntry> entries;
    try {
      entries = await _service.listBackups(dir);
    } catch (e) {
      state = BackupState(
        folderPath: raw,
        status: BackupFolderStatus.unavailable,
        entries: const [],
        lastError: 'не удалось прочитать папку: $e',
      );
      return;
    }
    state = BackupState(
      folderPath: raw,
      status: BackupFolderStatus.ok,
      entries: entries,
    );
  }

  /// Установить папку бэкапов (реальный путь). null — сбросить.
  /// Ключ пишется до смены state: UI видит уже сохранённое (как
  /// BatchCreateHotkey.set и ReaderSettingsNotifier).
  Future<void> setFolder(String? path) async {
    if (path == null || path.trim().isEmpty) {
      await _clearSetting(folderKey);
      state = const BackupState(
        folderPath: null,
        status: BackupFolderStatus.notConfigured,
        entries: const [],
      );
      return;
    }
    final trimmed = path.trim();
    await _writeSetting(folderKey, trimmed);
    // Перечитать состояние (может быть недоступна — сразу покажем).
    await load();
  }

  /// Запустить авто-бэкап (если папка настроена и доступна).
  /// Возвращает true, если ротация/создание прошли без исключения.
  /// Ошибки — в lastError (показывает UI/баннер).
  Future<bool> runAutoBackup() async {
    final path = state.folderPath;
    if (path == null) return false; // не настроена — тихо выходим
    final dir = Directory(path);
    if (!await dir.exists()) {
      state = state.copyWith(
        status: BackupFolderStatus.unavailable,
        lastError: 'папка для бэкапа недоступна: $path',
      );
      return false;
    }
    try {
      await _service.runAutoBackup(folder: dir, now: DateTime.now());
      // После создания — перечитать список (актуальное состояние в UI).
      final entries = await _service.listBackups(dir);
      state = state.copyWith(
        status: BackupFolderStatus.ok,
        entries: entries,
        clearLastError: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        lastError: 'не удалось создать бэкап: $e',
      );
      return false;
    }
  }

  /// Восстановить базу из выбранного архива. **Перед вызовом**
  /// вызывающий закрывает appDatabaseProvider (см. BackupScreen).
  /// Возвращает null — успех; строку с ошибкой — неудачу.
  ///
  /// После успеха — состояние сбрасываем (working DB подменилась):
  /// до перезапуска любые чтения из неё — уже из старой (закрытой) базы.
  Future<String?> restoreFrom(File zipFile) async {
    final path = state.folderPath;
    if (path == null) return 'папка бэкапов не настроена';
    final dir = Directory(path);
    if (!await dir.exists()) return 'папка бэкапов недоступна';
    try {
      // ВНИМАНИЕ: вызывающий УЖЕ закрыл appDatabaseProvider — иначе
      // файл базы занят и его нельзя подменить. Значит, любые
      // дальнейшие чтения settings через drift (load(), _readSetting)
      // упадут с 'connection was closed'. Поэтому:
      //   • путь берём из state (уже прочитан), не из базы;
      //   • load() после успеха НЕ зовём — пользователь всё равно
      //     перезапустит программу (диалог это говорит), а новое
      //     состояние подхватится при следующем старте.
      // Если восстановление упало — база уже закрыта, откатиться
      // программно нельзя; пользователь перезапустит и увидит
      // текущую (неподменённую) базу.
      final err = await _service.restoreFromZip(
        zipFile: zipFile,
        backupFolder: dir,
      );
      if (err != null) return err;
      return null;
    } catch (e) {
      return 'ошибка восстановления: $e';
    }
  }

  // ── Хелперы settings ─────────────────────────────────────────────────

  Future<String?> _readSetting(String key) async {
    final db = ref.read(appDatabaseProvider);
    final q = db.select(db.settings)..where((s) => s.key.equals(key));
    return (await q.getSingleOrNull())?.value;
  }

  Future<void> _writeSetting(String key, String value) async {
    final db = ref.read(appDatabaseProvider);
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(key: key, value: value),
        );
  }

  Future<void> _clearSetting(String key) async {
    final db = ref.read(appDatabaseProvider);
    await (db.delete(db.settings)..where((s) => s.key.equals(key))).go();
  }
}