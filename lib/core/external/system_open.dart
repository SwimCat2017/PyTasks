// ─────────────────────────────────────────────────────────────────────────
// system_open.dart — открытие файла программой системы по умолчанию
//
// Платформы:
//   • Windows — ShellExecuteW (ассоциация Windows). Перед запуском
//     проверяем, что ассоциация вообще есть (AssocQueryStringW): без неё
//     ShellExecute показала бы свой диалог «Чем открыть?», а нужна СВОЯ
//     ошибка с понятным текстом;
//   • Android — ACTION_VIEW через FileProvider (свой MethodChannel в
//     MainActivity.kt): файл отдаётся как content://, MIME — по
//     расширению. Новых прав и новых пакетов не нужно;
//   • прочие платформы — «не поддержано» (проект собирается под
//     Windows и Android).
//
// Путь — всегда ПОЛНЫЙ: алиасы и подпути разрешает вызывающий.
// Исключений наружу нет: не открылось — результат с причиной.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io' show File, Platform;

import 'external_open_result.dart';
import 'system_open_android.dart' show openWithAndroidIntent;
import 'system_open_windows.dart' show openWithWindowsShell;

export 'external_open_result.dart';

/// Открыть файл программой системы по умолчанию по полному пути.
///
/// Пустой путь и несуществующий файл — «не найден» (на Windows
/// ShellExecuteW вернул бы то же самое, но проверка заранее одинакова
/// для обеих платформ).
Future<ExternalOpenResult> openFileWithSystem(String path) async {
  if (path.isEmpty) {
    return const ExternalOpenResult.failed(ExternalOpenFailure.notFound);
  }
  try {
    if (!await File(path).exists()) {
      return const ExternalOpenResult.failed(ExternalOpenFailure.notFound);
    }
  } catch (_) {
    // Кривой путь (символы, которых нет в файловой системе) — не файл.
    return const ExternalOpenResult.failed(ExternalOpenFailure.notFound);
  }
  if (Platform.isWindows) return openWithWindowsShell(path);
  if (Platform.isAndroid) return openWithAndroidIntent(path);
  return const ExternalOpenResult.failed(
    ExternalOpenFailure.unsupportedPlatform,
  );
}
