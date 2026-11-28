// ─────────────────────────────────────────────────────────────────────────
// all_files_access.dart — «доступ ко всем файлам» на Android
//
// Чтение внешних папок на Android 11+ требует особого права
// MANAGE_EXTERNAL_STORAGE («доступ ко всем файлам»): без него папки
// видны, а файлы — нет, листинги приходят пустыми. Системного
// диалога у права не существует: приложение может только отвести
// пользователя на экран с тумблером. Право слетает при каждой
// переустановке APK — поэтому при запуске спрашиваем один раз на
// версию приложения (маркер в settings), а на экране «Алиасы» висит
// строка-предупреждение, пока права нет.
//
// Windows и прочие платформы: права не существует, оно всегда «выдано»
// — методы молча возвращают «есть», диалоги и строки не появляются.
//
// Статус и выдача — permission_handler; версия приложения (отличить
// обновление от перезапуска) — package_info_plus. Тесты подменяют
// провайдер фейком, перекрывая checkGranted / request / appVersion —
// маркер и логика «спросили в этой версии» остаются настоящими.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io' show Platform;

import 'package:package_info_plus/package_info_plus.dart' show PackageInfo;
import 'package:permission_handler/permission_handler.dart';

import '../db/app_database.dart';

class AllFilesAccess {
  AllFilesAccess(AppDatabase db) : _db = db;

  final AppDatabase _db;

  /// Ключ маркера в settings: «в этой версии спрашивали».
  static const String askedVersionKey = 'allFilesAccess.askedVersion';

  /// Право выдано? Не-Android — всегда да: права там не существует.
  Future<bool> checkGranted() async {
    if (!Platform.isAndroid) return true;
    return Permission.manageExternalStorage.status.isGranted;
  }

  /// Открыть системный экран выдачи права (тумблер нашего приложения;
  /// собственного диалога у этого права нет). Ответ — по факту
  /// возвращения пользователя: статус перечитывается, а не берётся из
  /// ответа плагина. Не-Android — тихо «выдано» (звать можно только
  /// при checkGranted == false, что бывает только на Android).
  Future<bool> request() async {
    if (!Platform.isAndroid) return true;
    await Permission.manageExternalStorage.request();
    return checkGranted();
  }

  /// Версия приложения — отличить обновление от перезапуска.
  Future<String> appVersion() async =>
      (await PackageInfo.fromPlatform()).version;

  /// Спросить при запуске? Права нет И для этой версии приложения ещё
  /// не спрашивали: обычный перезапуск молчит, обновление без права
  /// спросит ещё раз. Право есть — не спрашиваем никогда.
  Future<bool> shouldAskOnStartup() async {
    if (await checkGranted()) return false;
    return await _readMarker() != await appVersion();
  }

  /// Запомнить: «в этой версии спрашивали» (какой бы кнопкой диалог
  /// ни закрыли). Молчим до обновления; строка на «Алиасах» —
  /// постоянный ориентир, маркером не ведается.
  Future<void> markAsked() async {
    await _writeMarker(await appVersion());
  }

  Future<String?> _readMarker() async {
    final query = _db.select(_db.settings)
      ..where((s) => s.key.equals(askedVersionKey));
    return (await query.getSingleOrNull())?.value;
  }

  Future<void> _writeMarker(String value) async {
    await _db.into(_db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(key: askedVersionKey, value: value),
        );
  }
}