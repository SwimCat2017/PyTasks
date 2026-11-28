// ─────────────────────────────────────────────────────────────────────────
// media_playback_controller_test.dart — общий контроллер плеера
//
// Проверяем чистую логику: переключение трека (границы, состояние, громкость),
// восстановление воспроизведения после показа кадра при перемотке и
// схлопывание перемотки до последней цели (без очереди).
//
// Движок подменён фейком — media_kit не поднимаем: на тестовом хосте нет
// ни mpv, ни плагинов, а поведение контроллера от платформы не зависит.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/media/media_playback_controller.dart';
import 'package:py_tasks2/core/media/media_thumb_source.dart'
    show MediaThumbSpec;
import 'package:py_tasks2/core/media/media_types.dart' show MediaKind;

/// Движок-заглушка: помнит, что у него просили, и отдаёт состояние,
/// которое задаёт тест.
class _FakeEngine implements MediaPlaybackEngine {
  final StreamController<Duration> _positions =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> _durations =
      StreamController<Duration>.broadcast();
  final StreamController<bool> _playings = StreamController<bool>.broadcast();
  final StreamController<bool> _completeds = StreamController<bool>.broadcast();

  /// Открытые файлы и с каким play просили открыть.
  final List<String> opens = <String>[];
  final List<bool> openPlays = <bool>[];

  /// Перемотки (позиция каждого seek).
  final List<Duration> seeks = <Duration>[];

  /// Задержка следующего seek (для проверки «последняя цель побеждает»).
  Completer<void>? seekGate;

  /// Установленные громкости.
  final List<double> volumes = <double>[];

  int inits = 0;
  int plays = 0;
  int pauses = 0;
  int disposes = 0;

  Duration positionValue = Duration.zero;
  Duration durationValue = Duration.zero;
  bool playingValue = false;

  /// Движок «теряет» громкость при open (как будто новая сессия mpv) —
  /// контроллер обязан вернуть свою.
  bool resetVolumeOnOpen = false;

  @override
  Future<void> init() async {
    inits++;
  }

  @override
  Future<void> open(String absPath, {required bool play}) async {
    opens.add(absPath);
    openPlays.add(play);
    if (resetVolumeOnOpen) volumes.clear();
    playingValue = play;
  }

  @override
  Future<void> play() async {
    plays++;
    playingValue = true;
  }

  @override
  Future<void> pause() async {
    pauses++;
    playingValue = false;
  }

  @override
  Future<void> seek(Duration position) async {
    seeks.add(position);
    positionValue = position;
    final gate = seekGate;
    if (gate != null) {
      seekGate = null;
      await gate.future;
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    volumes.add(volume);
  }

  @override
  Future<void> dispose() async {
    disposes++;
    await _positions.close();
    await _durations.close();
    await _playings.close();
    await _completeds.close();
  }

  @override
  Stream<Duration> get positionStream => _positions.stream;

  @override
  Stream<Duration> get durationStream => _durations.stream;

  @override
  Stream<bool> get playingStream => _playings.stream;

  @override
  Stream<bool> get completedStream => _completeds.stream;

  @override
  Duration get position => positionValue;

  @override
  Duration get duration => durationValue;

  @override
  bool get playing => playingValue;

  /// Прислать позицию «из плеера» (проверка проброса стрима).
  void emitPosition(Duration value) => _positions.add(value);

  /// Прислать «дошло до конца».
  void emitCompleted() => _completeds.add(true);
}

MediaTrack _track(int i, {MediaKind kind = MediaKind.video}) =>
    MediaTrack(absPath: '/v/$i.mp4', name: '$i.mp4', kind: kind);

/// Плейлист из [count] треков.
List<MediaTrack> _tracks(int count) =>
    List<MediaTrack>.generate(count, _track);

void main() {
  // ── Трек ────────────────────────────────────────────────────────────────

  group('MediaTrack.fromSpec', () {
    test('имя и тип — из spec, путь — снаружи', () {
      const spec = MediaThumbSpec(
        alias: 'a',
        relPath: 'sub/clip.mp4',
        kind: MediaKind.video,
        name: 'clip.mp4',
        size: 10,
        mtimeMs: 1000,
      );
      final track = MediaTrack.fromSpec(spec, absPath: '/abs/sub/clip.mp4');
      expect(track.absPath, '/abs/sub/clip.mp4');
      expect(track.name, 'clip.mp4');
      expect(track.kind, MediaKind.video);
    });
  });

  // ── Запуск ──────────────────────────────────────────────────────────────

  group('init', () {
    test('открывает первый трек на паузе и ставит громкость', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(3));

      await c.init();

      expect(engine.inits, 1);
      expect(engine.opens, ['/v/0.mp4']);
      expect(engine.openPlays, [false]);
      expect(c.currentIndex, 0);
      expect(c.currentTrack?.name, '0.mp4');
      expect(c.playing, isFalse);
      expect(engine.volumes.last, 1.0);
    });

    test('повторный init не переоткрывает трек', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(2));

      await c.init();
      await c.init();

      expect(engine.inits, 1);
      expect(engine.opens, ['/v/0.mp4']);
    });

    test('initialIndex вне границ прижимается', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(
        engine: engine,
        tracks: _tracks(3),
        initialIndex: 99,
      );

      await c.init();

      expect(c.currentIndex, 2);
      expect(engine.opens, ['/v/2.mp4']);
    });

    test('пустой плейлист: init, play и переключение ничего не делают', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine);

      await c.init();
      await c.play();
      await c.next();
      await c.previous();

      expect(c.currentTrack, isNull);
      expect(c.currentIndex, -1);
      expect(c.hasNext, isFalse);
      expect(c.hasPrevious, isFalse);
      expect(engine.opens, isEmpty);
      expect(engine.plays, 0);
    });
  });

  // ── Переключение трека ──────────────────────────────────────────────────

  group('переключение трека', () {
    test('next открывает следующий трек', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(3));
      await c.init();

      await c.next();

      expect(c.currentIndex, 1);
      expect(engine.opens, ['/v/0.mp4', '/v/1.mp4']);
      expect(c.currentTrack?.name, '1.mp4');
    });

    test('previous возвращает назад', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(
        engine: engine,
        tracks: _tracks(3),
        initialIndex: 2,
      );
      await c.init();

      await c.previous();

      expect(c.currentIndex, 1);
      expect(engine.opens.last, '/v/1.mp4');
    });

    test('играли — новый трек играет; стояли — стоит на паузе', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(3));
      await c.init();

      await c.next();
      expect(engine.openPlays, [false, false]);

      await c.play();
      await c.next();
      expect(engine.openPlays, [false, false, true]);
      expect(c.playing, isTrue);
    });

    test('границы: за края списка не выходим', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(
        engine: engine,
        tracks: _tracks(2),
        initialIndex: 1,
      );
      await c.init();

      expect(c.hasNext, isFalse, reason: 'в конце списка');
      expect(c.hasPrevious, isTrue);
      final opensBefore = engine.opens.length;

      await c.next();

      expect(engine.opens.length, opensBefore);
      expect(c.currentIndex, 1);

      await c.previous();
      expect(c.hasPrevious, isFalse);
      await c.previous();
      expect(c.currentIndex, 0);
      expect(engine.opens.last, '/v/0.mp4');
    });

    test('громкость переносится на новый трек', () async {
      final engine = _FakeEngine()..resetVolumeOnOpen = true;
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(2));
      await c.init();

      await c.setVolume(0.3);
      await c.next();

      expect(c.volume, 0.3);
      expect(engine.volumes.last, 0.3);
    });

    test('переключение во время показа кадра: новый трек играет, '
        'восстановление после перемотки не срабатывает', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(2));
      await c.init();
      await c.play();
      await c.seekPreview(const Duration(seconds: 5));
      expect(c.isPreviewing, isTrue);

      await c.next();

      expect(engine.openPlays.last, isTrue);
      expect(c.isPreviewing, isFalse);
      final playsBefore = engine.plays;

      await c.endSeekPreview();

      expect(engine.plays, playsBefore);
      expect(c.playing, isTrue);
    });
  });

  // ── Показ кадра при перемотке ───────────────────────────────────────────

  group('seekPreview', () {
    test('играло — после отпускания продолжает играть', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();
      await c.play();

      await c.seekPreview(const Duration(seconds: 10));

      expect(engine.pauses, 1);
      expect(engine.seeks.last, const Duration(seconds: 10));
      expect(c.playing, isFalse);
      expect(c.isPreviewing, isTrue);

      await c.endSeekPreview();

      expect(engine.plays, 2, reason: 'старт + восстановление');
      expect(c.playing, isTrue);
      expect(c.isPreviewing, isFalse);
      expect(c.position, const Duration(seconds: 10));
    });

    test('стояло — после отпускания остаётся на паузе', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();
      final playsBefore = engine.plays;

      await c.seekPreview(const Duration(seconds: 4));
      await c.endSeekPreview();

      expect(engine.plays, playsBefore);
      expect(c.playing, isFalse);
      expect(c.position, const Duration(seconds: 4));
    });

    test('повторные seekPreview во время перетаскивания сохраняют '
        'исходное состояние', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();
      await c.play();

      await c.seekPreview(const Duration(seconds: 3));
      await c.seekPreview(const Duration(seconds: 5));
      await c.seekPreview(const Duration(seconds: 7));
      await c.endSeekPreview();

      expect(engine.plays, 2, reason: 'старт + одно восстановление');
      expect(c.playing, isTrue);
      expect(c.position, const Duration(seconds: 7));
    });

    test('пока идёт seek, применяется только последняя цель: промежуточные '
        'не встают в очередь', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();
      await c.play();

      final gate = Completer<void>();
      engine.seekGate = gate;
      final first = c.seekPreview(const Duration(seconds: 1));
      await Future<void>.delayed(Duration.zero);
      expect(engine.seeks, [const Duration(seconds: 1)]);

      final second = c.seekPreview(const Duration(seconds: 2));
      final third = c.seekPreview(const Duration(seconds: 3));
      await Future<void>.delayed(Duration.zero);
      expect(
        engine.seeks,
        [const Duration(seconds: 1)],
        reason: 'второй seek не идёт параллельно первому',
      );

      gate.complete();
      await Future.wait<void>([first, second, third]);

      expect(
        engine.seeks,
        [const Duration(seconds: 1), const Duration(seconds: 3)],
        reason: '2 с перекрыта последней целью',
      );
      expect(c.position, const Duration(seconds: 3));

      await c.endSeekPreview();
      expect(c.playing, isTrue);
    });

    test('endSeekPreview не возобновляет, пока последняя перемотка не '
        'применилась', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();
      await c.play();

      final gate = Completer<void>();
      engine.seekGate = gate;
      unawaited(c.seekPreview(const Duration(seconds: 4)));
      await Future<void>.delayed(Duration.zero);

      final ended = c.endSeekPreview();
      await Future<void>.delayed(Duration.zero);
      expect(c.playing, isFalse);
      expect(engine.plays, 1, reason: 'только старт');

      gate.complete();
      await ended;

      expect(c.playing, isTrue);
      expect(engine.plays, 2, reason: 'старт + восстановление');
      expect(c.position, const Duration(seconds: 4));
    });

    test('пауза во время показа кадра отменяет восстановление', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();
      await c.play();
      await c.seekPreview(const Duration(seconds: 3));

      await c.pause();
      final playsBefore = engine.plays;
      await c.endSeekPreview();

      expect(engine.plays, playsBefore);
      expect(c.playing, isFalse);
      expect(c.isPreviewing, isFalse);
    });

    test('play во время показа кадра начинает воспроизведение', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();
      await c.seekPreview(const Duration(seconds: 3));
      expect(c.isPreviewing, isTrue);

      await c.play();
      final playsAfterPlay = engine.plays;
      await c.endSeekPreview();

      expect(c.playing, isTrue);
      expect(c.isPreviewing, isFalse);
      expect(engine.plays, playsAfterPlay, reason: 'повторно играть не просим');
    });

    test('цель прижимается к границам файла', () async {
      final engine = _FakeEngine()..durationValue = const Duration(seconds: 60);
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();

      await c.seekPreview(const Duration(seconds: 100));
      expect(engine.seeks.last, const Duration(seconds: 60));

      await c.seekPreview(const Duration(seconds: -5));
      expect(engine.seeks.last, Duration.zero);
    });

    test('длительность неизвестна — прижимаем только снизу', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();

      await c.seekPreview(const Duration(seconds: 42));

      expect(engine.seeks.last, const Duration(seconds: 42));
    });

    test('обычный seek во время показа кадра паузу не снимает', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();
      await c.play();
      await c.seekPreview(const Duration(seconds: 2));

      await c.seek(const Duration(seconds: 20));

      expect(c.playing, isFalse);
      expect(c.isPreviewing, isTrue);
      expect(engine.seeks.last, const Duration(seconds: 20));
    });
  });

  // ── Громкость ───────────────────────────────────────────────────────────

  group('setVolume', () {
    test('значение уходит в движок и запоминается', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();

      await c.setVolume(0.4);

      expect(c.volume, 0.4);
      expect(engine.volumes.last, 0.4);
    });

    test('вне диапазона прижимается, NaN игнорируется', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();
      await c.setVolume(0.5);

      await c.setVolume(1.7);
      expect(c.volume, 1.0);

      await c.setVolume(-2);
      expect(c.volume, 0.0);

      await c.setVolume(double.nan);
      expect(c.volume, 0.0);
    });
  });

  // ── Состояние и стримы ──────────────────────────────────────────────────

  group('состояние и стримы', () {
    test('позиция, длительность и «играет» читаются из движка', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();
      engine.positionValue = const Duration(seconds: 3);
      engine.durationValue = const Duration(minutes: 2);
      engine.playingValue = true;

      expect(c.position, const Duration(seconds: 3));
      expect(c.duration, const Duration(minutes: 2));
      expect(c.playing, isTrue);
    });

    test('стримы позиции и завершения пробрасываются', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();

      final positions = <Duration>[];
      final completed = <bool>[];
      final p = c.positionStream.listen(positions.add);
      final d = c.completedStream.listen(completed.add);
      engine.emitPosition(const Duration(seconds: 12));
      engine.emitCompleted();
      await Future<void>.delayed(Duration.zero);
      await p.cancel();
      await d.cancel();

      expect(positions, [const Duration(seconds: 12)]);
      expect(completed, [true]);
    });
  });

  // ── Освобождение ────────────────────────────────────────────────────────

  group('dispose', () {
    test('освобождает движок ровно один раз', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(1));
      await c.init();

      await c.dispose();
      await c.dispose();

      expect(engine.disposes, 1);
    });

    test('после dispose плеер не дёргается', () async {
      final engine = _FakeEngine();
      final c = MediaPlaybackController(engine: engine, tracks: _tracks(2));
      await c.init();
      final opensBefore = engine.opens.length;
      final playsBefore = engine.plays;

      await c.dispose();
      await c.play();
      await c.next();
      await c.seekPreview(const Duration(seconds: 5));
      await c.setVolume(0.2);

      expect(engine.opens.length, opensBefore);
      expect(engine.plays, playsBefore);
      expect(engine.seeks, isEmpty);
    });
  });
}
