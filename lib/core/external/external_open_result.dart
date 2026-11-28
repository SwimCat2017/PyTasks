// ─────────────────────────────────────────────────────────────────────────
// external_open_result.dart — результат открытия файла системной программой
//
// Один тип результата на все платформы и один сборщик текста ошибки:
// экраны не знают, чем именно не открылось (ассоциация Windows, Intent
// Android), а показывают пользователю понятную причину.
//
// Чистый файл: ни I/O, ни платформы — тестируется без диска.
// ─────────────────────────────────────────────────────────────────────────

/// Почему файл не открылся внешней программой.
enum ExternalOpenFailure {
  /// Платформа не поддержана (проект — Windows и Android).
  unsupportedPlatform,

  /// Файла нет по этому полному пути.
  notFound,

  /// Нет программы, назначенной системой для этого типа файлов.
  noHandler,

  /// Нет доступа к файлу (права, занят другой программой).
  accessDenied,

  /// Прочее: система вернула код ошибки, который не классифицируется.
  other,
}

/// Результат попытки открыть файл системной программой.
class ExternalOpenResult {
  /// Открылось (программа запущена).
  const ExternalOpenResult.opened()
    : failure = null,
      code = 0;

  /// Не открылось: [failure] — причина, [code] — код платформы (0 — нет).
  const ExternalOpenResult.failed(this.failure, {this.code = 0});

  /// null — открылось.
  final ExternalOpenFailure? failure;

  /// Код платформы: Windows — возврат ShellExecuteW, Android — 0.
  /// Нужен для диагностики в тексте ошибки.
  final int code;

  bool get isOk => failure == null;
}

/// Текст ошибки для пользователя. [fileName] — имя файла для сообщения
/// («book.txt»); пустая строка — файл открылся (ошибки нет).
String externalOpenErrorMessage(ExternalOpenResult result, String fileName) {
  return switch (result.failure) {
    null => '',
    ExternalOpenFailure.unsupportedPlatform =>
      'Открытие внешней программой не поддерживается на этой платформе.',
    ExternalOpenFailure.notFound => 'Файл не найден: $fileName',
    ExternalOpenFailure.noHandler =>
      'Нет программы, назначенной для открытия файла: $fileName',
    ExternalOpenFailure.accessDenied => 'Нет доступа к файлу: $fileName',
    // Код платформы — только когда он есть: «(код 0)» ничего не значит.
    ExternalOpenFailure.other => result.code > 0
        ? 'Не удалось открыть файл: $fileName (код ${result.code})'
        : 'Не удалось открыть файл: $fileName',
  };
}
