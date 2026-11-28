// ─────────────────────────────────────────────────────────────────────────
// media_attachments_block.dart — секция «Закреплено» в редакторе задачи
//
// Список закреплённых файлов задачи (код 24) + крестик «×» на каждой
// ячейке. Кнопки «+» больше нет: закрепляют из файлового менеджера и из
// галерей (скрепка), там же и снимают. Здесь — только показ и снятие.
// Файлы без превью (txt, документы) тоже видны: ячейка подписана
// названием из свойств (files_states.title), а нет названия — именем
// файла; названия перечитываются по версии состояния файлов.
// Состояние ведёт вызывающий (editor_screen): блок получает initialItems
// и присылает изменения через onChanged; запись в базу — сразу, в
// AppState (каждое действие — своя группа Ctrl+Z).
//
// Провайдеры, которые нужны блоку:
//   • mediaCacheProvider — для тумбнейлов (MediaThumb);
//   • externalTreeProvider — кэш путей алиасов (для pathFor MediaThumb);
//   • filesStateStoreProvider — названия из свойств файлов.
//
// Тесты подменяют провайдеры фейками: mediaCacheProvider → _NoopCache,
// externalGatewayProvider → FakeFolderGateway.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/media/media_attachments.dart' show MediaAttachment;
import '../../core/media/media_cache.dart';
import '../../core/media/media_thumb_source.dart'
    show MediaThumbSpec, fileKeyOfSpec;
import '../../core/media/media_types.dart' show MediaKind, MediaTypes;
import '../../state/app_state.dart'
    show
        externalTreeProvider,
        filesRatingsVersionProvider,
        filesStateStoreProvider;
import '../../state/media_providers.dart' show mediaCacheProvider;
import '../appearance.dart';
import '../common_controls.dart';
import 'media_thumb.dart';

/// Секция «Закреплено» в редакторе задачи.
class MediaAttachmentsBlock extends ConsumerStatefulWidget {
  const MediaAttachmentsBlock({
    super.key,
    required this.initialItems,
    required this.onChanged,
    this.thumbnailHeight = 80,
  });

  /// Исходный список закреплённого (на момент открытия редактора).
  final List<MediaAttachment> initialItems;

  /// Живой буфер: изменения локальные, отправляются наверх сразу
  /// (по «×» на ячейке). Запись в базу — сразу, в AppState.
  final ValueChanged<List<MediaAttachment>> onChanged;

  /// Высота ячеек в сетке (px). 80 — компактно, но видно.
  final double thumbnailHeight;

  @override
  ConsumerState<MediaAttachmentsBlock> createState() =>
      _MediaAttachmentsBlockState();
}

class _MediaAttachmentsBlockState
    extends ConsumerState<MediaAttachmentsBlock> {
  late List<MediaAttachment> _items;

  /// Названия из свойств файлов: fileKey → title. null — «спрошено, не
  /// задано» (подписью будет имя файла).
  Map<String, String?> _titles = <String, String?>{};

  /// Версия состояния файлов, которую уже учли. Сменилась (правка
  /// названия, Ctrl+Z) — названия перечитываем.
  int _titlesVersion = 0;

  @override
  void initState() {
    super.initState();
    _items = List.of(widget.initialItems);
  }

  @override
  void didUpdateWidget(MediaAttachmentsBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Снаружи пришёл другой список (пересборка редактора) — синхронизируем.
    if (!_attachmentsEqual(oldWidget.initialItems, widget.initialItems)) {
      _items = List.of(widget.initialItems);
    }
  }

  static bool _attachmentsEqual(
    List<MediaAttachment> a,
    List<MediaAttachment> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _removeAt(int i) {
    setState(() => _items.removeAt(i));
    widget.onChanged(List.of(_items));
  }

  @override
  Widget build(BuildContext context) {
    final cache = ref.watch(mediaCacheProvider).value;

    // Названия из свойств — после кадра (база асинхронна). Смена версии
    // файлов сбрасывает метки: правка названия и Ctrl+Z должны дойти
    // до подписей.
    final titlesVersion = ref.watch(filesRatingsVersionProvider);
    if (titlesVersion != _titlesVersion) {
      _titlesVersion = titlesVersion;
      _titles.clear();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadTitles();
    });

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Закреплено'),
          if (cache == null)
            // Кэш ещё открывается — пусто. Как только FutureProvider
            // отдаст значение, перерисуемся (ref.watch выше).
            const SizedBox.shrink()
          else
            _buildGrid(cache),
        ],
      ),
    );
  }

  Widget _buildGrid(MediaCache cache) {
    return Wrap(
      spacing: AppAppearance.mediaPreviewGap,
      runSpacing: AppAppearance.mediaPreviewGap,
      crossAxisAlignment: WrapCrossAlignment.start,
      children: [
        for (var i = 0; i < _items.length; i++) _cell(cache, i),
      ],
    );
  }

  /// Одна ячейка: тумбнейл (или подпись с иконкой) и крестик «Убрать».
  Widget _cell(MediaCache cache, int i) {
    final spec = _specFor(_items[i]);
    return SizedBox(
      width: widget.thumbnailHeight,
      height: widget.thumbnailHeight,
      child: Stack(
        children: [
          Positioned.fill(
            child: MediaThumb(
              spec: spec,
              cache: cache,
              sourceAbsPath: _absPathOf(_items[i]),
              targetWidth: widget.thumbnailHeight,
              // Ячейка без картинки подписывается названием из свойств
              // (нет — именем) под иконкой в левом верхнем углу.
              label: spec.displayName,
              fallbackIconFactor: AppAppearance.mediaThumbFallbackIconFactor,
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: MediaOverlayButton(
              tooltip: 'Убрать',
              icon: Icons.close,
              color: AppAppearance.mediaOverlayIcon,
              onPressed: () => _removeAt(i),
            ),
          ),
        ],
      ),
    );
  }

  MediaThumbSpec _specFor(MediaAttachment a) {
    // Не-медиа тоже показываем: у файла без кадра будет подпись (имя
    // или название из свойств) и иконка типа.
    final kind = MediaTypes.kindOf(a.relPath) ?? MediaKind.file;
    final name = a.relPath.split('/').last;
    final spec = MediaThumbSpec(
      alias: a.alias,
      relPath: a.relPath,
      kind: kind,
      name: name,
      size: 0,
      mtimeMs: 0,
    );
    return spec.withTitle(_titles[fileKeyOfSpec(spec)]);
  }

  /// Спросить названия из свойств для ещё не спрошенных файлов. Метка
  /// «спрошено» ставится синхронно — иначе каждый кадр плодил бы запросы.
  Future<void> _loadTitles() async {
    final keys = <String>[];
    for (final a in _items) {
      final key = fileKeyOfSpec(_specFor(a));
      if (!_titles.containsKey(key)) {
        _titles[key] = null; // метка «спрошено»
        keys.add(key);
      }
    }
    if (keys.isEmpty) return;
    try {
      final found = await ref.read(filesStateStoreProvider).titlesOf(keys);
      if (!mounted) return;
      var changed = false;
      for (final e in found.entries) {
        if (_titles[e.key] != e.value) {
          _titles[e.key] = e.value;
          changed = true;
        }
      }
      if (changed) setState(() {});
    } catch (_) {
      // не спросилось — подписями останутся имена файлов
    }
  }

  String _absPathOf(MediaAttachment a) {
    // rootPathOf синхронный, читает кэш путей алиасов. Если кэш пуст
    // (ensureAliases ещё не отработал) — вернёт null; MediaThumb
    // отрисует placeholder, следующий кадр попробует снова.
    final tree = ref.read(externalTreeProvider.notifier);
    final root = tree.rootPathOf(a.alias);
    if (root == null) return '';
    return '$root/${a.relPath}';
  }
}