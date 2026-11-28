// ─────────────────────────────────────────────────────────────────────────
// media_pdf_screen.dart — просмотр PDF (этап 6 плана медиа)
//
// Экран показывает документ страницами вниз: страница вписана по ширине,
// между страницами зазор, листается прокруткой. Масштаб меняется кнопками
// «−/+» (панель в правом нижнем углу), кнопкой «по ширине» и щипком двумя
// пальцами; при увеличении страница едет и по горизонтали.
//
// ПОЧЕМУ СВОЙ ЭКРАН, А НЕ PdfView/PdfViewPinch: PdfViewPinch на Windows
// бросает UnimplementedError, а PdfView не умеет зум и рисует по-своему.
// Страницы рендерит media_pdf_source.dart (pdfx), экран только раскладывает
// готовые картинки — одним оформлением на Windows и Android.
//
// ГЕОМЕТРИЯ — в core/media/media_pdf_layout.dart (чистые функции, покрыты
// тестами): ширина/высота страницы, границы зума, координаты страниц в
// столбце и «какая страница видна» — по ней подпись «стр. X / Y».
//
// ПАМЯТЬ: страницы рендерятся лениво (ListView.builder строит только
// видимые) и кэшируются на время экрана (mediaPdfPageCacheSize). Ширина
// рендера — по корзинам тумбнейлов (mediaThumbBucketFor): мелкий файл не
// рендерится в 4K, а после смены зума страница перерисовывается только
// когда ширина перешла в следующую корзину.
//
// НАБОР: как у плееров — PDF текущей галереи, «предыдущий/следующий»
// переключают файл, не выходя с экрана. Все цвета и размеры — из
// AppAppearance, настроечные числа — из core/config.dart.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';
import 'dart:typed_data' show Uint8List;

import 'package:flutter/material.dart';

import '../../core/config.dart'
    show mediaPdfMaxZoomPercent, mediaPdfPageCacheSize, mediaPdfZoomStepPercent;
import '../../core/media/media_pdf_layout.dart'
    show
        kMediaPdfMinZoom,
        mediaPdfPageHeight,
        mediaPdfPageTops,
        mediaPdfPageWidth,
        mediaPdfVisiblePageIndex,
        mediaPdfZoomClamp,
        mediaPdfZoomIn,
        mediaPdfZoomOut;
import '../../core/media/media_pdf_source.dart'
    show MediaPdfDocument, MediaPdfSource, PdfxMediaPdfSource;
import '../../core/media/media_playback_controller.dart'
    show MediaTrack, mediaPlaylistForKind;
import '../../core/media/media_thumb_source.dart'
    show MediaThumbSpec, mediaThumbBucketFor;
import '../../core/media/media_types.dart' show MediaKind;
import '../appearance.dart';
import '../common_controls.dart' show SmallIconButton;
import 'media_player_panel.dart' show MediaPlayerIconButton;

/// Построитель картинки страницы. Прод — `Image.memory`; тесты подменяют на
/// заглушку, чтобы не подсовывать декодеру несуществующий PNG.
typedef MediaPdfPageImageBuilder = Widget Function(
  BuildContext context,
  Uint8List bytes,
  double width,
);

/// Плейлист PDF-экрана: только PDF из набора, в исходном порядке, и индекс
/// стартового файла уже в этом (отфильтрованном) списке.
({List<MediaTrack> tracks, int start}) mediaPdfPlaylist({
  required List<MediaThumbSpec> specs,
  required int initialIndex,
  required String Function(MediaThumbSpec spec) pathFor,
}) =>
    mediaPlaylistForKind(
      specs: specs,
      initialIndex: initialIndex,
      kind: MediaKind.pdf,
      pathFor: pathFor,
    );

/// Открыть просмотр PDF на наборе медиа (не PDF из набора пропускаются).
///
/// [pathFor] — абсолютный путь к файлу по spec: алиасы и папки знает
/// вызывающий, экран — нет.
Future<void> openMediaPdf({
  required BuildContext context,
  required List<MediaThumbSpec> specs,
  required int initialIndex,
  required String Function(MediaThumbSpec spec) pathFor,
  MediaPdfSource? source,
  MediaPdfPageImageBuilder? pageImageBuilder,
}) {
  if (specs.isEmpty) return Future.value();
  final hasPdf = specs.any((spec) => spec.kind == MediaKind.pdf);
  if (!hasPdf) return Future.value();
  final safeIndex = initialIndex.clamp(0, specs.length - 1);
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MediaPdfScreen(
        specs: specs,
        initialIndex: safeIndex,
        pathFor: pathFor,
        source: source,
        pageImageBuilder: pageImageBuilder,
      ),
    ),
  );
}

class MediaPdfScreen extends StatefulWidget {
  const MediaPdfScreen({
    super.key,
    required this.specs,
    required this.initialIndex,
    required this.pathFor,
    this.source,
    this.pageImageBuilder,
  });

  /// Ключ подписи масштаба — тестам видно, какой зум выставлен.
  @visibleForTesting
  static const Key zoomLabelKey = ValueKey<String>('media-pdf-zoom-label');

  /// Ключ столбца страниц — тестам видно, что страницы на экране.
  @visibleForTesting
  static const Key pagesKey = ValueKey<String>('media-pdf-pages');

  /// Набор медиа текущей галереи (берутся только PDF).
  final List<MediaThumbSpec> specs;

  /// Индекс файла, по которому открыли (в [specs], не в плейлисте).
  final int initialIndex;

  /// Абсолютный путь к файлу по spec.
  final String Function(MediaThumbSpec spec) pathFor;

  /// Источник страниц (в тестах — фейк без pdfium).
  final MediaPdfSource? source;

  /// Построитель картинки страницы (в тестах — заглушка).
  final MediaPdfPageImageBuilder? pageImageBuilder;

  @override
  State<MediaPdfScreen> createState() => _MediaPdfScreenState();
}

class _MediaPdfScreenState extends State<MediaPdfScreen> {
  late final MediaPdfSource _source;
  late final List<MediaTrack> _tracks;
  late int _trackIndex;

  /// Номер последнего открытия: ответ устаревшего открытия (пока человек
  /// уже переключил файл) не должен перетереть новый документ.
  int _openSeq = 0;

  MediaPdfDocument? _doc;
  bool _loading = true;

  /// Масштаб: 1 — страница вписана по ширине экрана.
  double _zoom = kMediaPdfMinZoom;

  /// Видимая страница (0-based) — для подписи «стр. X / Y».
  int _page = 0;

  /// Отрендеренные страницы: «страница@ширина рендера» → PNG.
  final Map<String, Uint8List> _pageBytes = <String, Uint8List>{};

  /// Порядок кэша: новые в конце, хвост вытесняется.
  final List<String> _pageOrder = <String>[];

  /// Страницы, рендер которых уже заказан (повторно не просим).
  final Set<String> _pagePending = <String>{};

  /// Геометрия последней сборки: нужна слушателю прокрутки и кнопкам зума.
  List<double> _tops = const <double>[];
  List<double> _heights = const <double>[];
  double _viewportHeight = 0;

  final ScrollController _scroll = ScrollController();
  final ScrollController _hScroll = ScrollController();

  /// Активные указатели (для щипка): расстояние между двумя задаёт зум.
  final Map<int, Offset> _pointers = <int, Offset>{};
  double? _pinchDistance;
  double _pinchStartZoom = kMediaPdfMinZoom;
  bool _pinching = false;

  double get _maxZoom => mediaPdfMaxZoomPercent / 100;

  MediaTrack? get _track {
    if (_tracks.isEmpty) return null;
    final index = _trackIndex.clamp(0, _tracks.length - 1);
    return _tracks[index];
  }

  @override
  void initState() {
    super.initState();
    final playlist = mediaPdfPlaylist(
      specs: widget.specs,
      initialIndex: widget.initialIndex,
      pathFor: widget.pathFor,
    );
    _tracks = playlist.tracks;
    _trackIndex = playlist.start;
    _source = widget.source ?? PdfxMediaPdfSource();
    _scroll.addListener(_onScroll);
    _open(initial: true);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _hScroll.dispose();
    unawaited(_source.close());
    super.dispose();
  }

  // ── Открытие документа ──────────────────────────────────────────────────

  /// Открыть текущий файл набора. Документ при этом закрывается.
  ///
  /// [initial] — первое открытие из initState: поля там уже в начальном
  /// состоянии, а setState до первой сборки не нужен.
  Future<void> _open({bool initial = false}) async {
    final seq = ++_openSeq;
    final track = _track;
    _doc = null;
    _page = 0;
    _zoom = kMediaPdfMinZoom;
    _loading = true;
    _pageBytes.clear();
    _pageOrder.clear();
    _pagePending.clear();
    _tops = const <double>[];
    _heights = const <double>[];
    if (!initial && mounted) setState(() {}); // переключение — сразу заглушка
    if (track == null) {
      _loading = false;
      if (!initial && mounted) setState(() {});
      return;
    }
    final doc = await _source.open(track.absPath);
    if (!mounted || seq != _openSeq) return;
    setState(() {
      _doc = doc;
      _loading = false;
    });
    // Новый файл — с первой страницы (и по горизонтали тоже).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scroll.hasClients) _scroll.jumpTo(0);
      if (_hScroll.hasClients) _hScroll.jumpTo(0);
    });
  }

  /// Переключить файл набора (кнопки шапки): за края не выходим.
  Future<void> _goTrack(int delta) async {
    final target = _trackIndex + delta;
    if (target < 0 || target >= _tracks.length) return;
    _trackIndex = target;
    await _open();
  }

  // ── Прокрутка и зум ─────────────────────────────────────────────────────

  /// Обновить видимую страницу по прокрутке: подпись в шапке.
  void _onScroll() {
    if (_tops.isEmpty) return;
    final index = mediaPdfVisiblePageIndex(
      tops: _tops,
      heights: _heights,
      scrollOffset: _scroll.offset,
      viewportHeight: _viewportHeight,
    );
    if (index == _page) return;
    setState(() => _page = index);
  }

  /// Поставить масштаб и вернуться к текущей странице: после увеличения
  /// столбец перестраивается, и человек не должен «улететь» в другое место.
  void _setZoom(double value) {
    final next = mediaPdfZoomClamp(
      value,
      min: kMediaPdfMinZoom,
      max: _maxZoom,
    );
    if ((next - _zoom).abs() < 1e-6) return;
    setState(() => _zoom = next);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _restorePageOffset();
    });
  }

  /// Прокрутить столбец к верхнему краю текущей страницы.
  void _restorePageOffset() {
    if (_tops.isEmpty || !_scroll.hasClients) return;
    final index = _page.clamp(0, _tops.length - 1);
    final target = _tops[index] - AppAppearance.mediaPdfPageGap;
    final max = _scroll.position.maxScrollExtent;
    _scroll.jumpTo(target.clamp(0.0, max <= 0 ? 0.0 : max).toDouble());
  }

  void _zoomIn() => _setZoom(
        mediaPdfZoomIn(_zoom, stepPercent: mediaPdfZoomStepPercent, max: _maxZoom),
      );

  void _zoomOut() => _setZoom(
        mediaPdfZoomOut(
          _zoom,
          stepPercent: mediaPdfZoomStepPercent,
          min: kMediaPdfMinZoom,
        ),
      );

  void _resetZoom() => _setZoom(kMediaPdfMinZoom);

  // ── Щипок ───────────────────────────────────────────────────────────────

  /// Пальцы считаем сами (Listener), а не в арене жестов: иначе щипок и
  /// вертикальная прокрутка списка боролись бы за один и тот же жест.
  /// Пока щипок идёт, прокрутка столбца выключена.
  void _onPointerDown(PointerDownEvent event) {
    _pointers[event.pointer] = event.localPosition;
    if (_pointers.length != 2) return;
    _pinchDistance = _pointerDistance();
    _pinchStartZoom = _zoom;
    setState(() => _pinching = true);
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.localPosition;
    final start = _pinchDistance;
    if (_pointers.length < 2 || start == null || start <= 0) return;
    final distance = _pointerDistance();
    if (distance <= 0) return;
    final next = mediaPdfZoomClamp(
      _pinchStartZoom * distance / start,
      min: kMediaPdfMinZoom,
      max: _maxZoom,
    );
    if ((next - _zoom).abs() < 0.01) return;
    // Прокрутку не трогаем: жест ведёт человек, «возврат к странице»
    // дёргал бы содержимое под пальцами.
    setState(() => _zoom = next);
  }

  void _onPointerEnd(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (_pointers.length >= 2) return;
    _pinchDistance = null;
    if (_pinching) setState(() => _pinching = false);
  }

  double _pointerDistance() {
    if (_pointers.length < 2) return 0;
    final values = _pointers.values.take(2).toList();
    return (values[0] - values[1]).distance;
  }

  // ── Страницы ────────────────────────────────────────────────────────────

  /// Высота страницы [pageNumber] (1-based) на экране.
  double _heightOf(MediaPdfDocument doc, int pageNumber, double pageWidth) {
    final size = doc.sizeOf(pageNumber);
    return mediaPdfPageHeight(
      pageWidth: pageWidth,
      widthPt: size.widthPt,
      heightPt: size.heightPt,
    );
  }

  /// Заказать рендер страницы, если её ещё нет в кэше. setState — после
  /// кадра: из build его звать нельзя.
  void _scheduleRender(int pageNumber, int widthPx) {
    final key = '$pageNumber@$widthPx';
    if (_pageBytes.containsKey(key) || !_pagePending.add(key)) return;
    final doc = _doc;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      Uint8List? bytes;
      try {
        bytes = await _source.renderPage(pageNumber, widthPx: widthPx.toDouble());
      } catch (_) {
        bytes = null;
      }
      _pagePending.remove(key);
      // Документ сменили, пока страница рендерилась, — ответ не нужен.
      if (!mounted || !identical(doc, _doc) || bytes == null) return;
      _pageBytes[key] = bytes;
      _pageOrder.add(key);
      _trimPages();
      setState(() {});
    });
  }

  /// Вытеснить самые старые страницы: просмотр держит не весь документ.
  void _trimPages() {
    while (_pageOrder.length > mediaPdfPageCacheSize) {
      final old = _pageOrder.removeAt(0);
      _pageBytes.remove(old);
    }
  }

  // ── Сборка ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppAppearance.mediaViewerBackground,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  /// Шапка: назад, имя файла, «стр. X / Y», переключение файлов набора.
  Widget _buildHeader() {
    final doc = _doc;
    final track = _track;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      child: Row(
        children: [
          SmallIconButton(
            tooltip: 'Назад',
            icon: Icons.arrow_back,
            color: AppAppearance.mediaViewerIcon,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              track?.name ?? 'PDF',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppAppearance.titleFontSize,
                color: AppAppearance.mediaViewerText,
              ),
            ),
          ),
          if (doc != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                'стр. ${_page + 1} / ${doc.pagesCount}',
                style: TextStyle(
                  fontSize: AppAppearance.previewFontSize,
                  color: AppAppearance.mediaViewerIconIdle,
                ),
              ),
            ),
          if (_tracks.length > 1) ...[
            SmallIconButton(
              tooltip: 'Предыдущий файл',
              icon: Icons.skip_previous,
              color: _trackIndex > 0
                  ? AppAppearance.mediaViewerIcon
                  : AppAppearance.mediaViewerIconIdle,
              onPressed: _trackIndex > 0 ? () => unawaited(_goTrack(-1)) : null,
            ),
            SmallIconButton(
              tooltip: 'Следующий файл',
              icon: Icons.skip_next,
              color: _trackIndex < _tracks.length - 1
                  ? AppAppearance.mediaViewerIcon
                  : AppAppearance.mediaViewerIconIdle,
              onPressed: _trackIndex < _tracks.length - 1
                  ? () => unawaited(_goTrack(1))
                  : null,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppAppearance.mediaViewerIconIdle,
          ),
        ),
      );
    }
    final doc = _doc;
    if (doc == null || doc.pagesCount < 1) {
      final name = _track?.name ?? '';
      return _message(
        name.isEmpty
            ? 'не удалось открыть PDF'
            : 'не удалось открыть PDF\n$name',
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewWidth = constraints.maxWidth;
        final viewHeight = constraints.maxHeight;
        final margin = AppAppearance.mediaPdfPageMargin;
        final gap = AppAppearance.mediaPdfPageGap;
        final pageWidth = mediaPdfPageWidth(
          viewWidth: viewWidth,
          margin: margin,
          zoom: _zoom,
        );
        final heights = <double>[
          for (var page = 1; page <= doc.pagesCount; page++)
            _heightOf(doc, page, pageWidth),
        ];
        // Верхние координаты страниц в столбце: верхний отступ списка +
        // высоты предыдущих страниц с зазорами между ними.
        final tops = mediaPdfPageTops(heights: heights, gap: gap)
            .map((top) => top + margin)
            .toList();
        _heights = heights;
        _tops = tops;
        _viewportHeight = viewHeight;

        final contentWidth = pageWidth + margin * 2 > viewWidth
            ? pageWidth + margin * 2
            : viewWidth;
        final renderWidth = mediaThumbBucketFor(
          pageWidth * MediaQuery.devicePixelRatioOf(context),
        );
        return Stack(
          children: [
            Positioned.fill(
              child: Listener(
                onPointerDown: _onPointerDown,
                onPointerMove: _onPointerMove,
                onPointerUp: _onPointerEnd,
                onPointerCancel: _onPointerEnd,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  controller: _hScroll,
                  child: SizedBox(
                    width: contentWidth,
                    height: viewHeight,
                    child: ListView.builder(
                      key: MediaPdfScreen.pagesKey,
                      controller: _scroll,
                      // Во время щипка столбец стоит: иначе страница ехала
                      // бы под пальцами вместе с масштабом.
                      physics: _pinching
                          ? const NeverScrollableScrollPhysics()
                          : null,
                      padding: EdgeInsets.only(top: margin, bottom: margin),
                      itemCount: doc.pagesCount,
                      itemBuilder: (context, index) => _buildPage(
                        index + 1,
                        pageWidth,
                        heights[index],
                        renderWidth,
                        isLast: index == doc.pagesCount - 1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: AppAppearance.mediaPdfZoomPanelMargin,
              bottom: AppAppearance.mediaPdfZoomPanelMargin,
              child: _buildZoomPanel(),
            ),
          ],
        );
      },
    );
  }

  /// Одна страница: картинка из кэша или заглушка с заказом рендера.
  Widget _buildPage(
    int pageNumber,
    double pageWidth,
    double height,
    int renderWidth, {
    required bool isLast,
  }) {
    final key = '$pageNumber@$renderWidth';
    final bytes = _pageBytes[key];
    final Widget content;
    if (bytes == null) {
      _scheduleRender(pageNumber, renderWidth);
      content = Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppAppearance.mediaViewerIconIdle,
          ),
        ),
      );
    } else {
      final build = widget.pageImageBuilder;
      content = build != null
          ? build(context, bytes, pageWidth)
          : Image.memory(
              bytes,
              width: pageWidth,
              height: height,
              fit: BoxFit.fill,
              // Страница рендерится в ширину корзины; при зуме между
              // корзинами картинку тянет сглаженно, а не «мыльно».
              filterQuality: FilterQuality.medium,
              gaplessPlayback: true,
            );
    }
    return Padding(
      padding: EdgeInsets.only(
        bottom: isLast ? 0.0 : AppAppearance.mediaPdfPageGap,
      ),
      child: Center(
        child: Container(
          width: pageWidth,
          height: height,
          color: AppAppearance.mediaPdfPageBackground,
          child: content,
        ),
      ),
    );
  }

  /// Плашка масштаба: «−», процент, «+» и «по ширине».
  Widget _buildZoomPanel() {
    return Container(
      padding: const EdgeInsets.all(AppAppearance.mediaPdfZoomPanelPadding),
      decoration: BoxDecoration(
        color: AppAppearance.mediaPlayerPanelBackground,
        borderRadius: BorderRadius.circular(
          AppAppearance.mediaPdfZoomPanelRadius,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MediaPlayerIconButton(
            icon: Icons.remove,
            iconSize: AppAppearance.mediaPdfZoomIconSize,
            tapSize: AppAppearance.mediaPdfZoomTapSize,
            tooltip: 'Уменьшить',
            onPressed: _zoom > kMediaPdfMinZoom ? _zoomOut : null,
          ),
          SizedBox(
            key: MediaPdfScreen.zoomLabelKey,
            width: AppAppearance.mediaPdfZoomLabelWidth,
            child: Text(
              '${(_zoom * 100).round()}%',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: AppAppearance.mediaViewerIcon,
              ),
            ),
          ),
          MediaPlayerIconButton(
            icon: Icons.add,
            iconSize: AppAppearance.mediaPdfZoomIconSize,
            tapSize: AppAppearance.mediaPdfZoomTapSize,
            tooltip: 'Увеличить',
            onPressed: _zoom < _maxZoom ? _zoomIn : null,
          ),
          MediaPlayerIconButton(
            icon: Icons.fit_screen,
            iconSize: AppAppearance.mediaPdfZoomIconSize,
            tapSize: AppAppearance.mediaPdfZoomTapSize,
            tooltip: 'По ширине',
            onPressed: _zoom > kMediaPdfMinZoom ? _resetZoom : null,
          ),
        ],
      ),
    );
  }

  Widget _message(String text) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: AppAppearance.previewFontSize,
            color: AppAppearance.mediaViewerIconIdle,
          ),
        ),
      ),
    );
  }
}
