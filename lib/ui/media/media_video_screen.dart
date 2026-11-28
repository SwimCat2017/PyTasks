// ─────────────────────────────────────────────────────────────────────────
// media_video_screen.dart — полноэкранный видеоплеер (этапы 3–4 плана медиа)
//
// Экран рисует только картинку и панель: воспроизведением управляет общий
// контроллер (media_playback_controller.dart), сюда приходят готовые
// команды и стримы позиции/длительности/пуска. Так один и тот же
// контроллер потом обслужит и аудиоэкран (этап 5).
//
// ПАНЕЛЬ (п. 2.1): над кнопками — своя полоса прогресса (CustomPaint):
// просмотренное — голубое непрозрачное, остаток — серый полупрозрачный,
// текущая позиция — голубой кружок. Клик и перетаскивание — перемотка.
// Слева от полосы текущее время, справа — длительность, формат «мм:сс».
// Ряд кнопок: по центру крупная белая пуск/пауза, рядом пред./след. (чуть
// меньше), справа — «на весь экран». Сами части панели (подпись времени,
// полоса, кнопка-значок) — общие с аудиоэкраном: media_player_panel.dart.
//
// ПЛАШКИ НЕТ: панель видео прозрачная, остаются только значки, время и
// полоса. Значки и время идут с заблюренной чёрной копией-тенью — тот же
// приём, что у скрепки в галерее, иначе на светлом кадре их не видно.
// Ряд кнопок и полоса прижаты ниже, чем у панели с плашкой (размеры —
// mediaVideoPanelPaddingBottom и mediaVideoPanelRowGap в AppAppearance).
//
// ТАП ПО ЭКРАНУ скрывает и показывает панель с анимацией. После начала
// воспроизведения панель гаснет сама через mediaControlsHideSeconds;
// пауза, конец ролика и любое действие в панели показывают её заново.
//
// ПРЕВЬЮ ИЗ КАДРА: на паузе в правом верхнем углу появляется кнопка (то же
// оформление, что у «Назад»). Нажатие снимает текущий кадр и делает его
// обложкой файла (media_custom_previews.dart), а тумбнейлы файла сносятся —
// иначе в списке и в галерее остался бы прежний кадр. Кадр не снялся —
// обложка не меняется. Сохранение подтверждается галочкой на пару секунд.
//
// ПЕРЕМОТКА (п. 2.2): пока полоса в руке, контроллер ставит видео на
// паузу и показывает кадр целевой позиции (seekPreview); по отпусканию
// восстанавливает прежнее состояние — играло, значит играет дальше;
// стояло, значит остаётся на паузе. Очереди нет: применяется последняя
// цель, промежуточные движения пальца отбрасываются.
//
// ЖЕСТЫ ПО КАДРУ (п. 2.3, этап 4):
//   • горизонталь — та же перемотка с показом кадра, в любой точке;
//   • вертикаль в правой половине — громкость, в левой — яркость;
//   • оверлей громкости слева, яркости справа: сверху процент, под ним
//     вертикальная полоса (снизу голубая — уровень, сверху серая
//     непрозрачная — запас), снизу значок (динамик / солнце);
//   • двойной тап: справа +шаг, слева −шаг;
//   • одиночный тап — панель (как и раньше).
// Зоны, ось и сдвиги — чистые функции в core/media/media_player_gestures.dart,
// поэтому они покрыты Unit-тестами. Громкость — СИСТЕМНАЯ, через
// volume_controller (core/media/media_system_volume.dart): уход с экрана
// возвращает уровень, который был до входа. Яркость — НАСТОЯЩАЯ, через
// screen_brightness (core/media/media_screen_brightness.dart): уход с
// экрана и конец ролика возвращают системную.
//
// ПОЛНОЭКРАННЫЙ РЕЖИМ (п. 2.5):
//   • Windows — окно в полноэкранный режим: сперва
//     windowManager.setFullScreen, затем
//     defaultEnterNativeFullscreen/defaultExitNativeFullscreen из
//     media_kit_video (иначе окно и видеовыход расходятся в состоянии);
//   • Android — по умолчанию свободная ориентация, кнопка включает
//     принудительный ландшафт (и обратно) вместе с immersive-режимом;
//   • уход с экрана возвращает всё, что меняли.
//
// КАК ЗАПУСКАТЬ (media.videoStartMode, media_video_start.dart): экран
// получает готовый режим (startMode) и при старте включает полный экран,
// если тот его требует. «По умолчанию» — Android сразу на весь экран,
// Windows — в окне; «В окне»/«На весь экран» — всегда так. Кнопка панели
// потом переключает режим как обычно.
//
// ПЛЕЙЛИСТ — видео текущего набора (галереи): картинки и прочее
// пропускаются, чтобы «следующий» не открывал в плеере фото.
//
// Все цвета и размеры — из AppAppearance; настроечные числа — из
// core/config.dart.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data' show Uint8List;

import 'package:flutter/gestures.dart' show kPanSlop;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show
        DeviceOrientation,
        SystemChrome,
        SystemUiMode,
        SystemUiOverlay;
import 'package:media_kit_video/media_kit_video.dart'
    show
        NoVideoControls,
        Video,
        defaultEnterNativeFullscreen,
        defaultExitNativeFullscreen;
import 'package:window_manager/window_manager.dart' show windowManager;

import '../../core/config.dart'
    show mediaControlsHideSeconds, mediaGestureOverlayHideMs;
import '../../core/media/media_cache.dart' show MediaCache;
import '../../core/media/media_custom_previews.dart'
    show MediaCustomPreviews, mediaCustomPreviews;
import '../../core/media/media_kit_playback_engine.dart'
    show MediaKitPlaybackEngine;
import '../../core/media/media_playback_controller.dart'
    show
        MediaPlaybackController,
        MediaPlaybackEngine,
        MediaTrack,
        mediaPlaylistForKind;
import '../../core/media/media_player_gestures.dart'
    show
        MediaDragAxis,
        MediaGestureHalf,
        MediaSwipeAction,
        mediaBrightnessClamp,
        mediaDoubleTapSeekDelta,
        mediaDragAxisOf,
        mediaGestureHalfAt,
        mediaLevelFromDrag,
        mediaSeekTarget,
        mediaSwipeActionOf,
        mediaSwipeSeekDelta;
import '../../core/media/media_screen_brightness.dart'
    show MediaScreenBrightness, PluginMediaScreenBrightness;
import '../../core/media/media_system_volume.dart'
    show
        MediaSystemVolume,
        MediaSystemVolumeSession,
        PluginMediaSystemVolume;
import '../../core/media/media_thumb_source.dart' show MediaThumbSpec;
import '../../core/media/media_types.dart' show MediaKind;
import '../../core/media/media_video_start.dart'
    show MediaVideoStartMode, mediaVideoStartsFullscreen;
import '../appearance.dart';
import '../common_controls.dart' show SmallIconButton;
import 'media_player_level_overlay.dart' show MediaPlayerLevelOverlay;
import 'media_player_panel.dart'
    show
        MediaPlayerIconButton,
        MediaPlayerProgressBar,
        mediaPlayerFractionOf,
        mediaPlayerPositionAt,
        mediaPlayerTimeLabel;

// Подпись времени раньше жила в этом файле: публичное имя оставляем здесь,
// чтобы вызовы и тесты видеоплеера не зависели от места определения.
export 'media_player_panel.dart' show mediaPlayerTimeLabel;

/// Переключение полноэкранного режима площадки (окно Windows, ландшафт
/// Android). Отдельным типом — чтобы виджет-тесты не трогали платформу.
typedef MediaVideoFullscreenToggle = Future<void> Function(bool fullscreen);

/// Плейлист видеоэкрана: только видео из набора, в исходном порядке, и
/// индекс стартового трека уже в этом (отфильтрованном) списке.
({List<MediaTrack> tracks, int start}) mediaVideoPlaylist({
  required List<MediaThumbSpec> specs,
  required int initialIndex,
  required String Function(MediaThumbSpec spec) pathFor,
}) =>
    mediaPlaylistForKind(
      specs: specs,
      initialIndex: initialIndex,
      kind: MediaKind.video,
      pathFor: pathFor,
    );

/// Открыть видеоплеер на наборе медиа (картинки из набора пропускаются).
///
/// [pathFor] — абсолютный путь к файлу по spec: алиасы и папки знает
/// вызывающий, плеер — нет.
/// [startMode] — как запускать (настройка media.videoStartMode).
/// [cache] — кэш тумбнейлов: «превью из кадра» сносит в нём старый кадр
/// файла. [customPreviews] — хранилище обложек (null — общее).
Future<void> openMediaVideo({
  required BuildContext context,
  required List<MediaThumbSpec> specs,
  required int initialIndex,
  required String Function(MediaThumbSpec spec) pathFor,
  MediaPlaybackEngine Function()? engineFactory,
  Widget Function(BuildContext context)? videoViewBuilder,
  MediaVideoFullscreenToggle? onToggleFullscreen,
  MediaVideoStartMode startMode = MediaVideoStartMode.byDefault,
  MediaCache? cache,
  MediaCustomPreviews? customPreviews,
}) {
  if (specs.isEmpty) return Future.value();
  final hasVideo = specs.any((spec) => spec.kind == MediaKind.video);
  if (!hasVideo) return Future.value();
  final safeIndex = initialIndex.clamp(0, specs.length - 1);
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MediaVideoScreen(
        specs: specs,
        initialIndex: safeIndex,
        pathFor: pathFor,
        engineFactory: engineFactory,
        videoViewBuilder: videoViewBuilder,
        onToggleFullscreen: onToggleFullscreen,
        startMode: startMode,
        cache: cache,
        customPreviews: customPreviews,
      ),
    ),
  );
}

class MediaVideoScreen extends StatefulWidget {
  const MediaVideoScreen({
    super.key,
    required this.specs,
    required this.initialIndex,
    required this.pathFor,
    this.engineFactory,
    this.videoViewBuilder,
    this.onToggleFullscreen,
    this.startMode = MediaVideoStartMode.byDefault,
    this.brightness,
    this.systemVolume,
    this.cache,
    this.customPreviews,
    this.screenshot,
  });

  /// Ключ панели управления — тестам видно, показана ли она.
  @visibleForTesting
  static const Key controlsKey = ValueKey<String>('media-video-controls');

  /// Ключ полосы прогресса — тестам удобно её перетаскивать.
  @visibleForTesting
  static const Key progressKey = ValueKey<String>('media-video-progress');

  /// Ключ оверлея громкости — тестам видно, показан ли он.
  @visibleForTesting
  static const Key volumeOverlayKey = ValueKey<String>('media-video-volume');

  /// Ключ оверлея яркости.
  @visibleForTesting
  static const Key brightnessOverlayKey =
      ValueKey<String>('media-video-brightness');

  /// Набор медиа текущей галереи (берутся только видео).
  final List<MediaThumbSpec> specs;

  /// Индекс файла, по которому открыли (в [specs], не в плейлисте).
  final int initialIndex;

  /// Абсолютный путь к файлу по spec.
  final String Function(MediaThumbSpec spec) pathFor;

  /// Создать движок (в тестах — фейк без media_kit).
  final MediaPlaybackEngine Function()? engineFactory;

  /// Построить область видео (в тестах — заглушка без нативной текстуры).
  final Widget Function(BuildContext context)? videoViewBuilder;

  /// Переключить полноэкранный режим (в тестах — запись вызовов).
  final MediaVideoFullscreenToggle? onToggleFullscreen;

  /// Как запускать видео: сразу ли включать полный экран (настройка).
  final MediaVideoStartMode startMode;

  /// Яркость экрана (в тестах — фейк без нативного плагина).
  final MediaScreenBrightness? brightness;

  /// Системная громкость (в тестах — фейк без нативного плагина).
  final MediaSystemVolume? systemVolume;

  /// Кэш тумбнейлов: после новой обложки старый кадр файла надо снести.
  /// null — кэш ещё не открыт (превью всё равно обновится у живых ячеек).
  final MediaCache? cache;

  /// Хранилище обложек видео. null — общее на приложение.
  final MediaCustomPreviews? customPreviews;

  /// Снимок текущего кадра для обложки. null — снимаем у media_kit-движка
  /// (у других движков кадра нет). В тестах подменяется фейком: mpv не
  /// поднимают.
  final Future<Uint8List?> Function()? screenshot;

  @override
  State<MediaVideoScreen> createState() => _MediaVideoScreenState();
}

class _MediaVideoScreenState extends State<MediaVideoScreen> {
  late final MediaPlaybackEngine _engine;
  late final MediaPlaybackController _player;

  /// Панель управления видима.
  bool _controlsShown = true;

  /// Полноэкранный режим включён (окно Windows / ландшафт Android).
  bool _fullscreen = false;

  /// Таймер автоскрытия панели (п. 2.6).
  Timer? _hideTimer;

  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _completedSub;

  /// Яркость экрана: настоящая через плагин, в тестах — фейк.
  late final MediaScreenBrightness _brightness;

  /// Яркость до первого изменения с этого экрана (null — ещё не читали).
  double? _brightnessBefore;

  /// Яркость уже меняли — при уходе её надо вернуть.
  bool _brightnessTouched = false;

  /// Яркость, которую жест просит выставить (последнее запрошенное).
  double? _brightnessWanted;

  /// Яркость, которую плагин уже получил, — от неё считается следующий жест.
  double? _brightnessApplied;

  /// Вызов плагина в работе: второй параллельный не нужен.
  Future<void>? _brightnessFlush;

  /// Системная громкость: настоящая через плагин, в тестах — фейк.
  late final MediaSystemVolumeSession _systemVolume;

  /// Какой оверлей уровня сейчас на экране (null — никакой).
  _MediaLevelKind? _overlayKind;

  /// Уровень в оверлее, 0..1.
  double _overlayLevel = 0;

  /// Таймер скрытия оверлея после отпускания жеста.
  Timer? _overlayTimer;

  /// Размер области жестов (весь кадр): из него считаются доли свайпа.
  Size _gestureSize = Size.zero;

  /// Ось текущего свайпа; null — ещё не решили (жест только начался).
  MediaDragAxis? _dragAxis;

  /// Накопленное смещение текущего свайпа.
  Offset _dragTotal = Offset.zero;

  /// Точка касания в начале свайпа: от неё считается смещение.
  Offset _dragDownPosition = Offset.zero;

  /// Половина экрана, где начался свайп или двойной тап.
  MediaGestureHalf _gestureHalf = MediaGestureHalf.right;

  /// Позиция видео в начале свайпа-перемотки.
  Duration _dragSeekStart = Duration.zero;

  /// Уровень (громкость/яркость) в начале вертикального свайпа.
  double _dragLevelStart = 0;

  /// Кадр снят и сохранён как обложка — значок на пару секунд становится
  /// галочкой: нажатие должно быть видно.
  bool _previewSaved = false;

  /// Таймер возврата значка «превью из кадра».
  Timer? _previewSavedTimer;

  /// Сколько держать галочку после сохранения обложки.
  static const Duration _previewSavedHint = Duration(milliseconds: 1500);

  /// Обложки видео: инъекция из теста или общее хранилище приложения.
  MediaCustomPreviews get _customPreviews =>
      widget.customPreviews ?? mediaCustomPreviews;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      // Свободная ориентация по умолчанию (п. 2.5): предыдущий экран мог
      // зафиксировать другую. Кнопка «на весь экран» включает ландшафт.
      unawaited(
        SystemChrome.setPreferredOrientations(const <DeviceOrientation>[]),
      );
    }
    _brightness = widget.brightness ?? const PluginMediaScreenBrightness();
    // Исходная яркость нужна и как база жеста, и как значение для возврата.
    unawaited(_loadBrightness());
    _systemVolume = MediaSystemVolumeSession(
      widget.systemVolume ?? const PluginMediaSystemVolume(),
    );
    // Уровень системной громкости до входа вернём при выходе.
    unawaited(_systemVolume.load());
    final playlist = mediaVideoPlaylist(
      specs: widget.specs,
      initialIndex: widget.initialIndex,
      pathFor: widget.pathFor,
    );
    _engine =
        widget.engineFactory?.call() ?? MediaKitPlaybackEngine(video: true);
    _player = MediaPlaybackController(
      engine: _engine,
      tracks: playlist.tracks,
      initialIndex: playlist.start,
    );
    _playingSub = _player.playingStream.listen(_onPlayingChanged);
    _completedSub = _player.completedStream.listen((completed) {
      if (!completed) return;
      // Ролик кончился — панель нужна: следующий шаг выбирает человек.
      _showControls();
      // Воспроизведение закончилось — яркость возвращаем системную (п. 2.4).
      _hideLevelOverlay();
      unawaited(_restoreBrightness());
    });
    // Первый кадр и автозапуск — после того, как экран отрисован: движку
    // нужен видеовыход, а он поднимается из post-frame callback.
    WidgetsBinding.instance.addPostFrameCallback((_) => _startPlayback());
  }

  @override
  void dispose() {
    _cancelHide();
    _cancelOverlayTimer();
    _cancelPreviewSavedHint();
    _playingSub?.cancel();
    _completedSub?.cancel();
    final wasFullscreen = _fullscreen;
    unawaited(_player.dispose());
    // Ушли с видеоэкрана — возвращаем яркость, которую менял жест (п. 2.4).
    unawaited(_restoreBrightness());
    // И системную громкость — к уровню, который был до входа.
    unawaited(_systemVolume.restore());
    if (wasFullscreen) {
      // Ушли с экрана в полноэкранном режиме — возвращаем платформу.
      final toggle = widget.onToggleFullscreen ?? _platformFullscreen;
      unawaited(toggle(false).catchError((_) {}));
    }
    super.dispose();
  }

  // ── Запуск ──────────────────────────────────────────────────────────────

  /// Поднять движок и начать воспроизведение: пользователь уже выбрал
  /// видео тапом, лишнее нажатие «пуск» не нужно.
  Future<void> _startPlayback() async {
    if (!mounted) return;
    await _player.init();
    if (!mounted) return;
    // Режим запуска: полный экран включаем ДО воспроизведения — тем же
    // путём, что кнопка панели (Android: ландшафт + immersive, Windows:
    // окно + нативный режим mpv). «По умолчанию» решает платформа.
    if (mediaVideoStartsFullscreen(
      widget.startMode,
      android: Platform.isAndroid,
    )) {
      await _setFullscreen(true);
      if (!mounted) return;
    }
    await _player.play();
    if (!mounted) return;
    // Поток playing у реального движка придёт сам, но первый кадр панели
    // должен сразу показать «пауза» — не ждём подписки.
    setState(() {});
    _scheduleHide();
  }

  // ── Панель и автоскрытие ────────────────────────────────────────────────

  void _onPlayingChanged(bool playing) {
    if (!mounted) return;
    if (playing) {
      // Снова играем — подсказка о сохранённой обложке больше не нужна.
      _cancelPreviewSavedHint();
      setState(() {}); // значок пуск/пауза читает состояние контроллера
      _scheduleHide();
      return;
    }
    _cancelHide();
    if (_dragAxis != null) {
      // Пауза пришла от свайпа-перемотки: панель тут ни при чём, и экран
      // не должен показывать её сам. Обновляем только значок.
      setState(() {});
      return;
    }
    // Пауза (в том числе на время перемотки) — панель остаётся на экране.
    setState(() => _controlsShown = true);
  }

  /// Запланировать автоскрытие: только когда играем и панель видима.
  void _scheduleHide() {
    _cancelHide();
    if (!mounted || !_controlsShown || !_player.playing) return;
    _hideTimer = Timer(
      Duration(seconds: mediaControlsHideSeconds),
      () {
        if (!mounted) return;
        _hideTimer = null;
        setState(() => _controlsShown = false);
      },
    );
  }

  void _cancelHide() {
    _hideTimer?.cancel();
    _hideTimer = null;
  }

  /// Показать панель и начать отсчёт автоскрытия.
  void _showControls() {
    _cancelHide();
    if (!_controlsShown) setState(() => _controlsShown = true);
    _scheduleHide();
  }

  /// Тап по экрану: скрыть/показать панель.
  void _toggleControls() {
    setState(() => _controlsShown = !_controlsShown);
    if (_controlsShown) {
      _scheduleHide();
    } else {
      _cancelHide();
    }
  }

  /// Действие в панели: панель остаётся и отсчёт автоскрытия начинается
  /// заново.
  void _keepControls() => _scheduleHide();

  // ── Жесты по кадру (п. 2.3) ─────────────────────────────────────────────

  /// Палец/мышь коснулись кадра: зону жеста берём именно отсюда. В
  /// onPanStart координата уже сдвинута на порог жеста — у самой середины
  /// экрана это перевернуло бы громкость с яркостью.
  void _onPanDown(DragDownDetails details) {
    _gestureHalf = mediaGestureHalfAt(
      details.localPosition.dx,
      _gestureSize.width,
    );
    _dragDownPosition = details.localPosition;
    _dragTotal = Offset.zero;
    _dragAxis = null;
  }

  /// Жест начался: ось решим по первому движению.
  void _onPanStart(DragStartDetails details) {
    _dragAxis = null;
    _cancelHide();
  }

  void _onPanUpdate(DragUpdateDetails details) {
    // Смещение считаем от точки касания: порог жеста уже перешагнут
    // (распознаватель отдал жест), поэтому ось решается с первого события.
    _dragTotal = details.localPosition - _dragDownPosition;
    final axis = _dragAxis ?? _resolveDragAxis();
    if (axis == null) return;
    switch (mediaSwipeActionOf(axis: axis, half: _gestureHalf)) {
      case MediaSwipeAction.seek:
        _previewSeek(_swipeSeekTarget());
      case MediaSwipeAction.volume:
        _onVolumeDrag();
      case MediaSwipeAction.brightness:
        _onBrightnessDrag();
    }
  }

  /// Ось жеста по накопленному смещению. Пока порог не перешагнут — null:
  /// мелкая дрожь пальца не должна переключать громкость на перемотку.
  MediaDragAxis? _resolveDragAxis() {
    if (_dragTotal.distance < kPanSlop) return null;
    final axis = mediaDragAxisOf(_dragTotal);
    _dragAxis = axis;
    _beginGesture(axis);
    return axis;
  }

  /// Жест отпустили (или отменили): закончить перемотку, спрятать оверлей.
  void _onPanEnd() {
    final axis = _dragAxis;
    _dragAxis = null;
    if (axis == MediaDragAxis.horizontal) {
      unawaited(_finishSwipeSeek());
    } else if (axis == MediaDragAxis.vertical) {
      _scheduleOverlayHide();
    }
    _scheduleHide();
  }

  /// Что запомнить на старте выбранного действия: от этих значений жест
  /// считается приращением, а не абсолютом.
  void _beginGesture(MediaDragAxis axis) {
    switch (mediaSwipeActionOf(axis: axis, half: _gestureHalf)) {
      case MediaSwipeAction.seek:
        _dragSeekStart = _player.position;
      case MediaSwipeAction.volume:
        // База — системная громкость, а не громкость mpv.
        _dragLevelStart = _systemVolume.level;
        unawaited(_systemVolume.load());
      case MediaSwipeAction.brightness:
        // База — текущая яркость: первый жест идёт от системной, следующий
        // продолжает с того, что уже выставлено (не прыгает назад).
        _dragLevelStart = _brightnessApplied ?? _brightnessBefore ?? 1.0;
        unawaited(_loadBrightness());
    }
  }

  /// Позиция, которой свайп соответствует: приращение от начала жеста,
  /// в границах файла.
  Duration _swipeSeekTarget() {
    final delta = mediaSwipeSeekDelta(
      dx: _dragTotal.dx,
      width: _gestureSize.width,
    );
    return mediaSeekTarget(
      position: _dragSeekStart,
      delta: delta,
      duration: _player.duration,
    );
  }

  /// Показ кадра при свайпе-перемотке. Очереди нет: контроллер сам
  /// применяет последнюю цель, а отпускание дождётся финальной позиции.
  void _previewSeek(Duration target) {
    unawaited(_player.seekPreview(target));
  }

  /// Свайп отпустили: контроллер применит последнюю позицию и вернёт
  /// состояние до перемотки (играло — играет, стояло — стоит).
  Future<void> _finishSwipeSeek() async {
    try {
      await _player.endSeekPreview();
    } catch (_) {
      // Перемотка не удалась — состояние восстановит следующий пуск.
    }
  }

  /// Вертикальный свайп в правой половине: системная громкость (ТЗ, п. 2.3).
  void _onVolumeDrag() {
    final level = mediaLevelFromDrag(
      start: _dragLevelStart,
      dy: _dragTotal.dy,
      height: _gestureSize.height,
    );
    _showLevelOverlay(_MediaLevelKind.volume, level);
    _systemVolume.request(level);
  }

  /// Вертикальный свайп в левой половине: яркость экрана (ТЗ, п. 2.3–2.4).
  void _onBrightnessDrag() {
    final level = mediaBrightnessClamp(
      mediaLevelFromDrag(
        start: _dragLevelStart,
        dy: _dragTotal.dy,
        height: _gestureSize.height,
      ),
    );
    _showLevelOverlay(_MediaLevelKind.brightness, level);
    _requestBrightness(level);
  }

  /// Двойной тап: справа вперёд, слева назад (ТЗ, п. 2.3).
  void _onDoubleTapDown(TapDownDetails details) {
    _gestureHalf = mediaGestureHalfAt(
      details.localPosition.dx,
      _gestureSize.width,
    );
  }

  Future<void> _doubleTapSeek() async {
    final target = mediaSeekTarget(
      position: _player.position,
      delta: mediaDoubleTapSeekDelta(_gestureHalf),
      duration: _player.duration,
    );
    await _player.seek(target);
    if (!mounted) return;
    _scheduleHide();
  }

  // ── Яркость (screen_brightness) ─────────────────────────────────────────

  /// Прочитать исходную яркость один раз: это база первого жеста и значение,
  /// к которому экран вернётся. Платформа не отдала — оставляем максимум.
  Future<void> _loadBrightness() async {
    if (_brightnessBefore != null) return;
    final level = await _brightness.current();
    _brightnessBefore = level;
  }

  /// Попросить яркость из жеста.
  ///
  /// Жест сыплет обновлениями чаще, чем платформа успевает их применить
  /// (на Windows это вызов WMI), поэтому в работе всегда один вызов, а
  /// выставляется последнее значение: очередь вызовов отставала бы от
  /// пальца. Первое изменение помечает яркость «своей» — только тогда уход
  /// с экрана вернёт системную.
  void _requestBrightness(double level) {
    _brightnessWanted = mediaBrightnessClamp(level);
    if (_brightnessFlush != null) return;
    final flush = _flushBrightness();
    _brightnessFlush = flush;
    unawaited(
      flush.whenComplete(() {
        if (identical(_brightnessFlush, flush)) _brightnessFlush = null;
      }),
    );
  }

  Future<void> _flushBrightness() async {
    while (_brightnessWanted != null) {
      final target = _brightnessWanted!;
      _brightnessWanted = null;
      if (_brightnessApplied == target) continue;
      _brightnessApplied = target;
      _brightnessTouched = true;
      try {
        await _brightness.set(target);
      } catch (_) {
        // Платформа не умеет менять яркость — кадр и звук важнее.
      }
    }
  }

  /// Вернуть системную яркость (уход с экрана, конец ролика).
  Future<void> _restoreBrightness() async {
    if (!_brightnessTouched) return;
    _brightnessTouched = false;
    _brightnessWanted = null;
    _brightnessApplied = null;
    _brightnessBefore = null;
    try {
      // Незакончённый вызов жеста должен лечь в плагин раньше возврата —
      // иначе он вернул бы яркость после сброса.
      final pending = _brightnessFlush;
      if (pending != null) await pending;
      await _brightness.reset();
    } catch (_) {
      // Платформа не дала вернуть яркость — кадр и звук важнее.
    }
  }

  // ── Оверлей уровня ──────────────────────────────────────────────────────

  void _showLevelOverlay(_MediaLevelKind kind, double level) {
    _cancelOverlayTimer();
    if (_overlayKind == kind && _overlayLevel == level) return;
    setState(() {
      _overlayKind = kind;
      _overlayLevel = level;
    });
  }

  void _hideLevelOverlay() {
    _cancelOverlayTimer();
    if (_overlayKind == null) return;
    setState(() => _overlayKind = null);
  }

  /// Жест отпустили: оверлей ещё немного висит, чтобы человек увидел, что
  /// именно выставил.
  void _scheduleOverlayHide() {
    _cancelOverlayTimer();
    _overlayTimer = Timer(
      Duration(milliseconds: mediaGestureOverlayHideMs),
      () {
        _overlayTimer = null;
        if (!mounted) return;
        setState(() => _overlayKind = null);
      },
    );
  }

  void _cancelOverlayTimer() {
    _overlayTimer?.cancel();
    _overlayTimer = null;
  }

  // ── Действия ────────────────────────────────────────────────────────────

  Future<void> _togglePlay() async {
    await _player.togglePlay();
    _keepControls();
  }

  Future<void> _previous() async {
    await _player.previous();
    if (!mounted) return;
    setState(() {}); // кнопки пред./след. читают границы нового трека
    _keepControls();
  }

  Future<void> _next() async {
    await _player.next();
    if (!mounted) return;
    setState(() {});
    _keepControls();
  }

  /// Сделать обложку файла из текущего кадра. Кнопка есть только на паузе:
  /// на ходу «текущий кадр» не выбрать.
  ///
  /// Порядок: снять кадр → сохранить его обложкой → снести тумбнейлы файла
  /// (в них лежал автоматический кадр). Кадр не снялся — ничего не меняем.
  Future<void> _makePreviewFromFrame() async {
    final track = _player.currentTrack;
    final spec = _currentSpec();
    if (track == null || spec == null) return;
    _keepControls();
    final jpeg = await _shootFrame();
    if (!mounted) return;
    if (jpeg == null || jpeg.isEmpty) return;
    final saved = await _customPreviews.saveFor(track.absPath, jpeg);
    if (!mounted) return;
    if (!saved) return;
    // Кэш тумбнейлов держал кадр, снятый автоматически: без сноса обложка
    // не сменилась бы ни в списке, ни в галерее.
    try {
      await widget.cache?.invalidate(
        alias: spec.alias,
        relPath: spec.relPath,
        size: spec.size,
        mtimeMs: spec.mtimeMs,
        kind: spec.kind,
      );
    } catch (_) {
      // Кэш — производное: живые ячейки обновит уведомление хранилища.
    }
    if (!mounted) return;
    _showPreviewSavedHint();
  }

  /// Снять кадр: инъекция из теста, иначе — свой проигрыватель media_kit.
  /// У других движков видеовыхода нет, кадра тоже.
  Future<Uint8List?> _shootFrame() {
    final shoot = widget.screenshot;
    if (shoot != null) return shoot();
    final engine = _engine;
    return engine is MediaKitPlaybackEngine
        ? engine.screenshotJpeg()
        : Future<Uint8List?>.value(null);
  }

  /// Элемент набора, который сейчас играет: алиас и путь внутри алиаса
  /// (ключ кэша тумбнейлов) есть только у spec, у трека их нет.
  MediaThumbSpec? _currentSpec() {
    final track = _player.currentTrack;
    if (track == null) return null;
    for (final spec in widget.specs) {
      if (spec.kind != MediaKind.video) continue;
      if (widget.pathFor(spec) == track.absPath) return spec;
    }
    return null;
  }

  /// Показать, что обложка сохранена: значок кнопки на пару секунд
  /// становится галочкой.
  void _showPreviewSavedHint() {
    _previewSavedTimer?.cancel();
    setState(() => _previewSaved = true);
    _previewSavedTimer = Timer(_previewSavedHint, () {
      if (!mounted) return;
      _previewSavedTimer = null;
      setState(() => _previewSaved = false);
    });
  }

  void _cancelPreviewSavedHint() {
    _previewSavedTimer?.cancel();
    _previewSavedTimer = null;
    _previewSaved = false;
  }

  /// Переключить полноэкранный режим и запомнить его для иконки.
  Future<void> _setFullscreen(bool value) async {
    if (_fullscreen == value) return;
    if (mounted) setState(() => _fullscreen = value);
    _keepControls();
    try {
      await (widget.onToggleFullscreen ?? _platformFullscreen)(value);
    } catch (_) {
      // Платформа не дала переключить режим — картинка и звук важнее.
    }
  }

  /// Полноэкранный режим платформы (см. п. 2.5 ТЗ).
  Future<void> _platformFullscreen(bool fullscreen) async {
    if (Platform.isAndroid) {
      if (fullscreen) {
        await SystemChrome.setPreferredOrientations(const [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        await SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.immersiveSticky,
          overlays: const <SystemUiOverlay>[],
        );
      } else {
        // Свободная ориентация и привычный edge-to-edge (как в main.dart).
        await SystemChrome.setPreferredOrientations(
          const <DeviceOrientation>[],
        );
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      }
      return;
    }
    if (!(Platform.isWindows || Platform.isLinux || Platform.isMacOS)) return;
    // Сперва окно, затем нативный режим mpv: иначе окно и видеовыход
    // расходятся в состоянии (требование ТЗ).
    try {
      await windowManager.setFullScreen(fullscreen);
    } catch (_) {
      // window_manager мог не подняться — ниже всё равно пробуем mpv.
    }
    if (fullscreen) {
      await defaultEnterNativeFullscreen();
    } else {
      await defaultExitNativeFullscreen();
    }
  }

  // ── Сборка ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final hasTrack = _player.currentTrack != null;
    return Scaffold(
      backgroundColor: AppAppearance.mediaViewerBackground,
      body: Stack(
        children: [
          Positioned.fill(
            child: hasTrack
                ? (widget.videoViewBuilder?.call(context) ?? _buildVideoView())
                : _emptyMessage(),
          ),
          // Жесты по всему кадру: тап — панель, двойной тап — шаг перемотки,
          // свайп — перемотка/громкость/яркость (п. 2.3). Панель лежит выше
          // и забирает свои нажатия себе.
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Размер области нужен обработчикам жестов: доли свайпа
                // считаются от него, а не от размеров виджета-кадра.
                _gestureSize = constraints.biggest;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggleControls,
                  onDoubleTapDown: _onDoubleTapDown,
                  onDoubleTap: () => unawaited(_doubleTapSeek()),
                  onPanDown: _onPanDown,
                  onPanStart: _onPanStart,
                  onPanUpdate: _onPanUpdate,
                  onPanEnd: (_) => _onPanEnd(),
                  onPanCancel: _onPanEnd,
                );
              },
            ),
          ),
          // Оверлеи уровня: громкость слева, яркость справа (п. 2.3).
          Positioned.fill(
            child: IgnorePointer(
              child: SafeArea(
                child: Stack(
                  children: [
                    _buildLevelOverlay(_MediaLevelKind.volume),
                    _buildLevelOverlay(_MediaLevelKind.brightness),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: SafeArea(child: _buildControlsOverlay(hasTrack)),
          ),
        ],
      ),
    );
  }

  /// Оверлей уровня. Оба живут в дереве всегда, показ — прозрачностью:
  /// анимация появления/исчезновения не пересоздаёт дерево.
  Widget _buildLevelOverlay(_MediaLevelKind kind) {
    final isBrightness = kind == _MediaLevelKind.brightness;
    final level =
        isBrightness ? mediaBrightnessClamp(_overlayLevel) : _overlayLevel;
    return Align(
      alignment: isBrightness ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppAppearance.mediaPlayerOverlayMargin,
        ),
        child: AnimatedOpacity(
          key: isBrightness
              ? MediaVideoScreen.brightnessOverlayKey
              : MediaVideoScreen.volumeOverlayKey,
          opacity: _overlayKind == kind ? 1.0 : 0.0,
          duration: AppAppearance.mediaPlayerPanelFade,
          child: MediaPlayerLevelOverlay(
            icon: isBrightness ? Icons.wb_sunny : Icons.volume_up,
            level: level,
          ),
        ),
      ),
    );
  }

  Widget _buildVideoView() {
    final engine = _engine;
    final controller =
        engine is MediaKitPlaybackEngine ? engine.videoController : null;
    if (controller == null) return const SizedBox.shrink();
    return Video(
      controller: controller,
      // Своя панель вместо встроенных средств управления.
      controls: NoVideoControls,
      fit: BoxFit.contain,
      fill: AppAppearance.mediaViewerBackground,
      // Полноэкранный режим — те же обработчики, что у кнопки панели.
      onEnterFullscreen: () => _setFullscreen(true),
      onExitFullscreen: () => _setFullscreen(false),
    );
  }

  Widget _emptyMessage() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Нечего воспроизводить',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: AppAppearance.previewFontSize,
            color: AppAppearance.mediaViewerIconIdle,
          ),
        ),
      ),
    );
  }

  Widget _buildControlsOverlay(bool hasTrack) {
    return IgnorePointer(
      ignoring: !_controlsShown,
      child: AnimatedOpacity(
        key: MediaVideoScreen.controlsKey,
        opacity: _controlsShown ? 1.0 : 0.0,
        duration: AppAppearance.mediaPlayerPanelFade,
        child: Stack(
          children: [
            Positioned(
              top: 2,
              left: 2,
              child: SmallIconButton(
                tooltip: 'Назад',
                icon: Icons.arrow_back,
                color: AppAppearance.mediaViewerIcon,
                shadows: _videoControlShadows(),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            // Превью из текущего кадра: только на паузе — на ходу кадр
            // не выбрать. Слот в Stack постоянный: появление кнопки не
            // должно менять состав детей, иначе панель пересоздаётся и
            // перетаскивание полосы (оно же ставит видео на паузу)
            // обрывается на первом же движении.
            if (hasTrack)
              Positioned(
                top: 2,
                right: 2,
                child: _player.playing
                    ? const SizedBox.shrink()
                    : SmallIconButton(
                        tooltip: 'Превью из кадра',
                        icon: _previewSaved
                            ? Icons.check
                            : Icons.photo_camera_outlined,
                        color: AppAppearance.mediaViewerIcon,
                        shadows: _videoControlShadows(),
                        onPressed: () => unawaited(_makePreviewFromFrame()),
                      ),
              ),
            if (hasTrack)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AnimatedSlide(
                  offset: _controlsShown
                      ? Offset.zero
                      : const Offset(0, AppAppearance.mediaPlayerPanelSlide),
                  duration: AppAppearance.mediaPlayerPanelFade,
                  child: _VideoControls(
                    player: _player,
                    fullscreen: _fullscreen,
                    onPlayPause: _togglePlay,
                    onPrevious: _previous,
                    onNext: _next,
                    onToggleFullscreen: () =>
                        unawaited(_setFullscreen(!_fullscreen)),
                    onSeekStart: _cancelHide,
                    onSeekEnd: _keepControls,
                    onInteraction: _keepControls,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Оверлей уровня ────────────────────────────────────────────────────────

/// Тень значков и времени панели видео: заблюренная чёрная копия под
/// чёткой белой — тот же приём, что у скрепки. Цвет и радиус — в
/// AppAppearance, чтобы их можно было подкрутить без правки экрана.
List<Shadow> _videoControlShadows() => <Shadow>[
      Shadow(
        color: AppAppearance.mediaPlayerIconShadow,
        blurRadius: AppAppearance.mediaPlayerIconShadowBlur,
      ),
    ];

/// Что показывает оверлей вертикального жеста.
enum _MediaLevelKind { volume, brightness }

// ── Панель ────────────────────────────────────────────────────────────────

/// Нижняя панель: время, полоса прогресса, кнопки.
///
/// Позиция и длительность приходят стримами и перерисовывают ТОЛЬКО панель:
/// видеокадр пересобирать на каждый тик позиции незачем.
class _VideoControls extends StatefulWidget {
  const _VideoControls({
    required this.player,
    required this.fullscreen,
    required this.onPlayPause,
    required this.onPrevious,
    required this.onNext,
    required this.onToggleFullscreen,
    required this.onSeekStart,
    required this.onSeekEnd,
    required this.onInteraction,
  });

  final MediaPlaybackController player;
  final bool fullscreen;
  final Future<void> Function() onPlayPause;
  final Future<void> Function() onPrevious;
  final Future<void> Function() onNext;
  final VoidCallback onToggleFullscreen;

  /// Полоса взята в руку: автоскрытие панели отменяется.
  final VoidCallback onSeekStart;

  /// Полосу отпустили: отсчёт автоскрытия начинается заново.
  final VoidCallback onSeekEnd;

  /// Любое действие в панели — продлить показ.
  final VoidCallback onInteraction;

  @override
  State<_VideoControls> createState() => _VideoControlsState();
}

class _VideoControlsState extends State<_VideoControls> {
  /// Доля полосы, которую тянет пользователь; null — показываем позицию
  /// плеера.
  double? _dragFraction;

  /// Показать кадр целевой позиции (перемотка в процессе). Очереди нет:
  /// контроллер применяет последнюю цель.
  void _preview(Duration target) {
    unawaited(widget.player.seekPreview(target));
  }

  /// Полосу отпустили: контроллер применит последнюю позицию и вернёт
  /// прежнее состояние (играло — играет, стояло — стоит).
  Future<void> _endSeek() async {
    setState(() => _dragFraction = null);
    try {
      await widget.player.endSeekPreview();
    } catch (_) {
      // Перемотка не удалась — панель всё равно должна отпустить полосу.
    } finally {
      if (mounted) widget.onSeekEnd();
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeStyle = TextStyle(
      fontSize: AppAppearance.previewFontSize,
      color: AppAppearance.mediaViewerText,
      shadows: _videoControlShadows(),
    );
    // Плашки нет: панель прозрачная, читаемость держат тени значков и
    // времени. Низ прижат ближе к краю кадра, чем у панели с плашкой.
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppAppearance.mediaPlayerPanelPadding,
        AppAppearance.mediaPlayerPanelPadding,
        AppAppearance.mediaPlayerPanelPadding,
        AppAppearance.mediaVideoPanelPaddingBottom,
      ),
      child: StreamBuilder<Duration>(
        stream: widget.player.positionStream,
        initialData: widget.player.position,
        builder: (context, positionSnap) {
          return StreamBuilder<Duration>(
            stream: widget.player.durationStream,
            initialData: widget.player.duration,
            builder: (context, durationSnap) {
              final duration = durationSnap.data ?? Duration.zero;
              final position = positionSnap.data ?? Duration.zero;
              final drag = _dragFraction;
              final shownPosition =
                  drag == null ? position : mediaPlayerPositionAt(drag, duration);

              void seekStart(double fraction) {
                _dragFraction = fraction;
                widget.onSeekStart();
                setState(() {});
                _preview(mediaPlayerPositionAt(fraction, duration));
              }

              void seekChanged(double fraction) {
                setState(() => _dragFraction = fraction);
                _preview(mediaPlayerPositionAt(fraction, duration));
              }

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: AppAppearance.mediaPlayerTimeWidth,
                        child: Text(
                          mediaPlayerTimeLabel(shownPosition),
                          style: timeStyle,
                        ),
                      ),
                      Expanded(
                        child: MediaPlayerProgressBar(
                          key: MediaVideoScreen.progressKey,
                          fraction: drag ?? mediaPlayerFractionOf(position, duration),
                          onStart: seekStart,
                          onChanged: seekChanged,
                          onEnd: () => unawaited(_endSeek()),
                        ),
                      ),
                      SizedBox(
                        width: AppAppearance.mediaPlayerTimeWidth,
                        child: Text(
                          mediaPlayerTimeLabel(duration),
                          textAlign: TextAlign.right,
                          style: timeStyle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppAppearance.mediaVideoPanelRowGap),
                  SizedBox(
                    height: AppAppearance.mediaPlayerPlayTapSize,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // По центру: пред. / пуск-пауза / след.
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MediaPlayerIconButton(
                              icon: Icons.skip_previous,
                              iconSize: AppAppearance.mediaPlayerNavIconSize,
                              tapSize: AppAppearance.mediaPlayerNavTapSize,
                              tooltip: 'Предыдущий',
                              withShadow: true,
                              onPressed: widget.player.hasPrevious
                                  ? () {
                                      widget.onInteraction();
                                      unawaited(widget.onPrevious());
                                    }
                                  : null,
                            ),
                            MediaPlayerIconButton(
                              icon: widget.player.playing
                                  ? Icons.pause
                                  : Icons.play_arrow,
                              iconSize: AppAppearance.mediaPlayerPlayIconSize,
                              tapSize: AppAppearance.mediaPlayerPlayTapSize,
                              tooltip: widget.player.playing
                                  ? 'Пауза'
                                  : 'Смотреть',
                              withShadow: true,
                              onPressed: () => unawaited(_togglePlay()),
                            ),
                            MediaPlayerIconButton(
                              icon: Icons.skip_next,
                              iconSize: AppAppearance.mediaPlayerNavIconSize,
                              tapSize: AppAppearance.mediaPlayerNavTapSize,
                              tooltip: 'Следующий',
                              withShadow: true,
                              onPressed: widget.player.hasNext
                                  ? () {
                                      widget.onInteraction();
                                      unawaited(widget.onNext());
                                    }
                                  : null,
                            ),
                          ],
                        ),
                        // Справа в том же ряду — «на весь экран».
                        Align(
                          alignment: Alignment.centerRight,
                          child: MediaPlayerIconButton(
                            icon: widget.fullscreen
                                ? Icons.fullscreen_exit
                                : Icons.fullscreen,
                            iconSize: AppAppearance.iconSize,
                            tapSize: AppAppearance.mediaPlayerFullscreenTapSize,
                            tooltip: widget.fullscreen
                                ? 'Выйти из полного экрана'
                                : 'На весь экран',
                            withShadow: true,
                            onPressed: () {
                              widget.onInteraction();
                              widget.onToggleFullscreen();
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _togglePlay() async {
    widget.onInteraction();
    await widget.onPlayPause();
    if (mounted) setState(() {});
  }
}

