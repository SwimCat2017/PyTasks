// ─────────────────────────────────────────────────────────────────────────
// system_open_android.dart — Android: ACTION_VIEW по content:// (FileProvider)
//
// Файл отдаётся системе как content:// через FileProvider: с Android 7
// прямой file:// из чужого приложения запрещён (FileUriExposedException).
// MIME определяется по расширению; не опознан — */*, пусть решает
// система. Право чтения передаётся флагом FLAG_GRANT_READ_URI_PERMISSION.
//
// Своего разрешения открытие не требует: FileProvider — часть
// androidx.core, уже подключённой Flutter-embedding'ом.
//
// Нативный код — MethodChannel 'py_tasks2/file_open' в MainActivity.kt.
// Коды ошибок: not_found / no_handler / access_denied / other.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/services.dart'
    show MethodChannel, MissingPluginException, PlatformException;

import 'external_open_result.dart';

/// Канал должен совпадать с именем в MainActivity.kt.
const MethodChannel _fileOpenChannel = MethodChannel('py_tasks2/file_open');

/// Открыть файл программой системы по умолчанию (Android).
Future<ExternalOpenResult> openWithAndroidIntent(String path) async {
  try {
    await _fileOpenChannel.invokeMethod<void>('open', {'path': path});
    return const ExternalOpenResult.opened();
  } on PlatformException catch (e) {
    return ExternalOpenResult.failed(_failureOf(e.code));
  } on MissingPluginException {
    // Канала нет — тесты/неподнятая платформа: открыть нечем.
    return const ExternalOpenResult.failed(
      ExternalOpenFailure.unsupportedPlatform,
    );
  } catch (_) {
    return const ExternalOpenResult.failed(ExternalOpenFailure.other);
  }
}

ExternalOpenFailure _failureOf(String code) {
  return switch (code) {
    'not_found' => ExternalOpenFailure.notFound,
    'no_handler' => ExternalOpenFailure.noHandler,
    'access_denied' => ExternalOpenFailure.accessDenied,
    _ => ExternalOpenFailure.other,
  };
}
