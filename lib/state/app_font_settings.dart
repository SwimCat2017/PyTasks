// ─────────────────────────────────────────────────────────────────────────
// app_font_settings.dart — настройка «Шрифт программы»
//
// Хранение — settings, ключ 'appearance.font' (код AppFont). Нет строки —
// дефолт из кода (TikTok Sans). Провайдер — NotifierProvider, как у
// настроек медиа и читалки.
//
// Журнала отмены здесь нет: шрифт — настройка вида, а не действие
// пользователя над данными (как readerSettingsProvider).
//
// Загрузка — в splash_gate.dart сразу после базы, ДО показа главного
// экрана: тема (main.dart) слушает провайдер, поэтому выбранный шрифт
// применяется без перезапуска и без «перескока» текста на старте.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/appearance/app_font.dart' show AppFont, appFontFromCode;
import '../core/db/app_database.dart' show SettingsCompanion;
import 'app_state.dart' show appDatabaseProvider;

final appFontSettingsProvider =
    NotifierProvider<AppFontSettingsNotifier, AppFont>(
  AppFontSettingsNotifier.new,
);

/// Хранение и применение выбранного шрифта программы.
class AppFontSettingsNotifier extends Notifier<AppFont> {
  /// Ключ настройки в таблице settings.
  static const String fontKey = 'appearance.font';

  @override
  AppFont build() => AppFont.tiktokSans;

  /// Прочитать шрифт из базы. Нет строки/мусор — TikTok Sans (дефолт).
  /// Состояние меняется только при отличии — лишних уведомлений нет.
  Future<void> load() async {
    final next = appFontFromCode(await _readSetting(fontKey));
    if (state != next) state = next;
  }

  /// Выбрать шрифт программы. Запись в базу — ДО смены state (как в
  /// остальных настройках): экран видит уже сохранённое.
  Future<void> setFont(AppFont font) async {
    if (state == font) return;
    await _writeSetting(fontKey, font.code);
    state = font;
  }

  // SQL настройки — свой: прецеденты (ViewStore, ReaderSettingsNotifier,
  // MediaSettingsNotifier) держат свой доступ к settings.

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
}
