// ─────────────────────────────────────────────────────────────────────────
// media_attachments.dart — вложения обычной задачи (код 24)
//
// Одна запись — ссылка на файл в алиасе: {alias, relPath}. Никаких
// абсолютных путей в базе: путь свой на каждом устройстве, алиас
// одинаков. Парсер терпим к мусору — как остальные JSON-атрибуты
// проекта (habitConfigFromJson, fileReadingOf): битая строка не роняет
// чтение, а даёт пустой список.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert' show jsonDecode, jsonEncode;

/// Одна ссылка на медиа-файл: алиас + относительный путь внутри него.
/// Иммутабельная — сравнивать и хранить безопасно.
class MediaAttachment {
  const MediaAttachment({required this.alias, required this.relPath});

  /// Имя алиаса (совпадает с folder_aliases.name).
  final String alias;

  /// Путь внутри алиаса, всегда с '/' как разделителем.
  /// Пример: 'photos/2026/09/IMG_0001.jpg'.
  final String relPath;

  Map<String, dynamic> toJson() => {'alias': alias, 'relPath': relPath};

  /// Терпимый разбор одной записи. Нет полей или типы не те — null.
  static MediaAttachment? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final alias = raw['alias'];
    final relPath = raw['relPath'];
    if (alias is! String || alias.isEmpty) return null;
    if (relPath is! String || relPath.isEmpty) return null;
    return MediaAttachment(alias: alias, relPath: relPath);
  }

  @override
  bool operator ==(Object other) =>
      other is MediaAttachment &&
      other.alias == alias &&
      other.relPath == relPath;

  @override
  int get hashCode => Object.hash(alias, relPath);
}

/// Разобрать JSON-массив вложений. null/мусор — пустой список. Записи
/// без обязательных полей пропускаются. Дубликаты не схлопываем: если
/// пользователь добавил файл дважды — это осознанный выбор, а не ошибка.
List<MediaAttachment> parseAttachments(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return const []; // битый JSON — как будто вложений нет
  }
  if (decoded is! List) return const [];
  final out = <MediaAttachment>[];
  for (final item in decoded) {
    final a = MediaAttachment.fromJson(item);
    if (a != null) out.add(a);
  }
  return out;
}

/// Сериализовать вложения в JSON. Пустой список — '[]' (строка есть,
/// но «ничего не приложено»; это валидное состояние, отличается от
/// отсутствия атрибута). null-элементы на входе отбрасываются.
String encodeAttachments(List<MediaAttachment> items) {
  return jsonEncode([for (final a in items) a.toJson()]);
}