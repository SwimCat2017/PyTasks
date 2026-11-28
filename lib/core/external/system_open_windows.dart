// ─────────────────────────────────────────────────────────────────────────
// system_open_windows.dart — Windows: ShellExecuteW + проверка ассоциации
//
// dart:ffi без нативных пакетов: shell32 (ShellExecuteW) и shlwapi
// (AssocQueryStringW). ShellExecuteW запускает обработчик, назначенный
// системой по умолчанию, и возвращает код ошибки, если запуск не удался.
//
// AssocQueryStringW нужен ДО запуска: для файла без ассоциации
// ShellExecute показывает системный диалог «Чем открыть?» и сообщает об
// успехе — своей ошибки тогда не покажешь. Проверка спрашивает
// исполняемый обработчик (ASSOCSTR_EXECUTABLE), затем название
// приложения и командную строку — так ловятся и классические, и
// UWP-ассоциации.
//
// Библиотеки и функции открываются лениво (top-level final): импорт
// файла на Android/в тестах ничего не грузит.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:ffi';

import 'package:ffi/ffi.dart'
    show StringUtf16Pointer, Utf16, malloc;

import 'external_open_result.dart';

// ── Сигнатуры Win32 ────────────────────────────────────────────────────────

/// ShellExecuteW: HINSTANCE; больше 32 — успех, иначе SE_ERR_*.
typedef _ShellExecuteWNative = IntPtr Function(
  IntPtr hwnd,
  Pointer<Utf16> lpOperation,
  Pointer<Utf16> lpFile,
  Pointer<Utf16> lpParameters,
  Pointer<Utf16> lpDirectory,
  Int32 nShowCmd,
);

typedef _ShellExecuteWDart = int Function(
  int hwnd,
  Pointer<Utf16> lpOperation,
  Pointer<Utf16> lpFile,
  Pointer<Utf16> lpParameters,
  Pointer<Utf16> lpDirectory,
  int nShowCmd,
);

/// AssocQueryStringW: HRESULT; pszOut = NULL — в pcchOut только длина.
typedef _AssocQueryStringWNative = Int32 Function(
  Uint32 flags,
  Uint32 str,
  Pointer<Utf16> pszAssoc,
  Pointer<Utf16> pszExtra,
  Pointer<Utf16> pszOut,
  Pointer<Uint32> pcchOut,
);

typedef _AssocQueryStringWDart = int Function(
  int flags,
  int str,
  Pointer<Utf16> pszAssoc,
  Pointer<Utf16> pszExtra,
  Pointer<Utf16> pszOut,
  Pointer<Uint32> pcchOut,
);

final DynamicLibrary _shell32 = DynamicLibrary.open('shell32.dll');
final DynamicLibrary _shlwapi = DynamicLibrary.open('shlwapi.dll');

final _ShellExecuteWDart _shellExecuteW = _shell32
    .lookupFunction<_ShellExecuteWNative, _ShellExecuteWDart>(
      'ShellExecuteW',
    );

final _AssocQueryStringWDart _assocQueryStringW = _shlwapi
    .lookupFunction<_AssocQueryStringWNative, _AssocQueryStringWDart>(
      'AssocQueryStringW',
    );

// Значения из shlwapi.h / shellapi.h.
const int _assocfNone = 0; // ASSOCF_NONE
const int _assocStrCommand = 1; // ASSOCSTR_COMMAND
const int _assocStrExecutable = 2; // ASSOCSTR_EXECUTABLE
const int _assocStrFriendlyAppName = 4; // ASSOCSTR_FRIENDLYAPPNAME
const int _swShowNormal = 1; // SW_SHOWNORMAL

// ── Открытие ───────────────────────────────────────────────────────────────

/// Открыть файл программой системы по умолчанию (Windows).
ExternalOpenResult openWithWindowsShell(String path) {
  if (!_hasAssociation(path)) {
    return const ExternalOpenResult.failed(ExternalOpenFailure.noHandler);
  }
  final file = path.toNativeUtf16();
  final verb = 'open'.toNativeUtf16();
  try {
    // nullptr для параметров/каталога: путь и так полный.
    final result = _shellExecuteW(
      0,
      verb,
      file,
      nullptr,
      nullptr,
      _swShowNormal,
    );
    if (result > 32) return const ExternalOpenResult.opened();
    return ExternalOpenResult.failed(_failureOf(result), code: result);
  } catch (_) {
    // Библиотека/функция не нашлась — считаем, что открыть не вышло.
    return const ExternalOpenResult.failed(ExternalOpenFailure.other);
  } finally {
    malloc.free(file);
    malloc.free(verb);
  }
}

/// Есть ли у файла назначенный системой обработчик. Проверяем несколько
/// видов строки ассоциации: у UWP-приложений исполняемый путь бывает не
/// тем, что ждёт Explorer, а FriendlyAppName/командная строка — есть.
bool _hasAssociation(String path) {
  final assoc = path.toNativeUtf16();
  try {
    for (final str in const [
      _assocStrExecutable,
      _assocStrFriendlyAppName,
      _assocStrCommand,
    ]) {
      final length = malloc<Uint32>();
      try {
        length.value = 0;
        // pszOut = NULL: функция только сообщает длину строки. Нет
        // ассоциации — длина остаётся 0 (HRESULT при этом ошибочный,
        // поэтому смотрим на длину, а не на него).
        _assocQueryStringW(_assocfNone, str, assoc, nullptr, nullptr, length);
        if (length.value > 0) return true;
      } finally {
        malloc.free(length);
      }
    }
    return false;
  } catch (_) {
    return false;
  } finally {
    malloc.free(assoc);
  }
}

/// Коды ShellExecuteW → причина (SE_ERR_* из shellapi.h).
ExternalOpenFailure _failureOf(int code) {
  return switch (code) {
    2 || 3 => ExternalOpenFailure.notFound, // нет файла / пути
    5 => ExternalOpenFailure.accessDenied, // SE_ERR_ACCESSDENIED
    27 || 31 => ExternalOpenFailure.noHandler, // неполная / нет ассоциации
    _ => ExternalOpenFailure.other,
  };
}
