// ─────────────────────────────────────────────────────────────────────────
// external_open_action.dart — «открыть файл внешней программой» из экранов
//
// Одно правило для ВСЕХ точек открытия: если расширение файла есть в
// списке «Внешнее открытие», файл запускается программой, назначенной в
// системе по умолчанию, а встроенный просмотрщик не открывается. Иначе
// вызывающий открывает своим способом (читалка, полный просмотр, плеер).
//
// Полный путь получаем у вызывающего (resolvePath): у одних экранов он
// уже есть, у других его разрешает aliasPathResolverProvider. Ошибка —
// SnackBar внизу: открытие файла не повод для модального диалога.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/external/system_open.dart' show externalOpenErrorMessage;
import '../state/external_open_settings.dart'
    show externalFileOpenerProvider, externalOpenSettingsProvider;

/// Имя файла из пути «алиас/подпуть/имя» — последний сегмент.
String fileNameFromPath(String path) {
  final i = path.lastIndexOf('/');
  return i < 0 ? path : path.substring(i + 1);
}

/// Открыть файл внешней программой, если его расширение в списке.
///
/// true — обработано: файл открыт или показана ошибка; встроенный
/// просмотрщик не нужен. false — расширения нет в списке, открывайте
/// встроенным способом.
Future<bool> openExternallyIfListed(
  BuildContext context,
  WidgetRef ref, {
  required String name,
  required Future<String?> Function() resolvePath,
}) async {
  if (!ref.read(externalOpenSettingsProvider).isExternal(name)) return false;

  String? path;
  try {
    path = await resolvePath();
  } catch (_) {
    path = null;
  }
  if (!context.mounted) return true;
  if (path == null || path.isEmpty) {
    _showError(context, 'Не удалось определить полный путь к файлу: $name');
    return true;
  }

  final result = await ref.read(externalFileOpenerProvider)(path);
  if (!context.mounted) return true;
  if (!result.isOk) {
    _showError(context, externalOpenErrorMessage(result, name));
  }
  return true;
}

/// Показать ошибку открытия внизу экрана (SnackBar).
void _showError(BuildContext context, String message) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
