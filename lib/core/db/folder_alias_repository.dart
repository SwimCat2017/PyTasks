// ─────────────────────────────────────────────────────────────────────────
// folder_alias_repository.dart — алиасы внешних папок
//
// Алиас — короткое имя папки на диске: «project» вместо
// «C:\Projects\PY2608Tasks». Таблица folder_aliases хранит только имя
// и служебные поля: алиас — идентичность, он путешествует с базой.
// ПУТЬ — локален для устройства: в settings ключом 'alias.path.<имя>',
// синхронизации не подлежит — у каждого устройства свой.
//
// Имя: буквы любого алфавита, цифры, «_», «-»; без пробелов, слэшей
// и точек (точка не нужна, чтобы не мутить ключи 'alias.path.*').
// Уникальность — без учёта регистра. Переименования нет и не будет:
// на имя ссылаются задачи.
//
// Шаг автономный: AppState и дерево задач про алиасы пока не знают.
// ─────────────────────────────────────────────────────────────────────────

import 'package:path/path.dart' as p;

import 'app_database.dart';

class FolderAliasRepository {
  FolderAliasRepository(this._db);
  final AppDatabase _db;

  /// Префикс ключа пути в settings: 'alias.path.<имя>'.
  static const String pathKeyPrefix = 'alias.path.';

  /// Годное имя алиаса: буквы любого алфавита, цифры, «_», «-».
  /// Пустое, с пробелом, слэшем или точкой — нельзя.
  static bool isValidName(String name) =>
      RegExp(r'^[\p{L}\p{N}_-]+$', unicode: true).hasMatch(name);

  /// Все алиасы, по алфавиту без учёта регистра.
  Future<List<FolderAlias>> list() async =>
      _sorted(await _db.select(_db.folderAliases).get());

  /// Поток списка: экран подпишется — и будет перестраиваться сам.
  Stream<List<FolderAlias>> watchAll() =>
      _db.select(_db.folderAliases).watch().map(_sorted);

  /// Создать алиас. Плохое имя или совпадение без учёта регистра —
  /// ArgumentError, ничего не пишется.
  Future<void> create(String name) async {
    final checked = _checkedName(name);
    if (await _exists(checked)) {
      throw ArgumentError.value(name, 'name', 'такой алиас уже есть');
    }
    final now = DateTime.now();
    await _db.into(_db.folderAliases).insert(
          FolderAliasesCompanion.insert(
            name: checked,
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  /// Удалить алиас — вместе с ключом пути на этом устройстве.
  /// Задачи со ссылкой на имя не трогаем: создашь алиас заново —
  /// ссылки оживут сами.
  Future<void> delete(String name) async {
    final checked = _checkedName(name);
    await (_db.delete(_db.folderAliases)
          ..where((a) => a.name.equals(checked)))
        .go();
    await (_db.delete(_db.settings)
          ..where((s) => s.key.equals(_pathKey(checked))))
        .go();
  }

  /// Путь алиаса на ЭТОМ устройстве; null — путь не выбран.
  /// Регистр имени не важен: ключ пути всегда в нижнем регистре.
  Future<String?> pathOf(String name) async {
    final query = _db.select(_db.settings)
      ..where((s) => s.key.equals(_pathKey(name)));
    final row = await query.getSingleOrNull();
    return row?.value;
  }

  /// Разобрать абсолютный путь на «(алиас, путь внутри алиаса)»: чей
  /// корень — префикс пути, тот и хозяин. Алиасы внахлёст — первый по
  /// алфавиту (путь информационный: идентичность файла — отпечаток).
  /// Разделители и регистр — как на платформе (package:path).
  /// null — путь не внутри ни одного алиаса.
  Future<(String, String)?> locate(String absPath) async {
    for (final a in await list()) {
      final root = await pathOf(a.name);
      if (root == null || root.trim().isEmpty) continue;
      if (!p.isWithin(root, absPath)) continue;
      final parts = p
          .relative(absPath, from: root)
          .split(RegExp(r'[\\/]'))
          .where((s) => s.trim().isNotEmpty)
          .toList();
      if (parts.isEmpty) continue;
      return (a.name, parts.join('/'));
    }
    return null;
  }

  /// Запомнить путь. Пустая строка (или из одних пробелов) означает
  /// «не выбран»: ключ из settings удаляется.
  Future<void> setPath(String name, String path) async {
    final checked = _checkedName(name);
    if (!await _exists(checked)) {
      throw ArgumentError.value(name, 'name', 'алиаса с таким именем нет');
    }
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      await (_db.delete(_db.settings)
            ..where((s) => s.key.equals(_pathKey(checked))))
          .go();
      return;
    }
    await _db.into(_db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(key: _pathKey(checked), value: trimmed),
        );
  }

  // ── Внутреннее ──────────────────────────────────────────────────────────

  /// Проверенное имя: обрезано и валидно. Занятость — отдельно.
  String _checkedName(String name) {
    final trimmed = name.trim();
    if (!isValidName(trimmed)) {
      throw ArgumentError.value(
        name,
        'name',
        'имя алиаса: буквы, цифры, «_», «-»; без пробелов, слэшей и точек',
      );
    }
    return trimmed;
  }

  /// Алиас с таким именем есть? Регистр не важен.
  Future<bool> _exists(String name) async {
    final lower = name.toLowerCase();
    final rows = await _db.select(_db.folderAliases).get();
    return rows.any((a) => a.name.toLowerCase() == lower);
  }

  /// Ключ пути в settings: имя — в нижнем регистре.
  String _pathKey(String name) => '$pathKeyPrefix${name.toLowerCase()}';

  /// Список по алфавиту (без учёта регистра).
  List<FolderAlias> _sorted(List<FolderAlias> rows) {
    rows.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return rows;
  }
}