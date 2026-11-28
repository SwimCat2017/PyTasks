// ─────────────────────────────────────────────────────────────────────────
// media_fullscreen_screen.dart — полноэкранный просмотр одного медиа из
// набора (свайп влево/вправо, зум и пан для картинок)
//
// Фаза 5 плана медиа. Чёрный экран: фото смотрится на чёрном, белый фон
// его «выцветает». Все цвета — из AppAppearance (никаких Colors.*).
//
// ИЗОБРАЖЕНИЕ читается не целиком: Image.file с cacheWidth = ширина
// экрана × dpr (декод сразу в нужном размере, память не забивается
// мегабайтами). Исходника нет (файл удалён/не читается) — корзина кэша
// тумбнейлов: показать хоть что-то лучше, чем пустоту.
//
// ЖЕСТЫ — на весь экран (Listener + GestureDetector), не на картинку:
//   • тап левой/правой трети — предыдущее/следующее (ВСЕГДА, и при
//     увеличении: зоны листания не зависят от масштаба);
//   • тап центральной трети — показать/скрыть панель;
//   • свайп влево/вправо — листание при масштабе 1, при увеличении —
//     панорамирование (PageView выключается, работает InteractiveViewer);
//   • щипок — зум, колесо мыши — зум вокруг курсора (Listener
//     PointerScrollEvent: в арену жестов колесо не входит);
//   • двойной тап/клик — сброс к «вписать».
//
// ПАНЕЛЬ: имя файла, «N / M», звёзды (правка сразу — setRating с
// открытием строки по отпечатку), скрепка «Закрепить» (если хозяин дал
// колбэки), кнопка «Свойства файла» (тот же FilePropsScreen). Панель
// показывается тапом в центр.
//
// Видео сюда не попадает: openMediaFullscreen открывает его видеоплеером
// (media_video_screen.dart), аудио — аудиоплеером (media_audio_screen.dart),
// PDF — просмотром страниц (media_pdf_screen.dart).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io' show File;
import 'dart:math' as math;
import 'dart:typed_data' show Uint8List;

import 'package:flutter/gestures.dart'
    show PointerScrollEvent, PointerSignalEvent;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/media/media_cache.dart';
import '../../core/media/media_thumb_source.dart'
    show
        MediaThumbSpec,
        fileKeyOfSpec,
        kMediaThumbMaxBucket,
        mediaThumbRequestedWidth;
import '../../core/media/media_types.dart' show MediaKind;
import '../../core/media/media_video_start.dart' show MediaVideoStartMode;
import '../../state/app_state.dart'
    show
        externalGatewayProvider,
        filesRatingsVersionProvider,
        filesStateStoreProvider;
import '../appearance.dart';
import '../common_controls.dart';
import '../file_props_screen.dart';
import 'media_audio_screen.dart' show openMediaAudio;
import 'media_pdf_screen.dart' show openMediaPdf;
import 'media_video_screen.dart' show openMediaVideo;

/// Построитель картинки исходника. Прод — `Image.file` с cacheWidth;
/// тесты подменяют на `Image.memory`, чтобы не трогать диск.
typedef MediaSourceImageBuilder = Widget Function(
  BuildContext context,
  MediaThumbSpec spec,
  String absPath,
  int cacheWidth,
);

/// Есть ли исходник на диске (по умолчанию — dart:io). Тесты подменяют.
typedef MediaSourceExists = Future<bool> Function(String absPath);

/// Открыть полноэкранный просмотр набора. Возврат из маршрута — обычный.
/// Видео уходит в свой экран-плеер (media_video_screen.dart).
///
/// [pathFor] — абсолютный путь к исходнику по spec: чтобы не тащить
/// провайдеры в вызывающий код, он передаёт лямбду.
/// [pinnedOf]/[onTogglePin] — скрепка «Закрепить» (у галереи есть, у
/// строки списка — нет: там нет хозяина «Закреплено»).
/// [videoStartMode] — как запускать видео (настройка media.videoStartMode).
Future<void> openMediaFullscreen({
  required BuildContext context,
  required List<MediaThumbSpec> specs,
  required int initialIndex,
  MediaCache? cache,
  required String Function(MediaThumbSpec spec) pathFor,
  bool Function(MediaThumbSpec spec)? pinnedOf,
  void Function(MediaThumbSpec spec)? onTogglePin,
  MediaSourceImageBuilder? imageBuilder,
  MediaSourceExists? sourceExists,
  MediaVideoStartMode videoStartMode = MediaVideoStartMode.byDefault,
}) {
  if (specs.isEmpty) return Future.value();
  final safeIndex = initialIndex.clamp(0, specs.length - 1);
  // Видео — своим экраном: у него панель плеера, перемотка и полный экран,
  // а не жесты просмотра картинок. Аудио — аудиоплеером (этап 5).
  final kind = specs[safeIndex].kind;
  if (kind == MediaKind.video) {
    return openMediaVideo(
      context: context,
      specs: specs,
      initialIndex: safeIndex,
      pathFor: pathFor,
      startMode: videoStartMode,
      // Кэш — чтобы «превью из кадра» снесло старый тумбнейл файла.
      cache: cache,
    );
  }
  if (kind == MediaKind.audio) {
    return openMediaAudio(
      context: context,
      specs: specs,
      initialIndex: safeIndex,
      pathFor: pathFor,
    );
  }
  // PDF — свой экран (этап 6): прокрутка страниц и зум, а не жесты
  // просмотра картинок.
  if (kind == MediaKind.pdf) {
    return openMediaPdf(
      context: context,
      specs: specs,
      initialIndex: safeIndex,
      pathFor: pathFor,
    );
  }
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MediaFullscreenScreen(
        specs: specs,
        initialIndex: safeIndex,
        cache: cache,
        pathFor: pathFor,
        pinnedOf: pinnedOf,
        onTogglePin: onTogglePin,
        imageBuilder: imageBuilder,
        sourceExists: sourceExists,
      ),
    ),
  );
}

/// Матрица зума вокруг точки [focal] (координаты экрана; InteractiveViewer
/// занимает его целиком). [factor] 1 — без изменений. Масштаб держится в
/// [minScale]..[maxScale]; ниже минимума — ровно «вписать» (единица).
///
/// Формула: точка сцены под курсором остаётся под курсором —
/// scene = (focal − t) / scale, новый сдвиг t' = focal − scene × target.
Matrix4 mediaZoomAround(
  Matrix4 current,
  Offset focal,
  double factor, {
  double minScale = 1,
  double maxScale = 8,
}) {
  final scale = current.getMaxScaleOnAxis();
  if (!scale.isFinite || scale <= 0) return Matrix4.identity();
  final wanted = scale * factor;
  if (wanted <= minScale) return Matrix4.identity();
  final target = wanted > maxScale ? maxScale : wanted;
  if ((target - scale).abs() < 1e-6) return current;
  final t = current.getTranslation();
  final scene = Offset((focal.dx - t.x) / scale, (focal.dy - t.y) / scale);
  return Matrix4.identity()
    ..translate(focal.dx - scene.dx * target, focal.dy - scene.dy * target)
    ..scale(target);
}

class MediaFullscreenScreen extends ConsumerStatefulWidget {
  const MediaFullscreenScreen({
    super.key,
    required this.specs,
    required this.initialIndex,
    required this.pathFor,
    this.cache,
    this.pinnedOf,
    this.onTogglePin,
    this.imageBuilder,
    this.sourceExists,
  });

  final List<MediaThumbSpec> specs;
  final int initialIndex;

  /// Абсолютный путь к исходнику по spec.
  final String Function(MediaThumbSpec spec) pathFor;

  /// Кэш тумбнейлов — запасное изображение, если исходника нет.
  final MediaCache? cache;

  /// Закреплён ли файл (null — скрепки в панели нет).
  final bool Function(MediaThumbSpec spec)? pinnedOf;

  /// Хозяин скрепки (null — скрепки в панели нет).
  final void Function(MediaThumbSpec spec)? onTogglePin;

  /// Построитель картинки (в тестах — Image.memory вместо диска).
  final MediaSourceImageBuilder? imageBuilder;

  /// Проверка «исходник на месте» (в тестах — без диска).
  final MediaSourceExists? sourceExists;

  @override
  ConsumerState<MediaFullscreenScreen> createState() =>
      _MediaFullscreenScreenState();
}

class _MediaFullscreenScreenState extends ConsumerState<MediaFullscreenScreen> {
  late PageController _page;
  late int _current;
  bool _panelShown = true;

  /// Один контроллер зума на экран: при смене кадра увеличение сбрасывается
  /// (панорамировать в новом кадре нечего), а при масштабе 1 листание
  /// отдано PageView.
  final TransformationController _zoom = TransformationController();
  bool _zoomed = false;

  /// Ширина области жестов: зоны листания — трети этой ширины.
  double _viewWidth = 0;

  /// Оценки по ключу файла (кэш экрана): 0 — не оценён или ещё не спрошен.
  final Map<String, int> _ratings = {};

  /// Ключи, для которых оценку уже спрашивали (чтобы не долбить базу).
  final Set<String> _ratingsAsked = {};

  /// Скрепки: локальные переключения поверх «как сказал хозяин».
  final Map<String, bool> _pins = {};

  @override
  void initState() {
    super.initState();
    _current =
        widget.initialIndex.clamp(0, widget.specs.length - 1).toInt();
    _page = PageController(initialPage: _current);
    _zoom.addListener(_onZoomChanged);
    _loadRating(_current);
  }

  @override
  void dispose() {
    _zoom.removeListener(_onZoomChanged);
    _zoom.dispose();
    _page.dispose();
    super.dispose();
  }

  MediaThumbSpec get _spec => widget.specs[_current];

  // ── Зум ─────────────────────────────────────────────────────────────────

  void _onZoomChanged() {
    final z = _zoom.value.getMaxScaleOnAxis() > 1.01;
    if (z != _zoomed) setState(() => _zoomed = z);
  }

  void _resetZoom() {
    _zoom.value = Matrix4.identity();
  }

  /// Колесо мыши: зум вокруг курсора. Знак дельты — «от себя увеличить».
  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (_spec.kind != MediaKind.image) return; // зум есть только у картинки
    final factor = math.exp(-event.scrollDelta.dy / 300);
    final next = mediaZoomAround(_zoom.value, event.localPosition, factor);
    if (identical(next, _zoom.value)) return;
    _zoom.value = next;
  }

  // ── Листание ────────────────────────────────────────────────────────────

  /// Не больше страницы за тап: границы набора — никуда не листаем.
  void _move(int delta) {
    final target = _current + delta;
    if (target < 0 || target >= widget.specs.length) return;
    _page.animateToPage(
      target,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  void _onPageChanged(int index) {
    _zoom.value = Matrix4.identity(); // новый кадр — «вписать»
    setState(() => _current = index);
    _loadRating(index);
  }

  /// Тап: левая треть — назад, правая — вперёд, центр — панель.
  /// Зоны считаются по ширине экрана и от масштаба не зависят (решение 5
  /// плана): при увеличении листание тапами работает так же.
  void _onTapUp(TapUpDetails details) {
    final w = _viewWidth;
    if (w <= 0) return;
    final x = details.localPosition.dx;
    if (x < w / 3) {
      _move(-1);
    } else if (x > w * 2 / 3) {
      _move(1);
    } else {
      setState(() => _panelShown = !_panelShown);
    }
  }

  // ── Оценка (звёзды) ─────────────────────────────────────────────────────

  /// Отпечаток файла — его идентичность в files_states (размер + SHA-256
  /// головы). null — файл не читается.
  Future<String?> _fingerprintOf(MediaThumbSpec spec) async {
    final path = widget.pathFor(spec);
    if (path.isEmpty) return null;
    try {
      final fp = await ref.read(externalGatewayProvider).fingerprintOf(path);
      return fp?.key;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadRating(int index) async {
    if (index < 0 || index >= widget.specs.length) return;
    final spec = widget.specs[index];
    final key = fileKeyOfSpec(spec);
    if (_ratingsAsked.contains(key)) {
      if (mounted) setState(() {});
      return;
    }
    _ratingsAsked.add(key);
    var value = 0;
    try {
      final store = ref.read(filesStateStoreProvider);
      value = await store.ratingFor(key, (_) => _fingerprintOf(spec));
    } catch (_) {
      value = 0;
    }
    _ratings[key] = value;
    if (mounted) setState(() {});
  }

  /// Тап по звезде: значение пишется СРАЗУ (без черновика) — из просмотра
  /// уходят и тапом, и системным «назад», черновик сохранять некому.
  /// Повторный тап по текущей — сброс в 0. Строка заводится открытием по
  /// отпечатку: файл мог не открываться ни разу.
  Future<void> _setRating(int stars) async {
    final spec = _spec;
    final key = fileKeyOfSpec(spec);
    final current = _ratings[key] ?? 0;
    final next = stars == current ? 0 : stars;
    final store = ref.read(filesStateStoreProvider);
    try {
      final fingerprint = await _fingerprintOf(spec);
      if (fingerprint == null) return;
      await store.openFile(fileKey: key, fileHash: fingerprint);
      await store.setRating(key, next);
    } catch (_) {
      return;
    }
    _ratings[key] = next;
    if (mounted) setState(() {});
    // Панель менеджера, строка списка и свойства перечитают звёзды.
    await ref.read(filesRatingsVersionProvider.notifier).bump();
  }

  // ── Скрепка и свойства ──────────────────────────────────────────────────

  bool _isPinned(MediaThumbSpec spec) {
    final key = fileKeyOfSpec(spec);
    final local = _pins[key];
    if (local != null) return local;
    return widget.pinnedOf?.call(spec) ?? false;
  }

  void _togglePin(MediaThumbSpec spec) {
    final key = fileKeyOfSpec(spec);
    final next = !_isPinned(spec);
    setState(() => _pins[key] = next);
    widget.onTogglePin?.call(spec);
  }

  /// Свойства файла поверх просмотра. Вернулись — звёзды могли поменять:
  /// переспрашиваем оценку (название показывается только в свойствах).
  Future<void> _openProps() async {
    final spec = _spec;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FilePropsScreen(
          alias: spec.alias,
          relPath: spec.relPath,
        ),
      ),
    );
    if (!mounted) return;
    _ratingsAsked.remove(fileKeyOfSpec(spec));
    await _loadRating(_current);
  }

  // ── Сборка ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final spec = _spec;
    return Scaffold(
      backgroundColor: AppAppearance.mediaViewerBackground,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _viewWidth = constraints.maxWidth;
                  return Listener(
                    onPointerSignal: _onPointerSignal,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: _onTapUp,
                      onDoubleTap: _resetZoom,
                      child: PageView.builder(
                        controller: _page,
                        // При увеличении листание отдано панорамированию.
                        physics: _zoomed
                            ? const NeverScrollableScrollPhysics()
                            : null,
                        itemCount: widget.specs.length,
                        onPageChanged: _onPageChanged,
                        itemBuilder: (context, i) => _buildPage(widget.specs[i]),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (_panelShown) _buildPanel(spec),
          ],
        ),
      ),
    );
  }

  Widget _buildPanel(MediaThumbSpec spec) {
    final key = fileKeyOfSpec(spec);
    final rating = _ratings[key] ?? 0;
    final canPin = widget.onTogglePin != null;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
        color: AppAppearance.mediaViewerBackground,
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
                spec.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                // const нельзя: mediaViewer* — геттеры (цвет с альфой).
                style: TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: AppAppearance.mediaViewerText,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${_current + 1} / ${widget.specs.length}',
              style: TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: AppAppearance.mediaViewerIconIdle,
              ),
            ),
            const SizedBox(width: 4),
            StarRating(
              value: rating,
              size: AppAppearance.starSizePanel,
              showEmpty: true,
              filledColor: AppAppearance.mediaViewerIcon,
              emptyColor: AppAppearance.mediaViewerIconIdle,
              onTap: _setRating,
            ),
            if (canPin)
              SmallIconButton(
                tooltip: _isPinned(spec) ? 'Открепить' : 'Закрепить',
                icon: Icons.attach_file,
                color: _isPinned(spec)
                    ? AppAppearance.mediaViewerIcon
                    : AppAppearance.mediaViewerIconIdle,
                onPressed: () => _togglePin(spec),
              ),
            SmallIconButton(
              tooltip: 'Свойства файла',
              icon: Icons.info_outline,
              color: AppAppearance.mediaViewerIcon,
              onPressed: _openProps,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPage(MediaThumbSpec spec) {
    switch (spec.kind) {
      case MediaKind.image:
        return _ZoomableMedia(
          zoom: _zoom,
          panEnabled: _zoomed,
          child: _ImageViewer(
            spec: spec,
            cache: widget.cache,
            sourceAbsPath: widget.pathFor(spec),
            imageBuilder: widget.imageBuilder,
            sourceExists: widget.sourceExists,
          ),
        );
      case MediaKind.video:
        // В обычный поток видео не попадает (openMediaFullscreen уводит его
        // в плеер); страница остаётся только для смешанного набора,
        // открытого этим экраном напрямую.
        return _placeholder('Видео открывается в плеере.');
      case MediaKind.audio:
        // В обычный поток аудио не попадает (openMediaFullscreen уводит его
        // в аудиоплеер); страница остаётся только для набора, открытого
        // этим экраном напрямую.
        return _placeholder('Аудио открывается в плеере.');
      case MediaKind.pdf:
        // В обычный поток PDF не попадает (openMediaFullscreen уводит его в
        // просмотр страниц); страница остаётся только для набора,
        // открытого этим экраном напрямую.
        return _placeholder('PDF открывается своим экраном.');
      case MediaKind.file:
        // Файл без превью (txt, документ): показать нечего — только имя.
        return _placeholder(spec.displayName);
    }
  }

  Widget _placeholder(String text) {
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

/// Обёртка зума: InteractiveViewer с общим на экран контроллером. Панорама
/// включается только при увеличении — иначе она съедает горизонтальный
/// свайп и PageView не листает кадры.
class _ZoomableMedia extends StatelessWidget {
  const _ZoomableMedia({
    required this.zoom,
    required this.panEnabled,
    required this.child,
  });

  final TransformationController zoom;
  final bool panEnabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      transformationController: zoom,
      minScale: 1,
      maxScale: 8,
      panEnabled: panEnabled,
      child: Center(child: child),
    );
  }
}

/// Полноэкранная картинка: исходник через Image.file (декод сразу в размер
/// экрана), а нет исходника — корзина кэша.
class _ImageViewer extends StatefulWidget {
  const _ImageViewer({
    required this.spec,
    required this.sourceAbsPath,
    this.cache,
    this.imageBuilder,
    this.sourceExists,
  });

  final MediaThumbSpec spec;
  final String sourceAbsPath;
  final MediaCache? cache;
  final MediaSourceImageBuilder? imageBuilder;
  final MediaSourceExists? sourceExists;

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  late Future<bool> _exists;

  @override
  void initState() {
    super.initState();
    _exists = _checkSource();
  }

  @override
  void didUpdateWidget(_ImageViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sourceAbsPath != widget.sourceAbsPath ||
        oldWidget.spec != widget.spec) {
      _exists = _checkSource();
    }
  }

  Future<bool> _checkSource() async {
    final path = widget.sourceAbsPath;
    if (path.isEmpty) return false;
    try {
      return await (widget.sourceExists ?? _fileExists)(path);
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _exists,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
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
        if (snapshot.data == true) return _sourceImage(context);
        return _cachedFallback();
      },
    );
  }

  /// Исходник: Image.file с cacheWidth, не читая файл целиком в память.
  /// cacheWidth — ширина экрана × dpr (с потолком корзины тумбнейлов):
  /// декодер уменьшает сразу, мегабайты в RAM не оседают.
  Widget _sourceImage(BuildContext context) {
    final cacheWidth = mediaThumbRequestedWidth(
      MediaQuery.sizeOf(context).width,
      MediaQuery.devicePixelRatioOf(context),
    ).round().clamp(1, kMediaThumbMaxBucket).toInt();
    final build = widget.imageBuilder;
    if (build != null) {
      return build(context, widget.spec, widget.sourceAbsPath, cacheWidth);
    }
    return Image.file(
      File(widget.sourceAbsPath),
      cacheWidth: cacheWidth,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      errorBuilder: (context, error, stack) => _broken(),
    );
  }

  /// Исходника нет — самая крупная корзина кэша (если кэш есть).
  Widget _cachedFallback() {
    final cache = widget.cache;
    if (cache == null) return _broken();
    return FutureBuilder<Uint8List?>(
      future: cache.read(
        alias: widget.spec.alias,
        relPath: widget.spec.relPath,
        size: widget.spec.size,
        mtimeMs: widget.spec.mtimeMs,
        kind: widget.spec.kind,
        bucket: kMediaThumbMaxBucket,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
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
        final bytes = snapshot.data;
        if (bytes == null) return _broken();
        return Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true);
      },
    );
  }

  Widget _broken() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'не удалось открыть файл\n${widget.spec.name}',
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

Future<bool> _fileExists(String path) async {
  try {
    return await File(path).exists();
  } catch (_) {
    return false;
  }
}
