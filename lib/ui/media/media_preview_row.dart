// ─────────────────────────────────────────────────────────────────────────
// media_preview_row.dart — превью-блок для строки списка (задача)
//
// Тонкая обёртка над JustifiedPreview: решает, ПОКАЗЫВАТЬ ли вообще превью
// (есть ли медиа и не выключено ли настройкой), и собирает spec-список
// через firstThumbsOfTask. Все зависимости (кэш, шлюз, резолвер путей)
// приходят снаружи — у TaskRow они уже есть из провайдеров.
//
// Закреплённые файлы показываются ЛЮБОГО типа: у файла без картинки
// (txt, документ) ячейка подписывается названием из свойств файла
// (files_states.title), а нет названия — именем файла с расширением.
// Названия подтягиваются одним запросом и перечитываются по версии
// состояния файлов (правка свойств, Ctrl+Z).
// Тап по txt-файлу открывает читалку (ReaderScreen), а не полноэкранный
// просмотр: у файла без картинки показывать там нечего.
//
// Все правила:
//   • нет кода 23 и нет непустого 24 → пустой SizedBox (0 высоты);
//   • источник скрыт переключателем вида («Закреплено» / «Медиа»):
//     includeAttachments / includeGallery → его файлы не запрашиваются;
//   • previewOverride(per-task).merge(global) → showInList == false →
//     пустой SizedBox;
//   • иначе — JustifiedPreview: строки по пропорциям картинок,
//     height = максимум высоты строки, rows = число строк,
//     cols = максимум картинок в строке (null — без ограничения), зазоры
//     между картинками и строками — не меньше 2 px, только изображение.
//
// pathFor — абсолютный путь к исходнику: для галереи это
// «rootAlias + relPath», для вложений — то же. TaskRow передаёт лямбду
// через externalTreeProvider.rootPathOf.
//
// Пропорции (для раскладки) читает MediaDimensionsReader по голове файла;
// кэш у него общий на сеанс, поэтому пересоздание строки при прокрутке
// лишних чтений не даёт.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/debug_trace.dart'; // ВРЕМЕННО: трассировка
import '../../core/external/external_gateway.dart' show ExternalFolderGateway;
import '../../core/media/media_cache.dart';
import '../../core/media/media_dimensions.dart' show MediaDimensionsReader;
import '../../core/media/media_gallery.dart'
    show hasAnyMedia, previewOverrideOf;
import '../../core/media/media_preview.dart';
import '../../core/media/media_thumb_source.dart';
import '../../core/media/media_types.dart' show MediaKind, MediaTypes;
import '../../state/app_state.dart'
    show externalTreeProvider, filesRatingsVersionProvider, filesStateStoreProvider;
import '../../state/media_settings.dart' show mediaSettingsProvider;
import '../appearance.dart';
import '../external_open_action.dart' show openExternallyIfListed;
import '../reader_screen.dart';
import 'justified_preview.dart';
import 'media_fullscreen_screen.dart';

/// Абсолютный путь к исходнику по spec — для MediaThumb.
typedef MediaPathResolver = String Function(MediaThumbSpec spec);

/// Превью строки задачи. Занимает всю ширину, высота — сумма строк
/// раскладки (строки разной высоты, без вертикальных зазоров).
/// Пустой — нулевой высоты.
class MediaPreviewRow extends ConsumerStatefulWidget {
  const MediaPreviewRow({
    super.key,
    required this.attrs,
    required this.gateway,
    required this.aliasPathResolver,
    required this.cache,
    required this.pathFor,
    this.includeAttachments = true,
    this.includeGallery = true,
    this.onTapAt,
  });

  /// Атрибуты задачи (Map<int, String>) — как в UiTask.attrs.
  final Map<int, String> attrs;

  /// Шлюз к внешним папкам (для листинга галереи и чтения головы файла).
  final ExternalFolderGateway gateway;

  /// Разрешение alias[/sub] → абсолютный путь (для галереи).
  final AliasPathResolver aliasPathResolver;

  /// Кэш тумбнейлов.
  final MediaCache cache;

  /// Показывать ли закреплённые файлы задачи (код 24) в превью.
  final bool includeAttachments;

  /// Показывать ли файлы папки-«Галереи» (код 23) в превью.
  final bool includeGallery;

  /// Абсолютный путь к исходнику (для MediaThumb). Non-null:
  /// виджет сам не угадывает пути — это ответственность вызывающего.
  final MediaPathResolver pathFor;

  /// Тап по ячейке: `.txt` — читалка, остальное — полный экран (Phase 1D).
  /// [spec] — нажатая картинка, [visible] — все показанные в строке
  /// (набор для листания в полном экране). null — поведение по умолчанию,
  /// переданный колбэк важнее.
  final void Function(MediaThumbSpec spec, List<MediaThumbSpec> visible)?
      onTapAt;

  @override
  ConsumerState<MediaPreviewRow> createState() => _MediaPreviewRowState();
}

class _MediaPreviewRowState extends ConsumerState<MediaPreviewRow> {
  late Future<List<MediaThumbSpec>> _future;

  /// Чтение пропорций по голове файла (кэш — общий на сеанс).
  late MediaDimensionsReader _dimensions;

  @override
  void initState() {
    super.initState();
    _dimensions = MediaDimensionsReader(gateway: widget.gateway);
    _future = _load();
  }

  @override
  void didUpdateWidget(MediaPreviewRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.gateway, widget.gateway)) {
      _dimensions = MediaDimensionsReader(gateway: widget.gateway);
    }
    // Переключатели разделов («Закреплено» / «Медиа») сменились —
    // набор источников другой, превью пересобираем.
    if (oldWidget.includeAttachments != widget.includeAttachments ||
        oldWidget.includeGallery != widget.includeGallery) {
      _future = _load();
    }
    // Любая правка атрибутов задачи (закрепления, папка, галерея,
    // настройки превью) — новый набор тумбнейлов. Сравниваем карту
    // целиком: прежний список из четырёх кодов пропускал изменения,
    // из-за которых строка оставалась без превью.
    if (!mapEquals(oldWidget.attrs, widget.attrs)) {
      _future = _load();
    }
  }

  /// Перечитать превью: пути алиасов могли приехать после первого
  /// кадра (старт программы) или смениться на экране алиасов.
  void _reload() {
    if (!mounted) return;
    // Телом блока, а не стрелкой: `setState(() => _future = _load())`
    // возвращает Future, и Flutter ругается «setState() callback
    // argument returned a Future» — исключение при каждом приезде
    // путей алиасов на старте.
    setState(() {
      _future = _load();
    });
  }

  Future<List<MediaThumbSpec>> _load() async {
    if (!hasAnyMedia(widget.attrs)) return const [];
    // Оба источника скрыты настройкой вида — превью пустое.
    if (!widget.includeAttachments && !widget.includeGallery) return const [];

    final global = ref.read(mediaSettingsProvider).asGlobalOverride();
    final local = previewOverrideOf(widget.attrs);
    final merged = local.merge(global);

    if (merged.showInList == false) return const [];

    final cols = merged.cols; // null — без ограничения по количеству
    final rows = merged.rows ?? MediaSettingsDefaults.listPreviewRows;
    // Ниже раскладка сама ограничит число строк и картинок в строке;
    // здесь — сколько spec'ов вообще имеет смысл спрашивать. Без
    // ограничения по колонкам берём запас на строку: строка всё равно
    // заполняется по ширине, но узких картинок может влезть много.
    final perRow = cols ?? MediaSettingsDefaults.maxPerRowWhenUnlimited;
    final limit = rows * perRow;
    if (limit <= 0) return const [];

    // ВРЕМЕННО: листинг папки галереи + сбор spec'ов для превью строки.
    final t0 = traceNowMs();
    final specs = await firstThumbsOfTask(
      attrs: widget.attrs,
      limit: limit,
      gateway: widget.gateway,
      resolver: widget.aliasPathResolver,
      globalPreview: global,
      includeAttachments: widget.includeAttachments,
      includeGallery: widget.includeGallery,
    );
    final ms = traceNowMs() - t0;
    mediaTrace.previewLoads++;
    mediaTrace.previewLoadMs += ms;
    // ВРЕМЕННО
    trace(
      'preview',
      'строка: лимит=$limit → ${specs.length} шт за ${ms}мс',
    );
    // Подписи ячеек без картинки: название из свойств файла, иначе имя.
    // Один запрос на пачку ключей; сбой названий не должен скрывать
    // превью — тогда просто имя файла.
    if (!mounted) return const [];
    final titles = await _titlesOf(specs);
    return [
      for (final s in specs) s.withTitle(titles[fileKeyOfSpec(s)]),
    ];
  }

  /// Названия из свойств (files_states.title) для spec'ов строки.
  /// Ошибка чтения — пустая карта: подписью станет имя файла.
  Future<Map<String, String?>> _titlesOf(List<MediaThumbSpec> specs) async {
    if (specs.isEmpty) return const {};
    try {
      final keys = <String>{for (final s in specs) fileKeyOfSpec(s)};
      return await ref.read(filesStateStoreProvider).titlesOf(keys);
    } catch (_) {
      return const {};
    }
  }

  /// Тап по ячейке по умолчанию: расширение из списка «Внешнее
  /// открытие» — системная программа; иначе txt — читалка, остальное —
  /// просмотр.
  void _onTapCell(MediaThumbSpec spec, List<MediaThumbSpec> visible) async {
    // Список важнее встроенного просмотрщика (и читалки для txt).
    if (await openExternallyIfListed(
      context,
      ref,
      name: spec.name,
      resolvePath: () async => widget.pathFor(spec),
    )) {
      return;
    }
    if (!mounted) return;
    if (spec.kind == MediaKind.file &&
        MediaTypes.extOf(spec.name) == '.txt') {
      await _openReader(spec);
      return;
    }
    final at = visible.indexOf(spec);
    await openMediaFullscreen(
      context: context,
      specs: visible,
      initialIndex: at < 0 ? 0 : at,
      cache: widget.cache,
      pathFor: widget.pathFor,
      // Как запускать видео — из настроек медиа.
      videoStartMode: ref.read(mediaSettingsProvider).videoStartMode,
    );
  }

  /// Открыть txt в читалке: путь — из pathFor, ключ и отпечаток — как у
  /// книги в дереве (позиция чтения и оценка те же).
  Future<void> _openReader(MediaThumbSpec spec) async {
    final abs = widget.pathFor(spec);
    if (abs.isEmpty) return;
    final store = ref.read(filesStateStoreProvider);
    final ratings = ref.read(filesRatingsVersionProvider.notifier);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(
          fileKey: fileKeyOf(spec.alias, spec.relPath),
          fileName: spec.name,
          readText: (_) => widget.gateway.readText(abs),
          fileFingerprint: () async =>
              (await widget.gateway.fingerprintOf(abs))?.key,
          store: store,
        ),
      ),
    );
    if (!mounted) return;
    // Название/оценка/позиция могли измениться — подписи и версии обновим.
    await ratings.bump();
  }

  @override
  Widget build(BuildContext context) {
    // Пути алиасов приехали/сменились — перечитываем: на старте первый
    // кадр мог остаться без пути, и превью не появлялось до
    // пересоздания строки (баг «видно только после редактора»).
    ref.listen(externalTreeProvider, (prev, next) {
      if (prev == null || mapEquals(prev.aliasPaths, next.aliasPaths)) return;
      _reload();
    });
    // Название из свойств файла поменяли (экран свойств, Ctrl+Z) —
    // подписи ячеек без картинки перечитываем.
    ref.listen(filesRatingsVersionProvider, (prev, next) {
      if (prev == next) return;
      _reload();
    });
    return FutureBuilder<List<MediaThumbSpec>>(
      future: _future,
      builder: (context, snap) {
        final specs = snap.data ?? const <MediaThumbSpec>[];
        if (specs.isEmpty) return const SizedBox.shrink();

        final global = ref.watch(mediaSettingsProvider).asGlobalOverride();
        final local = previewOverrideOf(widget.attrs);
        final merged = local.merge(global);
        final cols = merged.cols; // null — без ограничения
        final rows = merged.rows ?? MediaSettingsDefaults.listPreviewRows;
        final height =
            (merged.height ?? MediaSettingsDefaults.listPreviewHeight)
                .toDouble();

        // По умолчанию тап по ячейке открывает полноэкранный просмотр.
        // Если вызывающий передал свой onTapAt — он важнее (например,
        // для навигации вместо просмотра).
        final onTap = widget.onTapAt ?? _onTapCell;
        return Padding(
          padding: const EdgeInsets.only(
            top: AppAppearance.mediaPreviewTopGap,
          ),
          child: JustifiedPreview(
            specs: specs,
            cache: widget.cache,
            maxRowHeight: height,
            cols: cols,
            rows: rows,
            pathFor: widget.pathFor,
            dimensionsOf: _dimensions.dimensionsOf,
            onTapAt: onTap,
          ),
        );
      },
    );
  }
}

/// Дефолты превью, если override/настройки вернут null (страховка).
class MediaSettingsDefaults {
  MediaSettingsDefaults._();
  static const int listPreviewRows = 1;
  /// Высота по умолчанию — она же опорная сторона кегля подписи файла
  /// (AppAppearance.mediaThumbFallbackLabelBaseSide).
  static const int listPreviewHeight = 60;

  /// Запас картинок на строку, когда колонки не ограничены: раскладка
  /// заполняет строку по ширине, а этот запас — сколько spec'ов (и
  /// чтений головы файла) вообще запрашиваем. Больше — уже не превью.
  static const int maxPerRowWhenUnlimited = 16;
}
