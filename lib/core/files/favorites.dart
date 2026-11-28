// ─────────────────────────────────────────────────────────────────────────
// favorites.dart — «Закреплено» задачи (переиспользование кода 24)
//
// Исторически код 24 хранил «вложения» (media_attachments.dart): список
// файлов, которые пользователь выбрал через диалог. Теперь этим же
// кодом хранится «Закреплено» — файлы, которые пользователь пометил
// скрепкой в файловом менеджере и галереях.
//
// ФОРМАТ НЕ МЕНЯЕТСЯ: тот же JSON [{alias, relPath}, ...]. Поэтому
// миграция не нужна — старые записи читаются как закреплённые, новые
// закреплённые читаются старым кодом.
//
// СЕМАНТИКА МЕНЯЕТСЯ:
//   • закрепляем только ФАЙЛЫ (папки в «Закреплено» не попадают);
//   • Записи — стабильный набор, а не «всё, что в папке». Порядок
//     добавления сохраняется: пользователь сам выбрал.
//   • Дубликаты не нужны, но и не ломают: contains() по (alias, relPath)
//     отвечает «уже есть», add()/remove() идемпотентны.
//
// Функции — чистые, без диска и базы. В базу пишет AppState (метод
// для кода 24), а favorites.dart — то, что вызывается из UI и тестов.
// ─────────────────────────────────────────────────────────────────────────

import '../media/media_attachments.dart'
    show MediaAttachment, parseAttachments, encodeAttachments;

/// Один «избранный» элемент. Псевдоним типа, чтобы в коде фичей
/// читалось намерение: это не «вложение», это «избранное».
typedef FavoriteItem = MediaAttachment;

/// Разобрать «избранное» из строки кода 24. Битая строка — пусто.
/// Дубликаты (alias + relPath) схлопываются, порядок первого
/// вхождения сохраняется: пользователь мог дважды тапнуть звёздочку,
/// а видеть в превью хочет один пункт.
List<FavoriteItem> parseFavorites(String? raw) {
  final parsed = parseAttachments(raw);
  final seen = <MediaAttachment>{};
  final out = <FavoriteItem>[];
  for (final a in parsed) {
    if (seen.add(a)) out.add(a);
  }
  return out;
}

/// Сериализовать в строку кода 24. Пустой список — '[]'.
String encodeFavorites(List<FavoriteItem> items) => encodeAttachments(items);

/// Есть ли уже такой элемент в избранном.
bool isFavorite(List<FavoriteItem> items, FavoriteItem candidate) =>
    items.contains(candidate);

/// Добавить, если ещё нет. Возвращает НОВЫЙ список (иммутабельно),
/// порядок добавления сохраняется: новый — в конец.
/// Если уже есть — возвращает исходный список без копирования.
List<FavoriteItem> addFavorite(
  List<FavoriteItem> items,
  FavoriteItem candidate,
) {
  if (items.contains(candidate)) return items;
  return [...items, candidate];
}

/// Убрать, если есть. Возвращает НОВЫЙ список. Если элемента не было —
/// исходный список.
List<FavoriteItem> removeFavorite(
  List<FavoriteItem> items,
  FavoriteItem candidate,
) {
  if (!items.contains(candidate)) return items;
  return [
    for (final a in items)
      if (a != candidate) a,
  ];
}

/// Переключить: был — убрать, не было — добавить. Удобно для тапа
/// по звёздочке в строке панели.
List<FavoriteItem> toggleFavorite(
  List<FavoriteItem> items,
  FavoriteItem candidate,
) {
  return items.contains(candidate)
      ? removeFavorite(items, candidate)
      : addFavorite(items, candidate);
}

/// Собрать FavoriteItem по «алиас/путь». Возвращает null — если вход
/// не разбирается (нет алиаса, пустой relPath, «..»). Использовать
/// для построения кандидата из строки файла панели.
FavoriteItem? favoriteFromKey(String? alias, String? relPath) {
  if (alias == null || alias.isEmpty) return null;
  if (relPath == null || relPath.isEmpty) return null;
  // Слэши нормализуем к '/', как везде в проекте. Ведущий '/' — мусор
  // (relPath всегда относительный): убираем.
  var rp = relPath.replaceAll('\\', '/');
  while (rp.startsWith('/')) {
    rp = rp.substring(1);
  }
  if (rp.isEmpty) return null;
  return MediaAttachment(alias: alias, relPath: rp);
}