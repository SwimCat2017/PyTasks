// ─────────────────────────────────────────────────────────────────────────
// view_store.dart — хранилище ОТКЛОНЕНИЙ настроек вида
//
// Дефолты живут в коде (ViewRegistry). Здесь — только то, что пользователь
// ЯВНО поменял: 'view.<код>' → значение. Не менял настройку — строки в
// базе нет, решатель берёт дефолт. Удалил строку — снова дефолт.
//
// Та же философия, что у параметров задач: «нет строки — наследуй».
// ─────────────────────────────────────────────────────────────────────────

import '../db/app_database.dart';
import 'view_resolver.dart';

class ViewStore {
  ViewStore(this._db);
  final AppDatabase _db;

  /// Загружает все отклонения вида в карту для решателя:
  /// 'view.<код>' → значение. Ключи без префикса 'view.' (например
  /// device_id) игнорируются — они не от нас.
  Future<Map<String, String>> loadOverrides() async {
    final rows = await _db.select(_db.settings).get();
    return {
      for (final r in rows)
        if (r.key.startsWith('view.')) r.key: r.value,
    };
  }

  /// Сохранить отклонение для элемента [code] (например 'reviewsButton').
  /// В базе появится строка 'view.<код>' → значение.
  Future<void> setOverride(String code, String value) async {
    await _db.into(_db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: ViewResolver.settingsKey(code),
            value: value,
          ),
        );
  }

  /// Удалить отклонение: с этого момента снова действует дефолт из кода.
  Future<void> clearOverride(String code) async {
    await (_db.delete(_db.settings)
          ..where((s) => s.key.equals(ViewResolver.settingsKey(code))))
        .go();
  }
}