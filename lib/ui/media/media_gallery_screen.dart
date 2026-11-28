// ─────────────────────────────────────────────────────────────────────────
// media_gallery_screen.dart — галерея на весь экран (отдельный маршрут)
//
// Открывается кнопкой «Галерея» блока «Папка» в редакторе задачи
// (Icons.grid_view). Это ДЕЙСТВИЕ, а не режим блока: экран показывает
// папку активной панели файлового менеджера, но целиком.
//
// Устройство:
//   • сетка квадратов с обрезкой (cover, как в прежней галерее редактора),
//     виртуализация — GridView.builder: строятся только видимые ячейки,
//     поэтому каталог на ~10 тыс. картинок открывается сразу. Листинг
//     каталога — ОДИН раз на уровень; тумбнейлы генерируются только для
//     видимых ячеек;
//   • в сетке есть ПАПКИ — как в прежней галерее редактора: плитка с
//     обложкой (первая картинка внутри), значком папки и подписью; тап —
//     вход внутрь. Медиа-файлы уровня листаются в просмотре;
//   • скрепка на файле (код 24 задачи): закрепить/открепить. Папки не
//     закрепляются — только файлы;
//   • шапка — тот же путь, что в панели менеджера (FolderPathBar):
//     кликабельные сегменты, значок якоря у папки-«Галереи» и кнопка
//     «Якорь» справа (поставить/снять признак «Галерея»);
//   • выход (кнопка «Назад» или системный «назад») возвращает хозяину
//     текущую папку галереи: панель, из которой открыли, в неё и встанет.
//
// Экран ничего не знает про noteId и AppState: закрепления и якорь идут
// через колбэки хозяина (FilesBlock), как у FileManagerScreen.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/external/external_gateway.dart' show ExternalEntry;
import '../../core/files/favorites.dart'
    show FavoriteItem, isFavorite, toggleFavorite;
import '../../core/media/media_cache.dart';
import '../../core/media/media_thumb_source.dart' show MediaThumbSpec;
import '../../core/media/media_types.dart' show MediaKind, MediaTypes;
import '../../state/app_state.dart'
    show externalGatewayProvider, externalTreeProvider;
import '../../state/media_providers.dart'
    show aliasPathResolverProvider, mediaCacheProvider;
import '../../state/media_settings.dart' show mediaSettingsProvider;
import '../appearance.dart';
import '../common_controls.dart';
import '../external_open_action.dart' show openExternallyIfListed;
import '../files/folder_path_bar.dart';
import 'media_fullscreen_screen.dart';
import 'media_thumb.dart';

/// Открыть галерею на весь экран для папки [folderRef] («алиас[/подпапка]»).
///
/// Возвращает папку, в которой галерею закрыли (null — её не было):
/// хозяин переводит в неё панель менеджера.
///
/// [pinned] — текущие закрепления задачи (начальное состояние скрепок);
/// [pinsOf] — как прочитать их заново после возврата из просмотра;
/// [onTogglePin] — хозяин, который закрепит/открепит файл (alias, relPath);
/// [anchor] — папка-«Галерея» задачи (для значка в пути);
/// [onToggleAnchor] — хозяин, который поставит/снимет «Галерею» у папки.
Future<String?> openMediaGalleryScreen({
  required BuildContext context,
  required String? folderRef,
  String? anchor,
  List<FavoriteItem> pinned = const [],
  List<FavoriteItem> Function()? pinsOf,
  void Function(String alias, String relPath)? onTogglePin,
  void Function(String alias, String folderRel)? onToggleAnchor,
}) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute<String>(
      builder: (_) => MediaGalleryScreen(
        folderRef: folderRef,
        anchor: anchor,
        pinned: pinned,
        pinsOf: pinsOf,
        onTogglePin: onTogglePin,
        onToggleAnchor: onToggleAnchor,
      ),
    ),
  );
}

/// Галерея на весь экран: сетка квадратов с обрезкой, папки — плитками.
class MediaGalleryScreen extends ConsumerStatefulWidget {
  const MediaGalleryScreen({
    super.key,
    required this.folderRef,
    this.anchor,
    this.pinned = const [],
    this.pinsOf,
    this.onTogglePin,
    this.onToggleAnchor,
  });

  /// Стартовая папка: «алиас» или «алиас/подпапка».
  final String? folderRef;

  /// Папка-«Галерея» задачи («алиас[/путь]») или null — признака нет.
  final String? anchor;

  /// Закреплённые файлы задачи (код 24) на момент открытия.
  final List<FavoriteItem> pinned;

  /// Перечитать закрепления у хозяина (после просмотра). null — не
  /// перечитываем: остаёмся с тем, что было.
  final List<FavoriteItem> Function()? pinsOf;

  /// Хозяин скрепки. null — скрепок нет (только просмотр).
  final void Function(String alias, String relPath)? onTogglePin;

  /// Хозяин якоря. null — кнопка недоступна.
  final void Function(String alias, String folderRel)? onToggleAnchor;

  @override
  ConsumerState<MediaGalleryScreen> createState() => _MediaGalleryScreenState();
}

class _MediaGalleryScreenState extends ConsumerState<MediaGalleryScreen> {
  String _alias = '';
  List<String> _segments = const [];

  /// Локальная копия якоря: кнопка в галерее меняет его сразу, запись в
  /// базу — дело хозяина (он придёт со свежим значением при возврате).
  String? _anchor;

  bool _loading = true;
  bool _failed = false;

  /// Содержимое текущей папки (папки и файлы — как есть).
  List<ExternalEntry> _entries = const [];

  /// Медиа-файлы текущей папки в порядке шлюза (папки пропущены).
  List<MediaThumbSpec> _specs = const [];

  /// Кэш обложек подпапок: «alias|sub» → первый медиа-файл внутри (имя и
  /// тип — от типа зависит, откуда брать кадр: картинка / видео / PDF /
  /// иконка). null — медиа нет или папка не прочиталась.
  final Map<String, ({String name, MediaKind kind})?> _covers = {};

  /// Локальная копия закреплений: скрепка меняется мгновенно, не дожидаясь
  /// перерисовки хозяина (запись в базу — его дело).
  late List<FavoriteItem> _pinned;

  @override
  void initState() {
    super.initState();
    _pinned = List.of(widget.pinned);
    _anchor = widget.anchor;
    final parts = _splitFolder(widget.folderRef);
    if (parts == null) {
      _loading = false;
      _failed = true;
      return;
    }
    _alias = parts.$1;
    _segments = _splitRel(parts.$2);
    _load();
  }

  // ── Путь ────────────────────────────────────────────────────────────────

  /// Разбор «алиас» / «алиас/подпапка». null — битая строка.
  static (String, String)? _splitFolder(String? ref) {
    if (ref == null || ref.isEmpty) return null;
    final i = ref.indexOf('/');
    if (i < 0) return (ref, '');
    final alias = ref.substring(0, i);
    if (alias.isEmpty) return null;
    return (alias, ref.substring(i + 1));
  }

  static List<String> _splitRel(String rel) => [
        for (final s in rel.split('/'))
          if (s.trim().isNotEmpty) s.trim(),
      ];

  String get _folderRel => _segments.join('/');

  /// Текущая папка галереи: «алиас[/путь]»; '' — не задана.
  String get _folderValue {
    if (_alias.isEmpty) return '';
    return _segments.isEmpty ? _alias : '$_alias/$_folderRel';
  }

  // ── Загрузка уровня ─────────────────────────────────────────────────────

  Future<void> _load() async {
    final value = _folderValue;
    setState(() {
      _loading = true;
      _failed = false;
    });
    final abs = await ref.read(aliasPathResolverProvider)(value);
    if (!mounted || _folderValue != value) return;
    if (abs == null || abs.isEmpty) {
      setState(() {
        _loading = false;
        _failed = true;
      });
      return;
    }
    // Листинг уровня — ровно один раз на переход.
    final entries = await ref.read(externalGatewayProvider).listDirectory(abs);
    if (!mounted || _folderValue != value) return;
    if (entries == null) {
      setState(() {
        _loading = false;
        _failed = true;
      });
      return;
    }
    final specs = <MediaThumbSpec>[];
    for (final e in entries) {
      if (e.isFolder) continue; // папки — отдельными плитками
      final kind = MediaTypes.kindOf(e.name);
      if (kind == null) continue;
      specs.add(
        MediaThumbSpec(
          alias: _alias,
          relPath: _folderRel.isEmpty ? e.name : '$_folderRel/${e.name}',
          kind: kind,
          name: e.name,
          size: e.size,
          mtimeMs: e.modified.millisecondsSinceEpoch,
        ),
      );
    }
    setState(() {
      _loading = false;
      _failed = false;
      _entries = entries;
      _specs = specs;
    });
    _fillCovers();
  }

  /// Обложки подпапок: первый медиа-файл внутри (как в прежней галерее,
  /// но не только картинка: у видео обложкой станет кадр, у PDF — первая
  /// страница). Лениво, по одной папке за раз; результат — в кэш на время
  /// экрана.
  Future<void> _fillCovers() async {
    final alias = _alias;
    final base = _folderRel;
    final folders = [
      for (final e in _entries)
        if (e.isFolder) e.name,
    ];
    final gateway = ref.read(externalGatewayProvider);
    final resolver = ref.read(aliasPathResolverProvider);
    var changed = false;
    for (final name in folders) {
      final sub = base.isEmpty ? name : '$base/$name';
      final key = '$alias|$sub';
      if (_covers.containsKey(key)) continue;
      final abs = await resolver('$alias/$sub');
      final inner = abs == null ? null : await gateway.listDirectory(abs);
      if (!mounted) return;
      _covers[key] = inner == null ? null : _firstMediaFile(inner);
      changed = true;
    }
    if (changed && mounted) setState(() {});
  }

  /// Первый медиа-файл папки (имя + тип). Папки не раскрываем.
  static ({String name, MediaKind kind})? _firstMediaFile(
    List<ExternalEntry> entries,
  ) {
    for (final e in entries) {
      if (e.isFolder) continue;
      final kind = MediaTypes.kindOf(e.name);
      if (kind == null) continue;
      return (name: e.name, kind: kind);
    }
    return null;
  }

  // ── Навигация ───────────────────────────────────────────────────────────

  void _enter(String name) {
    setState(() => _segments = [..._segments, name]);
    _load();
  }

  void _goUp() {
    if (_segments.isEmpty) return;
    setState(() => _segments = _segments.sublist(0, _segments.length - 1));
    _load();
  }

  /// Тап по сегменту пути: 0 — корень алиаса, i — первые i сегментов.
  void _jumpTo(int index) {
    if (index <= 0) {
      if (_segments.isEmpty) return;
      setState(() => _segments = const []);
    } else {
      if (index >= _segments.length) return;
      setState(() => _segments = _segments.sublist(0, index));
    }
    _load();
  }

  /// Выход: вернуть хозяину папку, в которой закрыли галерею.
  void _exit() {
    final value = _folderValue;
    Navigator.of(context).pop<String>(value.isEmpty ? null : value);
  }

  // ── Якорь и скрепки ─────────────────────────────────────────────────────

  /// Кнопка «Якорь»: текущая папка → «Галерея»; уже она — снять признак.
  void _toggleAnchor() {
    if (_alias.isEmpty) return;
    final value = _folderValue;
    setState(() => _anchor = _anchor == value ? null : value);
    widget.onToggleAnchor?.call(_alias, _folderRel);
  }

  /// Скрепка: локально — сразу, в базу — через хозяина.
  void _togglePin(MediaThumbSpec spec) {
    final item = FavoriteItem(alias: spec.alias, relPath: spec.relPath);
    setState(() => _pinned = toggleFavorite(_pinned, item));
    widget.onTogglePin?.call(spec.alias, spec.relPath);
  }

  /// Тап по ячейке — полноэкранный просмотр; на возврате перечитываем
  /// закрепления (в просмотре их можно менять). Расширение из списка
  /// «Внешнее открытие» важнее просмотра — тогда запускаем системную
  /// программу.
  Future<void> _openViewer(int index, MediaCache cache) async {
    final spec = _specs[index];
    if (await openExternallyIfListed(
      context,
      ref,
      name: spec.name,
      resolvePath: () async => _absOf(spec),
    )) {
      return;
    }
    if (!mounted) return;
    await openMediaFullscreen(
      context: context,
      specs: _specs,
      initialIndex: index,
      cache: cache,
      pathFor: _absOf,
      // Как запускать видео — из настроек медиа.
      videoStartMode: ref.read(mediaSettingsProvider).videoStartMode,
      // Скрепка в панели просмотра — тот же хозяин, что у ячеек галереи.
      pinnedOf: widget.onTogglePin == null
          ? null
          : (spec) => isFavorite(
                _pinned,
                FavoriteItem(alias: spec.alias, relPath: spec.relPath),
              ),
      onTogglePin: widget.onTogglePin == null ? null : _togglePin,
    );
    if (!mounted) return;
    final fresh = widget.pinsOf?.call();
    if (fresh == null) return;
    setState(() => _pinned = List.of(fresh));
  }

  String _absOf(MediaThumbSpec spec) {
    final tree = ref.read(externalTreeProvider.notifier);
    final root = tree.rootPathOf(spec.alias);
    if (root == null) return '';
    return '$root/${spec.relPath}';
  }

  // ── Сборка ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final cache = ref.watch(mediaCacheProvider).value;
    // Системный «назад» — тоже выход с папкой: маршрут закрываем сами,
    // чтобы хозяин получил результат.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _exit();
      },
      child: Scaffold(
        backgroundColor: AppAppearance.background,
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(child: _buildBody(cache)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      child: Row(
        children: [
          SmallIconButton(
            tooltip: 'Назад',
            icon: Icons.arrow_back,
            onPressed: _exit,
          ),
          const SizedBox(width: 4),
          SmallIconButton(
            tooltip: 'Вверх',
            icon: Icons.arrow_upward,
            onPressed: _segments.isEmpty ? null : _goUp,
          ),
          const SizedBox(width: 4),
          // Путь — как в панели менеджера: кликабельные сегменты, якорь
          // у папки-«Галереи», кнопка якоря справа.
          Expanded(
            child: _alias.isEmpty
                ? const Text(
                    'Галерея',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppAppearance.titleFontSize,
                      color: AppAppearance.textPrimary,
                    ),
                  )
                : FolderPathBar(
                    alias: _alias,
                    segments: _segments,
                    anchor: _anchor,
                    color: AppAppearance.textPrimary,
                    onSegmentTap: _jumpTo,
                    onToggleAnchor:
                        widget.onToggleAnchor == null ? null : _toggleAnchor,
                  ),
          ),
          if (!_loading && !_failed) ...[
            const SizedBox(width: 8),
            Text(
              '${_specs.length}',
              style: const TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: AppAppearance.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody(MediaCache? cache) {
    if (_loading) {
      return const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (_alias.isEmpty) return _message('Папка не задана');
    if (_failed) return _message('Папка недоступна');
    final tiles = _tiles();
    if (tiles.isEmpty) return _message('пусто');
    if (cache == null) return const SizedBox.shrink();
    return _buildGrid(cache, tiles);
  }

  Widget _message(String text) => Center(
        child: Text(
          text,
          style: const TextStyle(
            fontSize: AppAppearance.previewFontSize,
            color: AppAppearance.textSecondary,
          ),
        ),
      );

  /// Уровень → плитки. Сначала подпапки, затем медиа-файлы.
  List<_GalleryTile> _tiles() => [
        for (final e in _entries)
          if (e.isFolder) _GalleryTile.folder(e.name, _coverOf(e.name)),
        for (var i = 0; i < _specs.length; i++) _GalleryTile.file(i),
      ];

  /// Обложка подпапки: первый медиа-файл внутри (null — нет листинга).
  MediaThumbSpec? _coverOf(String folderName) {
    final sub = _folderRel.isEmpty ? folderName : '$_folderRel/$folderName';
    final cover = _covers['$_alias|$sub'];
    if (cover == null) return null;
    return MediaThumbSpec(
      alias: _alias,
      relPath: '$sub/${cover.name}',
      kind: cover.kind,
      name: cover.name,
      size: 0,
      mtimeMs: 0,
    );
  }

  Widget _buildGrid(MediaCache cache, List<_GalleryTile> tiles) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // Колонки — от ширины: ячейка не мельче mediaGalleryCell.
        final cols = (width / AppAppearance.mediaGalleryCell).floor();
        final safeCols = cols < 1 ? 1 : cols;
        final cell = AppAppearance.mediaGallerySquare(
          width: width,
          cols: safeCols,
        );
        return GridView.builder(
          padding: EdgeInsets.zero,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: safeCols,
            mainAxisSpacing: AppAppearance.mediaPreviewGap,
            crossAxisSpacing: AppAppearance.mediaPreviewGap,
          ),
          itemCount: tiles.length,
          itemBuilder: (context, i) => _buildTile(tiles[i], cache, cell),
        );
      },
    );
  }

  Widget _buildTile(_GalleryTile tile, MediaCache cache, double cell) {
    final name = tile.folderName;
    if (name != null) {
      return _folderTile(name, tile.cover, cache, cell);
    }
    final spec = _specs[tile.fileIndex];
    return SizedBox(
      width: cell,
      height: cell,
      child: Stack(
        children: [
          Positioned.fill(
            child: MediaThumb(
              spec: spec,
              cache: cache,
              sourceAbsPath: _absOf(spec),
              targetWidth: cell,
              onTap: () => _openViewer(tile.fileIndex, cache),
            ),
          ),
          // Скрепка — как в галерее редактора: только у файлов.
          if (widget.onTogglePin != null)
            Positioned(
              top: AppAppearance.mediaOverlayInsetTop,
              right: AppAppearance.mediaOverlayInsetSide,
              child: _pinButton(spec),
            ),
        ],
      ),
    );
  }

  /// Плитка папки: обложка (первая картинка внутри) или значок папки,
  /// метка папки слева сверху и подпись снизу. Тап — внутрь.
  Widget _folderTile(
    String name,
    MediaThumbSpec? cover,
    MediaCache cache,
    double size,
  ) {
    return SizedBox(
      width: size,
      height: size,
      child: InkWell(
        onTap: () => _enter(name),
        child: Stack(
          children: [
            Positioned.fill(
              child: cover == null
                  ? _folderPlaceholder()
                  : MediaThumb(
                      spec: cover,
                      cache: cache,
                      sourceAbsPath: _absOf(cover),
                      targetWidth: size,
                    ),
            ),
            // Значок папки поверх обложки: на снимке внутри папки скрепки
            // нет, и без метки обложку легко принять за обычный файл.
            if (cover != null)
              Positioned(
                top: AppAppearance.mediaOverlayInsetTop,
                left: AppAppearance.mediaOverlayInsetSide,
                child: IgnorePointer(
                  child: SizedBox(
                    width: 26,
                    height: 26,
                    child: Center(
                      child: MediaOverlayGlyph(
                        icon: Icons.folder,
                        color: AppAppearance.mediaOverlayIcon,
                      ),
                    ),
                  ),
                ),
              ),
            // Подпись «папка» поверх обложки — тонкая плашка снизу.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                color: AppAppearance.mediaOverlayPlate,
                child: Row(
                  children: [
                    const Icon(
                      Icons.folder_outlined,
                      size: 12,
                      color: AppAppearance.textSecondary,
                    ),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: AppAppearance.previewFontSize,
                          color: AppAppearance.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _folderPlaceholder() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppAppearance.mediaThumbPlaceholder,
        border: Border.all(
          color: AppAppearance.textSecondary,
          width: AppAppearance.mediaThumbBorderWidth,
        ),
        borderRadius: BorderRadius.circular(AppAppearance.mediaThumbRadius),
      ),
      child: const Center(
        child: Icon(
          Icons.folder_outlined,
          size: AppAppearance.iconSize,
          color: AppAppearance.textSecondary,
        ),
      ),
    );
  }

  Widget _pinButton(MediaThumbSpec spec) {
    final pinned = isFavorite(
      _pinned,
      FavoriteItem(alias: spec.alias, relPath: spec.relPath),
    );
    return MediaOverlayButton(
      tooltip: pinned ? 'Открепить' : 'Закрепить',
      icon: Icons.attach_file,
      color: pinned
          ? AppAppearance.mediaOverlayIcon
          : AppAppearance.mediaOverlayIconIdle,
      rotation: pinned ? AppAppearance.pinPinnedAngle : 0,
      onPressed: () => _togglePin(spec),
    );
  }
}

/// Плитка уровня: подпапка (с обложкой) или медиа-файл.
class _GalleryTile {
  const _GalleryTile.folder(this.folderName, this.cover) : fileIndex = -1;

  const _GalleryTile.file(this.fileIndex) : folderName = null, cover = null;

  /// Имя подпапки (null у файла).
  final String? folderName;

  /// Обложка подпапки — первая картинка внутри (null — нет).
  final MediaThumbSpec? cover;

  /// Позиция файла в списке медиа уровня — индекс для просмотра.
  final int fileIndex;
}
