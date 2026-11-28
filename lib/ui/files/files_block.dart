// ─────────────────────────────────────────────────────────────────────────
// files_block.dart — блок «Папка» редактора задачи
//
// Задача-папка (код 21) в редакторе показывает не поля «алиас/подпапка»
// (их больше нет), а живой файловый менеджер: одна панель или две, если
// ширина позволяет; в однопанельном режиме — свайп между левой и правой.
//
// ВИД ОДИН — «Файловый менеджер». Прежняя кнопка-переключатель «Галерея»
// (галерея прямо в редакторе) удалена: осталась кнопка-действие
// «Галерея» (Icons.grid_view, иконка от удалённой кнопки) — она
// открывает полноэкранную галерею папки АКТИВНОЙ панели. Вернувшись,
// эта же панель переходит в ту папку, в которой закончила галерея:
// менеджер и полноэкранная галерея — два способа одной задачи, их пути
// связаны.
//
// ЯКОРЬ — признак «Галерея» у задачи (код 23) вместе с папкой (код 21):
//   • кнопка «Якорь» в шапке панели и в шапке полноэкранной галереи
//     ставит текущую папку «Галереей»; если она уже «Галерея» — признак
//     снимается (код 23 стирается, папка остаётся);
//   • в пути панели и галереи слева от папки-«Галереи» рисуется значок
//     якоря; установка якоря обновляет обе панели (состояние одно).
//
// ЧТО ЖИВЁТ В БАЗЕ, А ЧТО ЗДЕСЬ:
//   • 26/27 — позиция левой/правой панели вплоть до файла: пишется сразу
//     при каждом шаге навигации и выделении файла (AppState.setFilePanelPath);
//   • 24 — «избранное» задачи = медиа-вложения: скрепка в панели и в
//     галерее пишет сразу (AppState.toggleFavoriteFile);
//   • 21 — папка задачи: пишется при включении блока и при установке
//     якоря (это и есть «Галерея» задачи);
//   • 23 — тип «галерея».
// Всё — через undo: каждое действие отменяется отдельно (Ctrl+Z).
//
// Блок ни о чём не спрашивает редактор: он сам читает и пишет AppState,
// редактору достаточно «показать блок» (кнопка «Папка» внизу).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/debug_trace.dart'; // ВРЕМЕННО: трассировка
import '../../core/external/external_ref.dart' show splitExternalFolder;
import '../../core/media/media_attachments.dart' show MediaAttachment;
import '../../state/app_state.dart'
    show appStateProvider, folderAliasRepositoryProvider;
import '../appearance.dart';
import '../common_controls.dart'
    show BorderedIconButton, SectionLabel, ToggleIconButton;
import '../media/media_gallery_screen.dart';
import 'file_manager_screen.dart';

class FilesBlock extends ConsumerStatefulWidget {
  const FilesBlock({super.key, required this.noteId});

  final int noteId;

  @override
  ConsumerState<FilesBlock> createState() => _FilesBlockState();
}

class _FilesBlockState extends ConsumerState<FilesBlock> {
  /// Активная панель менеджера: из её папки открывается галерея, и в неё
  /// же возвращается папка, в которой закончила галерея.
  FilePanelSide _activeSide = FilePanelSide.left;

  /// Текущие папки панелей («алиас[/подпуть]», '' — список алиасов).
  /// Панель сообщает их сразу и при каждом шаге (onFolderChanged) — это
  /// папка без выделенного файла.
  final Map<FilePanelSide, String> _panelFolders = {};

  @override
  void initState() {
    super.initState();
    // Включили блок у задачи без папки — пишем код 21 (первое место:
    // левая панель, иначе первый алиас). Одно действие — один Ctrl+Z.
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureTaskFolder());
  }

  /// Код 21 у задачи ещё не задан — поставить его, иначе задача не
  /// станет «папкой» (и блок не вернётся при повторном открытии).
  Future<void> _ensureTaskFolder() async {
    if (!mounted) return;
    final app = ref.read(appStateProvider.notifier);
    if (app.externalFolderOf(widget.noteId) != null) return;
    var folder = _panelFolders[FilePanelSide.left];
    if (folder == null || folder.isEmpty) {
      // Левая панель уже могла стоять в алиасе (сохранённые 26/27).
      final left = splitExternalFolder(
        app.filePanelPathOf(widget.noteId, 0),
      );
      folder = left?.alias;
    }
    if (folder == null || folder.isEmpty) {
      try {
        final aliases = await ref.read(folderAliasRepositoryProvider).list();
        if (aliases.isNotEmpty) folder = aliases.first.name;
      } catch (_) {
        folder = null;
      }
    }
    if (!mounted || folder == null || folder.isEmpty) return;
    _panelFolders[FilePanelSide.left] = folder;
    await app.setExternalFolder(widget.noteId, folder);
  }

  void _onPathChanged(FilePanelSide side, String alias, String relPath) {
    ref.read(appStateProvider.notifier).setFilePanelPath(
          widget.noteId,
          side == FilePanelSide.left ? 0 : 1,
          _valueOf(alias, relPath),
        );
  }

  void _onFolderChanged(FilePanelSide side, String alias, String folderRel) {
    _panelFolders[side] = _valueOf(alias, folderRel) ?? '';
  }

  void _onActiveSideChanged(FilePanelSide side) {
    if (_activeSide == side) return;
    // Перерисовка нужна для кнопки «Галерея»: от активной стороны зависит
    // папка, из которой она откроется (и не приглушена ли она).
    setState(() => _activeSide = side);
  }

  /// Скрепка: закрепить/открепить файл задачи (код 24). Одно действие —
  /// одна группа Ctrl+Z (AppState.toggleFavoriteFile).
  void _togglePin(String alias, String relPath) {
    ref.read(appStateProvider.notifier).toggleFavoriteFile(
          widget.noteId,
          MediaAttachment(alias: alias, relPath: relPath),
        );
  }

  void _onToggleFavorite(FilePanelSide side, String alias, String relPath) {
    _togglePin(alias, relPath);
  }

  /// Папка-«Галерея» задачи: код 21 при включённом коде 23, иначе null.
  String? _anchorValue() {
    final app = ref.read(appStateProvider.notifier);
    return app.isGalleryOf(widget.noteId)
        ? app.externalFolderOf(widget.noteId)
        : null;
  }

  /// Стартовая папка полноэкранной галереи — папка активной панели.
  /// Панель в списке алиасов (или ещё не отчиталась) — папка задачи.
  /// Пусто — галерею открывать не из чего (кнопка приглушена).
  String _galleryStart() {
    final own = _panelFolders[_activeSide] ?? '';
    if (own.isNotEmpty) return own;
    return ref.read(appStateProvider.notifier).externalFolderOf(widget.noteId) ??
        '';
  }

  /// Якорь: текущую папку — «Галереей» (коды 21 + 23 одной группой
  /// Ctrl+Z) или снять признак, если она уже «Галерея» (только код 23).
  Future<void> _toggleAnchor(String alias, String folderRel) async {
    final value = _valueOf(alias, folderRel);
    if (value == null) return; // корень (список алиасов) — папки нет
    final app = ref.read(appStateProvider.notifier);
    if (_anchorValue() == value) {
      await app.setGalleryView(widget.noteId, on: false);
    } else {
      await app.setGalleryView(widget.noteId, on: true, folder: value);
    }
  }

  /// Полноэкранная галерея папки активной панели. Вернулись — та же
  /// панель встаёт в папку, где закончила галерея (одна запись пути,
  /// один Ctrl+Z при изменении).
  Future<void> _openGallery() async {
    final start = _galleryStart();
    if (start.isEmpty) return;
    final app = ref.read(appStateProvider.notifier);
    final side = _activeSide;
    // ВРЕМЕННО: видно, сколько занимает открытие/закрытие маршрута.
    trace('files', 'открытие галереи: папка=$start, сторона=$side');
    final result = await openMediaGalleryScreen(
      context: context,
      folderRef: start,
      anchor: _anchorValue(),
      pinned: app.favoriteFilesOf(widget.noteId),
      pinsOf: () => app.favoriteFilesOf(widget.noteId),
      onTogglePin: _togglePin,
      onToggleAnchor: _toggleAnchor,
    );
    if (!mounted) return;
    if (result != null && result.isNotEmpty) {
      _panelFolders[side] = result;
      await app.setFilePanelPath(
        widget.noteId,
        side == FilePanelSide.left ? 0 : 1,
        result,
      );
    }
    // Вернулись — перечитываем состояние: закрепления и якорь в галерее
    // могли измениться (запись уже в AppState, здесь — гарантия
    // перерисовки для тех, кто смотрит на локальные копии).
    if (mounted) setState(() {});
  }

  /// Значение атрибута для позиции панели; null — корень (алиас не
  /// выбран): строки в базе нет.
  static String? _valueOf(String alias, String rel) {
    if (alias.isEmpty) return null;
    return rel.isEmpty ? alias : '$alias/$rel';
  }

  /// Сохранённый путь панели → (alias, relPath) для стартового состояния.
  static (String, String)? _startOf(String? value) {
    final parts = splitExternalFolder(value);
    if (parts == null) return null;
    return (parts.alias, parts.sub);
  }

  @override
  Widget build(BuildContext context) {
    // watch: позиции панелей, избранное и папка задачи живут в состоянии.
    ref.watch(appStateProvider);
    final app = ref.read(appStateProvider.notifier);
    final folder = app.externalFolderOf(widget.noteId);
    final fallback = _startOf(folder);
    final left = _startOf(app.filePanelPathOf(widget.noteId, 0)) ??
        fallback ??
        ('', '');
    final right = _startOf(app.filePanelPathOf(widget.noteId, 1)) ??
        fallback ??
        ('', '');

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Папка'),
          Row(
            children: [
              // Вид блока один — менеджер: переключатель показывает
              // текущий вид. Иконки 30×30 — как нижний ряд редактора.
              ToggleIconButton(
                tooltip: 'Файловый менеджер',
                icon: Icons.folder,
                active: true,
                onPressed: () {},
              ),
              const SizedBox(width: 6),
              // «Галерея» — действие, не режим: полноэкранная галерея
              // папки активной панели (иконка от удалённой кнопки).
              BorderedIconButton(
                tooltip: 'Галерея',
                icon: Icons.grid_view,
                onPressed: _galleryStart().isEmpty ? null : _openGallery,
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: AppAppearance.filesBlockHeight,
            child: FileManagerScreen(
              initialLeft: left,
              initialRight: right,
              favorites: app.favoriteFilesOf(widget.noteId),
              anchor: _anchorValue(),
              onToggleFavorite: _onToggleFavorite,
              onPathChanged: _onPathChanged,
              onFolderChanged: _onFolderChanged,
              onToggleAnchor: _toggleAnchor,
              onActiveSideChanged: _onActiveSideChanged,
            ),
          ),
        ],
      ),
    );
  }
}
