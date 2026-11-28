// ─────────────────────────────────────────────────────────────────────────
// external_open_settings.dart — состояние настроек внешнего открытия
// (settings 'externalOpen.extensions')
//
// Хранится СЫРОЙ текст пользователя: комментарии («-» в начале строки) и
// переносы должны переживать закрытие программы. Список расширений
// разбирается из текста при чтении (core/external/external_open_settings).
// Строки настройки нет — пустой текст (внешнее открытие не используется).
// Журнала отмены нет: это настройка вида, а не данные задачи.
//
// Провайдер открывателя (externalFileOpenerProvider) живёт здесь же:
// экраны зовут его вместо прямой платформенной функции, а тесты
// подменяют фейком и не запускают внешние программы.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart' show SettingsCompanion;
import '../core/external/external_open_settings.dart'
    show
        externalOpenExtensionsKey,
        isExternalOpenFile,
        parseExternalOpenText;
import '../core/external/system_open.dart'
    show ExternalOpenResult, openFileWithSystem;
import 'app_state.dart' show appDatabaseProvider;

/// Открыть файл системной программой по полному пути. Тип — ради
/// подмены в тестах: настоящая функция трогает ОС.
typedef ExternalFileOpener = Future<ExternalOpenResult> Function(String path);

/// Открыватель по умолчанию — платформенный запуск.
final externalFileOpenerProvider = Provider<ExternalFileOpener>(
  (ref) => openFileWithSystem,
);

/// Снимок настройки: текст пользователя + разобранные из него расширения.
class ExternalOpenSettings {
  ExternalOpenSettings(String text)
    : text = text,
      extensions = List<String>.unmodifiable(parseExternalOpenText(text));

  /// Текст как ввёл пользователь: с комментариями и переносами.
  final String text;

  /// Нормализованные расширения ('.docx'), в порядке текста.
  final List<String> extensions;

  /// Открывать ли файл [fileName] внешней программой.
  bool isExternal(String fileName) => isExternalOpenFile(extensions, fileName);
}

/// Notifier настроек. load() — при старте (splash_gate.dart после базы)
/// и из тестов; setText пишет текст в базу и меняет state.
class ExternalOpenSettingsNotifier extends Notifier<ExternalOpenSettings> {
  @override
  ExternalOpenSettings build() => ExternalOpenSettings('');

  /// Прочитать текст из базы (одна строка settings). Ошибка чтения —
  /// пустой текст: настройка не критична, программа живёт на дефолте.
  Future<void> load() async {
    try {
      final db = ref.read(appDatabaseProvider);
      final query = db.select(db.settings)
        ..where((s) => s.key.equals(externalOpenExtensionsKey));
      final row = await query.getSingleOrNull();
      final text = row?.value ?? '';
      if (text == state.text) return;
      state = ExternalOpenSettings(text);
    } catch (_) {
      // База не открылась — остаёмся на пустом тексте.
    }
  }

  /// Сохранить текст настроек. Пусто/одни пробелы — строку настройки
  /// стираем (нет значения — нет строки), иначе пишем текст как есть:
  /// комментарии и переносы — часть настройки.
  Future<void> setText(String text) async {
    if (text == state.text) return;
    if (text.trim().isEmpty) {
      await _delete();
      state = ExternalOpenSettings('');
      return;
    }
    await _write(text);
    state = ExternalOpenSettings(text);
  }

  // ── Внутреннее ─────────────────────────────────────────────────────────

  Future<void> _write(String value) async {
    final db = ref.read(appDatabaseProvider);
    await db.into(db.settings).insertOnConflictUpdate(
      SettingsCompanion.insert(key: externalOpenExtensionsKey, value: value),
    );
  }

  Future<void> _delete() async {
    final db = ref.read(appDatabaseProvider);
    await (db.delete(db.settings)
          ..where((s) => s.key.equals(externalOpenExtensionsKey)))
        .go();
  }
}

final externalOpenSettingsProvider =
    NotifierProvider<ExternalOpenSettingsNotifier, ExternalOpenSettings>(
      ExternalOpenSettingsNotifier.new,
    );
