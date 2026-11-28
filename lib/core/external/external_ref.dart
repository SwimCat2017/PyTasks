// ─────────────────────────────────────────────────────────────────────────
// external_ref.dart — ссылка задачи на внешнюю папку: «алиас/подпапка»
//
// Задача привязывается не к файлу, а к ПАПКЕ: самому алиасу («project»)
// или его подпапке («project/docs/2026»). В базе — только эта строка
// (код 21); абсолютных путей нет: путь алиаса своё на каждом устройстве
// (settings, ключ 'alias.path.<имя>'). Удалили алиас — ссылка осталась;
// создали заново с тем же именем — ожила.
//
// Канонический вид: сегменты через «/», без пустых и «.», БЕЗ «..» —
// вверх из алиаса выходить нельзя (чужая территория). Ручной ввод терпит
// и «\», и пробелы вокруг сегментов — нормализация чистит.
//
// Функции чистые: ни диска, ни базы (тестируются в одиночку). Пишет
// значение в базу AppState.setExternalFolder, читает и правит — блок
// «Папка» в редакторе.
// ─────────────────────────────────────────────────────────────────────────

/// Нормализованная ссылка («project/docs») или null — пусто/мусор.
/// «Мусор» — и «..» в том числе: вверх из алиаса нельзя.
String? normalizeExternalFolder(String? raw) {
  if (raw == null) return null;
  final segments = raw
      .split(RegExp(r'[\\/]'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty && s != '.')
      .toList();
  if (segments.isEmpty) return null;
  if (segments.contains('..')) return null;
  return segments.join('/');
}

/// Разобрать ссылку на алиас и подпуть: 'project' → (project, ''),
/// 'project/docs' → (project, docs). null — пусто или недопустимо.
({String alias, String sub})? splitExternalFolder(String? value) {
  final norm = normalizeExternalFolder(value);
  if (norm == null) return null;
  final i = norm.indexOf('/');
  if (i < 0) return (alias: norm, sub: '');
  return (alias: norm.substring(0, i), sub: norm.substring(i + 1));
}