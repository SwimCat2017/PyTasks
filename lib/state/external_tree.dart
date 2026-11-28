// ─────────────────────────────────────────────────────────────────────────
// external_tree.dart — виртуальное дерево внешних папок (Э4, движок)
//
// Содержимое внешней папки — НЕ данные задачи: оно живёт на диске и
// меняется без нашего ведома. Поэтому в базе его нет, а всё, что мы
// узнали за сеанс (пути алиасов, листинги, развернутости), живёт
// здесь и при перезапуске начинается с чистого листа — честно и дёшево.
//
// Правила (согласованы):
//   • лениво: листинг папки читается шлюзом при первом показе, один
//     уровень; всё дерево не читаем никогда (файлов — тысячи);
//   • кэш листингов — до конца сеанса (повторный показ без похода на
//     диск); свежие имена файлов — через refresh (вход в папку и кнопка
//     «Обновить» в панели);
//   • «развернута» — множество путей в памяти: свёрнутость виртуальной
//     папки в базу не пишется (не задача);
//   • неудача («папка недоступна») запоминается — не долбим диск на
//     каждой перерисовке; повтор — осознанное действие: тап по строке
//     ошибки или «свернуть и развернуть».
//
// Класс — движок без UI; провайдер объявлен в app_state.dart, как у
// всего состояния. Данные — immutable-снимок (copyWith), как
// AppStateData: виджеты слушают провайдер целиком.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../core/db/folder_alias_repository.dart'
    show FolderAliasRepository;
import '../core/debug_trace.dart'; // ВРЕМЕННО: трассировка
import '../core/external/external_gateway.dart'
    show ExternalEntry, ExternalFolderGateway;
import '../core/external/external_ref.dart' show splitExternalFolder;
import 'app_state.dart'
    show externalGatewayProvider, folderAliasRepositoryProvider;

/// Снимок сеансового состояния внешних папок.
class ExternalTreeData {
  const ExternalTreeData({
    this.aliasPaths = const {},
    this.listings = const {},
    this.loading = const {},
    this.failed = const {},
    this.expanded = const {},
  });

  /// Имя алиаса (нижний регистр) → его путь на этом устройстве.
  /// Отсутствие или null — путь не выбран.
  final Map<String, String?> aliasPaths;

  /// Полный путь папки → листинг (один уровень, канонический порядок).
  final Map<String, List<ExternalEntry>> listings;

  /// Папки, чей листинг сейчас читается.
  final Set<String> loading;

  /// Папки, которые пробовали прочитать — не вышло («недоступна»).
  final Set<String> failed;

  /// Развернутые виртуальные папки (полные пути). Корень задачи сюда
  /// НЕ входит: виден ли он — решает свёрнутость самой задачи.
  final Set<String> expanded;

  ExternalTreeData copyWith({
    Map<String, String?>? aliasPaths,
    Map<String, List<ExternalEntry>>? listings,
    Set<String>? loading,
    Set<String>? failed,
    Set<String>? expanded,
  }) {
    return ExternalTreeData(
      aliasPaths: aliasPaths ?? this.aliasPaths,
      listings: listings ?? this.listings,
      loading: loading ?? this.loading,
      failed: failed ?? this.failed,
      expanded: expanded ?? this.expanded,
    );
  }
}

/// Сеансовое состояние внешних папок. Все методы — от явных действий
/// или подтяжки при показе при показе; авто-повторов нет.
class ExternalTree extends Notifier<ExternalTreeData> {
  FolderAliasRepository get _aliases =>
      ref.read(folderAliasRepositoryProvider);
  ExternalFolderGateway get _gateway => ref.read(externalGatewayProvider);

  bool _aliasesLoaded = false;

  /// Общий текущий запрос путей. Параллельные вызовы (строки списка на
  /// старте) ждут ОДИН запрос, а не возвращаются сразу с пустым кэшем:
  /// иначе первый же кадр отрисовывал превью без пути алиаса, и оно
  /// пропадало до перезапуска (баг «видно только после редактора»).
  Future<void>? _aliasesFuture;

  /// Счётчик сбросов: результат запроса, пережившего invalidateAliases,
  /// не должен затирать свежие пути.
  int _aliasesVersion = 0;

  @override
  ExternalTreeData build() => const ExternalTreeData();

  // ── Пути алиасов ───────────────────────────────────────────────────────

  /// Пути всех алиасов — в кэш, лениво и один раз (после сброса —
  /// заново). Список короткий, читаем целиком.
  Future<void> ensureAliases() {
    if (_aliasesLoaded) return Future<void>.value();
    return _aliasesFuture ??= _loadAliases(_aliasesVersion);
  }

  Future<void> _loadAliases(int version) async {
    try {
      final repo = _aliases;
      final pairs = <String, String?>{};
      for (final a in await repo.list()) {
        pairs[a.name.toLowerCase()] = await repo.pathOf(a.name);
      }
      // Пока читали, пути сбросили (экран алиасов) — результат устарел.
      if (version != _aliasesVersion) return;
      _aliasesLoaded = true;
      state = state.copyWith(aliasPaths: pairs);
    } finally {
      // Следующий вызов после неудачи (или сброса) попробует снова.
      if (version == _aliasesVersion) _aliasesFuture = null;
    }
  }

  /// Пути алиасов изменились (экран алиасов): кэш устарел. Листинги и
  /// развернутости оставляем — они привязаны к полным путям, старые
  /// просто осиротеют и никому не мешают.
  void invalidateAliases() {
    _aliasesVersion++;
    _aliasesLoaded = false;
    _aliasesFuture = null;
    state = state.copyWith(aliasPaths: const {});
  }

  /// Листинги устарели целиком: «доступ ко всем файлам» выдали уже
  /// после того, как пустые ответы закэшлись. Чистим листинги,
  /// неудачи и развернутости (пути алиасов остаются): нечитанные
  /// папки снова спросятся при показе — лениво, как при старте.
  void invalidateListings() {
    state = state.copyWith(
      listings: const {},
      loading: const {},
      failed: const {},
      expanded: const {},
    );
  }

  /// Локальный путь папки задачи по значению кода 21 («алиас» или
  /// «алиас/подпапка») или null — алиаса нет / путь не выбран / мусор.
  /// Синхронно, из кэша; сперва ensureAliases.
  String? rootPathOf(String value) {
    final parts = splitExternalFolder(value);
    if (parts == null) return null;
    final root = state.aliasPaths[parts.alias.toLowerCase()];
    if (root == null || root.isEmpty) return null;
    return parts.sub.isEmpty
        ? root
        : p.joinAll([root, ...parts.sub.split('/')]);
  }

  /// Убедиться, что пути алиасов известны, и вернуть корень значения.
  Future<String?> resolveRoot(String value) async {
    await ensureAliases();
    return rootPathOf(value);
  }

  // ── Листинги ───────────────────────────────────────────────────────────

  /// Подгрузить листинг папки (один уровень), если его нет. Уже есть,
  /// читается или не удалась — тишина: авто-повтора нет.
  Future<void> ensure(String fullPath) async {
    final d = state;
    if (d.listings.containsKey(fullPath) ||
        d.loading.contains(fullPath) ||
        d.failed.contains(fullPath)) {
      return;
    }
    state = d.copyWith(loading: {...d.loading, fullPath});
    await _loadListing(fullPath);
  }

  /// Перечитать листинг папки с диска — имена файлов могли измениться
  /// во внешней программе. Старый листинг остаётся на экране, пока не
  /// придёт новый (без «Загрузка…»); прежняя неудача снимается. Папку
  /// сейчас читают — выходим: и так будет свежий ответ.
  Future<void> refresh(String fullPath) async {
    final d = state;
    if (d.loading.contains(fullPath)) return;
    state = d.copyWith(
      loading: {...d.loading, fullPath},
      failed: {...d.failed}..remove(fullPath),
    );
    await _loadListing(fullPath);
  }

  /// Общее чтение листинга: вызывающий уже пометил папку читаемой.
  /// Неудача убирает устаревший листинг — панель покажет «недоступна»,
  /// а не исчезнувшие имена.
  Future<void> _loadListing(String fullPath) async {
    final t0 = traceNowMs(); // ВРЕМЕННО
    final entries = await _gateway.listDirectory(fullPath);
    // ВРЕМЕННО
    trace(
      'tree',
      'load $fullPath entries=${entries?.length} '
          '${traceNowMs() - t0}ms',
    );
    final d = state;
    final loading = {...d.loading}..remove(fullPath);
    if (entries == null) {
      final listings = {...d.listings}..remove(fullPath);
      state = d.copyWith(
        loading: loading,
        listings: listings,
        failed: {...d.failed, fullPath},
      );
    } else {
      state = d.copyWith(
        loading: loading,
        listings: {...d.listings, fullPath: entries},
      );
    }
  }

  /// Повторить чтение неудавшейся папки — осознанный тап по строке
  /// «папка недоступна».
  Future<void> retry(String fullPath) async {
    if (!state.failed.contains(fullPath)) return;
    state = state.copyWith(failed: {...state.failed}..remove(fullPath));
    await ensure(fullPath);
  }

  // ── Развернутость ──────────────────────────────────────────────────────

  /// Развернуть/свернуть виртуальную папку. Разворачивание — заодно
  /// подгрузка листинга; неудавшаяся при разворачивании перечитается
  /// («свернуть и развернуть» = спросить ещё раз). Свернули — листинг
  /// остаётся в кэше: повторный разворот без похода на диск.
  Future<void> toggle(String fullPath) async {
    final d = state;
    if (d.expanded.contains(fullPath)) {
      state = d.copyWith(expanded: {...d.expanded}..remove(fullPath));
      return;
    }
    state = d.copyWith(
      expanded: {...d.expanded, fullPath},
      failed: {...d.failed}..remove(fullPath),
    );
    await ensure(fullPath);
  }
}