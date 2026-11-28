// ─────────────────────────────────────────────────────────────────────────
// external_open_settings.dart — текст списка расширений внешнего открытия
//
// Внешнее открытие — запуск системного обработчика по умолчанию
// (см. system_open.dart). Расширения задаются текстом в настройках:
//   • по одному на строку или через «;» в строке;
//   • строка, начинающаяся с «-», — комментарий: её расширения не читаются;
//   • регистр не важен, точку можно не писать, мусор и дубликаты
//     отбрасываются.
//
// Хранится СЫРОЙ текст пользователя (с комментариями и переносами), а
// список расширений разбирается из него при чтении. Здесь — чистые
// функции без I/O. Хранение и Notifier — state/external_open_settings.dart.
// ─────────────────────────────────────────────────────────────────────────

import '../media/media_types.dart' show MediaTypes;

/// Ключ настройки в таблице settings.
const String externalOpenExtensionsKey = 'externalOpen.extensions';

/// Максимальная длина расширения без точки ('.markdown' и подобные —
/// с запасом). Слишком длинная строка — это уже не расширение.
const int externalOpenExtensionMaxLength = 24;

/// Привести ввод к виду «.ext» (нижний регистр, с точкой). null — это не
/// расширение: пусто, пробелы, путь, несколько точек, недопустимые
/// символы, слишком длинно.
String? normalizeExtension(String raw) {
  var value = raw.trim().toLowerCase();
  if (value.startsWith('.')) value = value.substring(1);
  if (value.isEmpty) return null;
  if (value.length > externalOpenExtensionMaxLength) return null;
  // Буквы/цифры в начале, дальше — «+ _ -»: реальным расширениям хватает,
  // а пути, шаблоны и мусор с пробелами/слэшами не проходят.
  if (!RegExp(r'^[a-z0-9][a-z0-9+_-]*$').hasMatch(value)) return null;
  return '.$value';
}

/// Разобрать текст настройки в список расширений.
///
/// Разделители — перенос строки и «;»; строка, начинающаяся с «-»
/// (после пробелов), целиком комментарий. Нормализация, отбрасывание
/// мусора и дубликатов (в любом регистре), порядок сохраняется.
List<String> parseExternalOpenText(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  final out = <String>[];
  for (final line in raw.split('\n')) {
    final trimmed = line.trim();
    // Комментарий: знак «-» в начале строки (после пробелов).
    if (trimmed.startsWith('-')) continue;
    for (final part in trimmed.split(';')) {
      final ext = normalizeExtension(part);
      if (ext == null || out.contains(ext)) continue;
      out.add(ext);
    }
  }
  return List<String>.unmodifiable(out);
}

/// Открывать ли файл внешней программой: его расширение есть в списке.
/// Файл без расширения (и скрытый вроде '.gitignore') — никогда.
bool isExternalOpenFile(Iterable<String> extensions, String fileName) {
  final ext = MediaTypes.extOf(fileName);
  if (ext.isEmpty) return false;
  for (final e in extensions) {
    if (e == ext) return true;
  }
  return false;
}
