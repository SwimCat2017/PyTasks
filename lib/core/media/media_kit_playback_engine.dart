// ─────────────────────────────────────────────────────────────────────────
// media_kit_playback_engine.dart — движок воспроизведения на media_kit
//
// Единственное место, где общий контроллер (media_playback_controller.dart)
// встречается с проигрывателем: Player и VideoController создаются здесь,
// наружу торчит только интерфейс MediaPlaybackEngine.
//
// Проигрыватель один на контроллер. Для видео рядом с Player создаётся
// VideoController — он нужен и как видеовыход (`Video(controller: …)` в
// видеоэкране), и как условие появления кадра: без контроллера у mpv нет
// видеовыхода вовсе. Аудиоэкран движок с видео не заводит: лишняя
// видеотекстура на Android стоит памяти.
//
// VideoController инициализируется из post-frame callback, поэтому init()
// явно просит кадр (ensureVisualUpdate) и ждёт готовности с таймаутом
// mediaVideoOutputTimeoutMs: если кадров приложения нет (окно скрыто),
// ждать вечно нельзя. Не дождались — дальше работает звук и управление,
// кадра не будет.
//
// Громкость media_kit держит в процентах (0..100), контроллер — в долях
// (0..1). Перевод — здесь, чтобы остальной код знал только 0..1.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';
import 'dart:typed_data' show Uint8List;

import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:media_kit/media_kit.dart' show Media, Player, PlayerConfiguration;
import 'package:media_kit_video/media_kit_video.dart' show VideoController;

import '../config.dart' show mediaFrameThumbTimeoutMs, mediaVideoOutputTimeoutMs;
import 'media_playback_controller.dart';

/// Движок на media_kit. [video] — создавать ли видеовыход (видеоэкран);
/// аудиоэкран передаёт false.
class MediaKitPlaybackEngine implements MediaPlaybackEngine {
  MediaKitPlaybackEngine({required bool video}) : _video = video {
    _player = Player(
      configuration: const PlayerConfiguration(title: 'PyTasks'),
    );
    if (video) _videoController = VideoController(_player);
  }

  /// Нужен ли видеовыход (создаётся сразу в конструкторе).
  final bool _video;

  late final Player _player;

  /// Видеовыход; null у аудио.
  VideoController? _videoController;

  /// Инициализация видеовыхода уже прошла (или не нужна).
  bool _videoReady = false;

  bool _disposed = false;

  /// Контроллер видеовыхода — для `Video(...)` в видеоэкране. null у аудио
  /// и после dispose.
  VideoController? get videoController => _videoController;

  // ── Стримы и состояние ──────────────────────────────────────────────────

  @override
  Stream<Duration> get positionStream => _player.stream.position;

  @override
  Stream<Duration> get durationStream => _player.stream.duration;

  @override
  Stream<bool> get playingStream => _player.stream.playing;

  @override
  Stream<bool> get completedStream => _player.stream.completed;

  @override
  Duration get position => _player.state.position;

  @override
  Duration get duration => _player.state.duration;

  @override
  bool get playing => _player.state.playing;

  // ── Управление ──────────────────────────────────────────────────────────

  @override
  Future<void> init() async {
    if (_disposed || !_video) return;
    if (_videoReady) return;
    _videoReady = true;
    final controller = _videoController;
    if (controller == null) return;
    try {
      // Инициализация контроллера стартует из post-frame callback: без
      // кадров приложения она не начнётся, а ждать готовности нужно уже
      // сейчас. Просим кадр явно.
      WidgetsBinding.instance.ensureVisualUpdate();
      await controller.platform.future
          .timeout(const Duration(milliseconds: mediaVideoOutputTimeoutMs));
    } catch (_) {
      // Видеовыхода нет (нет libmpv / платформа без текстуры / init не
      // вызвали). Звук и управление при этом работают — просто без кадра.
    }
  }

  @override
  Future<void> open(String absPath, {required bool play}) async {
    if (_disposed || absPath.isEmpty) return;
    await _player.open(Media(absPath), play: play);
  }

  @override
  Future<void> play() async {
    if (_disposed) return;
    await _player.play();
  }

  @override
  Future<void> pause() async {
    if (_disposed) return;
    await _player.pause();
  }

  @override
  Future<void> seek(Duration position) async {
    if (_disposed) return;
    await _player.seek(position);
  }

  @override
  Future<void> setVolume(double volume) async {
    if (_disposed) return;
    await _player.setVolume(
      (_normalizeVolume(volume) * _volumePercentScale).roundToDouble(),
    );
  }

  /// Кадр текущей позиции в JPEG — обложка видео по кнопке плеера
  /// (media_video_screen.dart, media_custom_previews.dart). null — кадр не
  /// снялся (видеовыхода нет) — обложка остаётся прежней.
  ///
  /// Не часть MediaPlaybackEngine: снимать кадр умеет только видеовыход
  /// media_kit, аудиоэкран и фейки движка в тестах этого не делают.
  Future<Uint8List?> screenshotJpeg() async {
    if (_disposed || !_video) return null;
    // Сразу после перемотки видеовыход ещё не отрисовал кадр, и screenshot
    // отвечает null (то же поведение, что у генерации обложки). Ждём кадр
    // не бесконечно: бюджет — как у кадра-обложки.
    final deadline = DateTime.now()
        .add(const Duration(milliseconds: mediaFrameThumbTimeoutMs));
    while (DateTime.now().isBefore(deadline)) {
      if (_disposed) return null;
      try {
        final bytes = await _player.screenshot(format: 'image/jpeg');
        if (bytes != null && bytes.isNotEmpty) return bytes;
      } catch (_) {
        // Кадра ещё нет — обычное дело на первых попытках.
      }
      await Future<void>.delayed(_screenshotRetry);
    }
    return null;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _videoController = null;
    try {
      await _player.dispose();
    } catch (_) {
      // Платформа уже могла освободить проигрыватель.
    }
  }

  // ── Внутреннее ──────────────────────────────────────────────────────────

  /// Пауза между попытками снять кадр: видеовыход отдаёт его не мгновенно.
  static const Duration _screenshotRetry = Duration(milliseconds: 80);

  /// media_kit считает громкость в процентах: 0..100.
  static const double _volumePercentScale = 100;

  /// Всё, что пришло из UI или из media_kit, — в 0..1. NaN — тишина:
  /// «непонятное» значение не должно попасть в плеер.
  static double _normalizeVolume(double value) {
    if (value.isNaN) return 0;
    if (value <= 0) return 0;
    if (value >= 1) return 1;
    return value;
  }
}
