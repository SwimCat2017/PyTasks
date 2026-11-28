// ─────────────────────────────────────────────────────────────────────────
// media_audio_screen.dart — экран аудиоплеера (этап 5 плана медиа)
//
// Панель собрана из тех же частей, что у видеоплеера: полоса прогресса из
// общей панели (media_player_panel.dart) — голубая просмотренная часть,
// серый полупрозрачный остаток, голубой кружок позиции, время «мм:сс» слева
// и справа; рядом кнопок по центру крупная пуск/пауза, по бокам чуть меньше
// пред./след. В отличие от видео, у аудио панель на тёмной плашке.
// Воспроизведением управляет общий контроллер
// (media_playback_controller.dart), движок на media_kit создаётся БЕЗ
// видеовыхода: лишняя видеотекстура аудио ни к чему.
//
// Чего здесь НЕТ по ТЗ (п. 3): жеста яркости, кнопки полного экрана,
// автоскрытия панели, управления из уведомления Android и фонового
// воспроизведения — это отложено.
//
// ГРОМКОСТЬ — СИСТЕМНАЯ: вертикальный свайп по центральной части меняет
// громкость устройства (volume_controller), а не громкость mpv; уход с
// экрана возвращает уровень, который был до входа. Оверлей уровня — тот
// же, что у видеоплеера.
//
// ПЛЕЙЛИСТ — аудио текущего набора (галереи): остальные типы пропускаются,
// чтобы «следующий» не открывал в плеере фото или PDF. В центре вместо
// обложки — круг со значком ноты: метаданные файла в этой итерации не
// читаем.
//
// Все цвета и размеры — из AppAppearance; настроечных чисел своих нет.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/config.dart' show mediaGestureOverlayHideMs;
import '../../core/media/media_kit_playback_engine.dart'
    show MediaKitPlaybackEngine;
import '../../core/media/media_playback_controller.dart'
    show
        MediaPlaybackController,
        MediaPlaybackEngine,
        MediaTrack,
        mediaPlaylistForKind;
import '../../core/media/media_player_gestures.dart'
    show mediaLevelFromDrag;
import '../../core/media/media_system_volume.dart'
    show
        MediaSystemVolume,
        MediaSystemVolumeSession,
        PluginMediaSystemVolume;
import '../../core/media/media_thumb_source.dart' show MediaThumbSpec;
import '../../core/media/media_types.dart' show MediaKind;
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

/// Плейлист аудиоэкрана: только аудио из набора, в исходном порядке, и
/// индекс стартового трека уже в этом (отфильтрованном) списке.
({List<MediaTrack> tracks, int start}) mediaAudioPlaylist({
  required List<MediaThumbSpec> specs,
  required int initialIndex,
  required String Function(MediaThumbSpec spec) pathFor,
}) =>
    mediaPlaylistForKind(
      specs: specs,
      initialIndex: initialIndex,
      kind: MediaKind.audio,
      pathFor: pathFor,
    );

/// Открыть аудиоплеер на наборе медиа (не аудио из набора пропускается).
///
/// [pathFor] — абсолютный путь к файлу по spec: алиасы и папки знает
/// вызывающий, плеер — нет.
Future<void> openMediaAudio({
  required BuildContext context,
  required List<MediaThumbSpec> specs,
  required int initialIndex,
  required String Function(MediaThumbSpec spec) pathFor,
  MediaPlaybackEngine Function()? engineFactory,
}) {
  if (specs.isEmpty) return Future.value();
  final hasAudio = specs.any((spec) => spec.kind == MediaKind.audio);
  if (!hasAudio) return Future.value();
  final safeIndex = initialIndex.clamp(0, specs.length - 1);
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MediaAudioScreen(
        specs: specs,
        initialIndex: safeIndex,
        pathFor: pathFor,
        engineFactory: engineFactory,
      ),
    ),
  );
}

class MediaAudioScreen extends StatefulWidget {
  const MediaAudioScreen({
    super.key,
    required this.specs,
    required this.initialIndex,
    required this.pathFor,
    this.engineFactory,
    this.systemVolume,
  });

  /// Ключ нижней панели — тестам видно, что она на экране.
  @visibleForTesting
  static const Key panelKey = ValueKey<String>('media-audio-panel');

  /// Ключ полосы прогресса — тестам удобно её перетаскивать.
  @visibleForTesting
  static const Key progressKey = ValueKey<String>('media-audio-progress');

  /// Ключ оверлея громкости — тестам видно, показан ли он.
  @visibleForTesting
  static const Key volumeOverlayKey =
      ValueKey<String>('media-audio-volume');

  /// Набор медиа текущей галереи (берутся только аудио).
  final List<MediaThumbSpec> specs;

  /// Индекс файла, по которому открыли (в [specs], не в плейлисте).
  final int initialIndex;

  /// Абсолютный путь к файлу по spec.
  final String Function(MediaThumbSpec spec) pathFor;

  /// Создать движок (в тестах — фейк без media_kit).
  final MediaPlaybackEngine Function()? engineFactory;

  /// Системная громкость (в тестах — фейк без нативного плагина).
  final MediaSystemVolume? systemVolume;

  @override
  State<MediaAudioScreen> createState() => _MediaAudioScreenState();
}

class _MediaAudioScreenState extends State<MediaAudioScreen> {
  late final MediaPlaybackEngine _engine;
  late final MediaPlaybackController _player;

  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _completedSub;

  /// Системная громкость: настоящая через плагин, в тестах — фейк.
  late final MediaSystemVolumeSession _systemVolume;

  /// Оверлей громкости видим (жест идёт или только что закончился).
  bool _volumeOverlayShown = false;

  /// Уровень в оверлее, 0..1.
  double _volumeLevel = 0;

  /// Таймер скрытия оверлея после отпускания жеста.
  Timer? _overlayTimer;

  /// Высота области жеста: из неё считаются доли свайпа.
  double _gestureHeight = 0;

  /// Уровень в начале вертикального свайпа.
  double _volumeDragStart = 0;

  /// Накопленное смещение текущего вертикального свайпа.
  double _volumeDragDy = 0;

  @override
  void initState() {
    super.initState();
    _systemVolume = MediaSystemVolumeSession(
      widget.systemVolume ?? const PluginMediaSystemVolume(),
    );
    unawaited(_systemVolume.load());
    final playlist = mediaAudioPlaylist(
      specs: widget.specs,
      initialIndex: widget.initialIndex,
      pathFor: widget.pathFor,
    );
    // Видеовыход аудио не нужен: кадр показывать некуда, а текстура на
    // Android стоит памяти.
    _engine =
        widget.engineFactory?.call() ?? MediaKitPlaybackEngine(video: false);
    _player = MediaPlaybackController(
      engine: _engine,
      tracks: playlist.tracks,
      initialIndex: playlist.start,
    );
    _playingSub = _player.playingStream.listen((_) {
      if (mounted) setState(() {}); // значок пуск/пауза читает состояние
    });
    _completedSub = _player.completedStream.listen((completed) {
      if (!completed || !mounted) return;
      // Трек кончился: значок снова «пуск», следующий шаг выбирает человек.
      _hideVolumeOverlay();
      setState(() {});
    });
    // Пользователь уже выбрал файл тапом — лишнее нажатие «пуск» не нужно.
    WidgetsBinding.instance.addPostFrameCallback((_) => _startPlayback());
  }

  @override
  void dispose() {
    _cancelOverlayTimer();
    _playingSub?.cancel();
    _completedSub?.cancel();
    unawaited(_player.dispose());
    // Ушли с аудиоэкрана — возвращаем системную громкость к исходной.
    unawaited(_systemVolume.restore());
    super.dispose();
  }

  /// Поднять движок и начать воспроизведение.
  Future<void> _startPlayback() async {
    if (!mounted) return;
    await _player.init();
    if (!mounted) return;
    await _player.play();
    if (!mounted) return;
    // Поток playing у реального движка придёт сам, но панель должна сразу
    // показать «пауза», не дожидаясь подписки.
    setState(() {});
  }

  Future<void> _togglePlay() async {
    await _player.togglePlay();
    if (mounted) setState(() {});
  }

  Future<void> _previous() async {
    await _player.previous();
    if (mounted) setState(() {}); // кнопки читают границы нового трека
  }

  Future<void> _next() async {
    await _player.next();
    if (mounted) setState(() {});
  }

  // ── Громкость ───────────────────────────────────────────────────────────

  void _onVolumeDragStart(DragStartDetails details) {
    _volumeDragDy = 0;
    _volumeDragStart = _systemVolume.level;
    unawaited(_systemVolume.load());
    _cancelOverlayTimer();
  }

  void _onVolumeDragUpdate(DragUpdateDetails details) {
    _volumeDragDy += details.delta.dy;
    final level = mediaLevelFromDrag(
      start: _volumeDragStart,
      dy: _volumeDragDy,
      height: _gestureHeight,
    );
    _showVolumeOverlay(level);
    _systemVolume.request(level);
  }

  void _onVolumeDragEnd() {
    _scheduleOverlayHide();
  }

  void _showVolumeOverlay(double level) {
    _cancelOverlayTimer();
    if (_volumeOverlayShown && _volumeLevel == level) return;
    setState(() {
      _volumeOverlayShown = true;
      _volumeLevel = level;
    });
  }

  void _hideVolumeOverlay() {
    _cancelOverlayTimer();
    if (!_volumeOverlayShown) return;
    setState(() => _volumeOverlayShown = false);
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
        setState(() => _volumeOverlayShown = false);
      },
    );
  }

  void _cancelOverlayTimer() {
    _overlayTimer?.cancel();
    _overlayTimer = null;
  }

  // ── Сборка ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final track = _player.currentTrack;
    return Scaffold(
      backgroundColor: AppAppearance.mediaViewerBackground,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: track == null ? _emptyMessage() : _buildVolumeArea(),
            ),
            if (track != null)
              _AudioPanel(
                key: MediaAudioScreen.panelKey,
                player: _player,
                onPlayPause: _togglePlay,
                onPrevious: _previous,
                onNext: _next,
              ),
          ],
        ),
      ),
    );
  }

  /// Центральная часть: обложка с названием и жест громкости поверх неё.
  /// Панель с полосой и кнопками лежит ниже и своих касаний не отдаёт.
  Widget _buildVolumeArea() {
    return LayoutBuilder(
      builder: (context, constraints) {
        _gestureHeight = constraints.maxHeight;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: _onVolumeDragStart,
          onVerticalDragUpdate: _onVolumeDragUpdate,
          onVerticalDragEnd: (_) => _onVolumeDragEnd(),
          onVerticalDragCancel: _onVolumeDragEnd,
          child: Stack(
            children: [
              Positioned.fill(child: _buildCover()),
              Positioned.fill(
                child: IgnorePointer(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppAppearance.mediaPlayerOverlayMargin,
                      ),
                      child: AnimatedOpacity(
                        key: MediaAudioScreen.volumeOverlayKey,
                        opacity: _volumeOverlayShown ? 1.0 : 0.0,
                        duration: AppAppearance.mediaPlayerPanelFade,
                        child: MediaPlayerLevelOverlay(
                          icon: Icons.volume_up,
                          level: _volumeLevel,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Верхняя строка: «назад» и счётчик «N / M».
  Widget _buildHeader() {
    final index = _player.currentIndex;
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
          const Spacer(),
          if (index >= 0)
            Text(
              '${index + 1} / ${_player.tracks.length}',
              style: TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: AppAppearance.mediaViewerIconIdle,
              ),
            ),
        ],
      ),
    );
  }

  /// Центр экрана: круг со значком ноты вместо обложки и название трека.
  Widget _buildCover() {
    final track = _player.currentTrack;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(
          AppAppearance.mediaAudioCoverPadding,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: AppAppearance.mediaAudioArtworkSize,
              height: AppAppearance.mediaAudioArtworkSize,
              decoration: BoxDecoration(
                color: AppAppearance.mediaPlayerPanelBackground,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppAppearance.mediaPlayerProgressTrack,
                  width: AppAppearance.mediaAudioArtworkBorderWidth,
                ),
              ),
              child: Icon(
                Icons.music_note,
                size: AppAppearance.mediaAudioArtworkIconSize,
                color: AppAppearance.mediaViewerIcon,
              ),
            ),
            const SizedBox(height: AppAppearance.mediaAudioTitleGap),
            Text(
              track?.name ?? '',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppAppearance.titleFontSize,
                color: AppAppearance.mediaViewerText,
              ),
            ),
          ],
        ),
      ),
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
}

// ── Панель ────────────────────────────────────────────────────────────────

/// Нижняя панель аудиоплеера: время, полоса прогресса, кнопки.
///
/// Позиция и длительность приходят стримами и перерисовывают ТОЛЬКО панель:
/// центральную часть с названием на каждый тик позиции пересобирать незачем.
class _AudioPanel extends StatefulWidget {
  const _AudioPanel({
    super.key,
    required this.player,
    required this.onPlayPause,
    required this.onPrevious,
    required this.onNext,
  });

  final MediaPlaybackController player;
  final Future<void> Function() onPlayPause;
  final Future<void> Function() onPrevious;
  final Future<void> Function() onNext;

  @override
  State<_AudioPanel> createState() => _AudioPanelState();
}

class _AudioPanelState extends State<_AudioPanel> {
  /// Доля полосы, которую тянет пользователь; null — показываем позицию
  /// плеера.
  double? _dragFraction;

  /// Очередь показов кадра: seekPreview зовём строго по порядку.
  ///
  /// Иначе быстрый тап по полосе (нажатие и отпускание в одном событии)
  /// обгонял бы самого себя: endSeekPreview сработал бы раньше, чем
  /// seekPreview успел поставить паузу, — и воспроизведение осталось бы
  /// стоять.
  Future<void>? _seekChain;

  /// Перемотка в процессе (у аудио это просто пауза + позиция): отложенное
  /// восстановление делает контроллер.
  void _preview(Duration target) {
    final previous = _seekChain ?? Future<void>.value();
    _seekChain = previous
        .then<void>((_) => widget.player.seekPreview(target))
        .catchError((Object _) {
      // Перемотка не удалась — панель всё равно должна отпустить полосу.
    });
  }

  /// Полосу отпустили: дождаться последней перемотки и восстановить
  /// прежнее состояние (играло — играет, стояло — стоит).
  Future<void> _endSeek() async {
    setState(() => _dragFraction = null);
    final pending = _seekChain;
    _seekChain = null;
    try {
      if (pending != null) await pending;
      await widget.player.endSeekPreview();
    } catch (_) {
      // Перемотка не удалась — панель всё равно должна отпустить полосу.
    }
  }

  Future<void> _togglePlay() async {
    await widget.onPlayPause();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final timeStyle = TextStyle(
      fontSize: AppAppearance.previewFontSize,
      color: AppAppearance.mediaViewerText,
    );
    return Container(
      color: AppAppearance.mediaPlayerPanelBackground,
      padding: const EdgeInsets.all(AppAppearance.mediaPlayerPanelPadding),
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
              final shownPosition = drag == null
                  ? position
                  : mediaPlayerPositionAt(drag, duration);

              void seekStart(double fraction) {
                _dragFraction = fraction;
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
                          key: MediaAudioScreen.progressKey,
                          fraction:
                              drag ?? mediaPlayerFractionOf(position, duration),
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
                  const SizedBox(height: AppAppearance.mediaPlayerPanelRowGap),
                  SizedBox(
                    height: AppAppearance.mediaPlayerPlayTapSize,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        MediaPlayerIconButton(
                          icon: Icons.skip_previous,
                          iconSize: AppAppearance.mediaPlayerNavIconSize,
                          tapSize: AppAppearance.mediaPlayerNavTapSize,
                          tooltip: 'Предыдущий',
                          onPressed: widget.player.hasPrevious
                              ? () => unawaited(widget.onPrevious())
                              : null,
                        ),
                        MediaPlayerIconButton(
                          icon: widget.player.playing
                              ? Icons.pause
                              : Icons.play_arrow,
                          iconSize: AppAppearance.mediaPlayerPlayIconSize,
                          tapSize: AppAppearance.mediaPlayerPlayTapSize,
                          tooltip:
                              widget.player.playing ? 'Пауза' : 'Слушать',
                          onPressed: () => unawaited(_togglePlay()),
                        ),
                        MediaPlayerIconButton(
                          icon: Icons.skip_next,
                          iconSize: AppAppearance.mediaPlayerNavIconSize,
                          tapSize: AppAppearance.mediaPlayerNavTapSize,
                          tooltip: 'Следующий',
                          onPressed: widget.player.hasNext
                              ? () => unawaited(widget.onNext())
                              : null,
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
}
