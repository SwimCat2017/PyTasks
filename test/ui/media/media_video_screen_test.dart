// ─────────────────────────────────────────────────────────────────────────
// media_video_screen_test.dart — видеоплеер (этапы 3–4 плана медиа)
//
// Покрываем:
//   • формат времени «мм:сс»;
//   • плейлист: только видео текущего набора, стартовый индекс;
//   • экран открывается на нужном видео и начинает играть;
//   • пуск/пауза и переключение трека (границы списка);
//   • тап по экрану скрывает/показывает панель, автоскрытие через N секунд;
//   • перемотка полосой: пауза + показ кадра, восстановление состояния;
//   • кнопка «на весь экран» переключает режим и возвращает его при выходе;
//   • режим запуска (настройка): «на весь экран» включается сразу при
//     открытии, «в окне» — не включается;
//   • жесты по кадру (этап 4): свайп-перемотка, СИСТЕМНАЯ громкость справа
//     (с возвратом при выходе), яркость слева, двойной тап ±шаг, оверлеи;
//   • панель без плашки: значки и время с тенью.
//
// Движок подменён фейком, область видео — пустой заглушкой, яркость и
// системная громкость — фейками: media_kit поднимает нативный mpv, а
// screen_brightness/volume_controller — плагины. Поведение экрана от
// платформы не зависит.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';
import 'dart:io' show Directory;
import 'dart:typed_data' show Uint8List;

import 'package:flutter/gestures.dart' show kDoubleTapMinTime, kDoubleTapTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/config.dart'
    show
        mediaControlsHideSeconds,
        mediaDoubleTapSeekSeconds,
        mediaGestureOverlayHideMs;
import 'package:py_tasks2/core/media/media_cache.dart' show MediaCache;
import 'package:py_tasks2/core/media/media_custom_previews.dart'
    show MediaCustomPreviews;
import 'package:py_tasks2/core/media/media_playback_controller.dart'
    show MediaPlaybackEngine;
import 'package:py_tasks2/core/media/media_screen_brightness.dart'
    show MediaScreenBrightness;
import 'package:py_tasks2/core/media/media_system_volume.dart'
    show MediaSystemVolume;
import 'package:py_tasks2/core/media/media_thumb_source.dart' show MediaThumbSpec;
import 'package:py_tasks2/core/media/media_types.dart' show MediaKind;
import 'package:py_tasks2/core/media/media_video_start.dart'
    show MediaVideoStartMode;
import 'package:py_tasks2/ui/appearance.dart' show AppAppearance;
import 'package:py_tasks2/ui/media/media_video_screen.dart';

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

  /// Выставленные громкости (0..1).
  final List<double> volumes = <double>[];

  int plays = 0;
  int pauses = 0;

  Duration positionValue = Duration.zero;
  Duration durationValue = Duration.zero;
  bool playingValue = false;

  @override
  Future<void> init() async {}

  @override
  Future<void> open(String absPath, {required bool play}) async {
    opens.add(absPath);
    openPlays.add(play);
    playingValue = play;
  }

  @override
  Future<void> play() async {
    plays++;
    playingValue = true;
    // Как настоящий движок: экран узнаёт о пуске из потока и перестраивается
    // (от этого зависит, например, видимость кнопки «превью из кадра»).
    _playings.add(true);
  }

  @override
  Future<void> pause() async {
    pauses++;
    playingValue = false;
    _playings.add(false);
  }

  @override
  Future<void> seek(Duration position) async {
    seeks.add(position);
    positionValue = position;
  }

  @override
  Future<void> setVolume(double volume) async {
    volumes.add(volume);
  }

  @override
  Future<void> dispose() async {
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

  /// Кадр для обложки, который отдаст снимок (null — не снялся).
  Uint8List? shot;

  /// Сколько раз просили кадр.
  int shots = 0;
}

/// Фейк хранилища обложек: «сохраняет» в память, диск не трогает.
class _FakePreviews extends MediaCustomPreviews {
  /// Что «поставили»: абсолютный путь → байты кадра.
  final Map<String, Uint8List> saved = <String, Uint8List>{};

  @override
  Future<bool> saveFor(String absPath, Uint8List jpeg) async {
    saved[absPath] = jpeg;
    return true;
  }
}

/// Фейк кэша тумбнейлов: помнит, под каким файлом сносили кадр.
class _FakeCache extends MediaCache {
  _FakeCache() : super(root: Directory('.'));

  /// Файлы, у которых сносили тумбнейлы («алиас/путь»).
  final List<String> invalidated = <String>[];

  @override
  Future<int> invalidate({
    required String alias,
    required String relPath,
    required int size,
    required int mtimeMs,
    required MediaKind kind,
  }) async {
    invalidated.add('$alias/$relPath');
    return 1;
  }
}

/// Фейк яркости экрана: помнит выставленные значения и возвраты.
class _FakeBrightness implements MediaScreenBrightness {
  _FakeBrightness({this.initial = 1.0});

  /// Значение, которое вернёт current().
  final double initial;

  /// Что просили выставить.
  final List<double> sets = <double>[];

  /// Сколько раз возвращали системную яркость.
  int resets = 0;

  @override
  Future<double> current() async => initial;

  @override
  Future<void> set(double level) async {
    sets.add(level);
  }

  @override
  Future<void> reset() async {
    resets++;
  }
}

/// Фейк системной громкости: помнит уровни и возврат при выходе.
class _FakeVolume implements MediaSystemVolume {
  _FakeVolume({this.initial = 1.0});

  /// Значение, которое вернёт current().
  final double initial;

  /// Что просили выставить (жест и возврат — в одном списке).
  final List<double> sets = <double>[];

  @override
  Future<double> current() async => initial;

  @override
  Future<void> set(double level) async {
    sets.add(level);
  }
}

MediaThumbSpec _spec(String name, MediaKind kind) => MediaThumbSpec(
      alias: 'a',
      relPath: name,
      kind: kind,
      name: name,
      size: 10,
      mtimeMs: 1,
    );

MediaThumbSpec _video(String name) => _spec(name, MediaKind.video);

/// Собрать экран с фейковым движком и заглушкой вместо нативной текстуры.
MediaVideoScreen _screen({
  required List<MediaThumbSpec> specs,
  required _FakeEngine engine,
  int initialIndex = 0,
  MediaVideoFullscreenToggle? onToggleFullscreen,
  MediaVideoStartMode startMode = MediaVideoStartMode.byDefault,
  MediaScreenBrightness? brightness,
  MediaSystemVolume? volume,
  MediaCache? cache,
  MediaCustomPreviews? customPreviews,
}) {
  return MediaVideoScreen(
    specs: specs,
    initialIndex: initialIndex,
    pathFor: (spec) => '/root/${spec.relPath}',
    engineFactory: () => engine,
    videoViewBuilder: (_) => const SizedBox.expand(),
    onToggleFullscreen: onToggleFullscreen,
    startMode: startMode,
    // Без явного фейка плагин яркости в тестах не поднять.
    brightness: brightness ?? _FakeBrightness(),
    // И плагин системной громкости тоже.
    systemVolume: volume ?? _FakeVolume(),
    cache: cache,
    customPreviews: customPreviews,
    // Снимок кадра: mpv в тестах не поднимают, кадр отдаёт фейк движка.
    screenshot: () async {
      engine.shots++;
      return engine.shot;
    },
  );
}

/// Показать экран и дать отработать post-frame автозапуску.
Future<void> _pump(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(MaterialApp(home: screen));
  // Кадр → post-frame callback автозапуска → микрозадачи init/play →
  // кадр с уже играющим видео.
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

/// Закрыть экран: освобождает контроллер и снимает таймеры. Так каждый
/// тест заканчивается без «висящих» таймеров автоскрытия и окна двойного
/// тапа.
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  // Микрозадачи возврата яркости после dispose.
  await tester.pump();
  // Таймер окна двойного тапа от последних касаний распознаватель не
  // отменяет при dispose — даём ему истечь, иначе тест падает на
  // «A Timer is still pending».
  await tester.pump(kDoubleTapMinTime + const Duration(milliseconds: 10));
}

double _panelOpacity(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(find.byKey(MediaVideoScreen.controlsKey))
    .opacity;

double _overlayOpacity(WidgetTester tester, Key key) =>
    tester.widget<AnimatedOpacity>(find.byKey(key)).opacity;

/// Одиночный тап по кадру: обработчик ждёт, не придёт ли второй тап, —
/// без паузы окна двойного тапа панель не успела бы переключиться.
Future<void> _tapScreen(WidgetTester tester, Offset position) async {
  await tester.tapAt(position);
  await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
}

/// Двойной тап по кадру: два нажатия в пределах окна (пауза — внутри
/// kDoubleTapMinTime..kDoubleTapTimeout).
Future<void> _doubleTapScreen(WidgetTester tester, Offset position) async {
  await tester.tapAt(position);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tapAt(position);
  await tester.pump();
  await tester.pump();
}

/// Начать свайп: первый шаг перешагивает порог жеста (ось после него уже
/// известна), второй — само движение.
Future<TestGesture> _swipe(
  WidgetTester tester,
  Offset start, {
  required Offset delta,
}) async {
  final gesture = await tester.startGesture(start);
  await tester.pump();
  // Порог перешагиваем вдоль той же оси, куда пойдёт свайп.
  final horizontal = delta.dx.abs() >= delta.dy.abs();
  final slopStep = horizontal
      ? Offset(delta.dx.sign * 46, 0)
      : Offset(0, delta.dy.sign * 46);
  await gesture.moveBy(slopStep);
  await tester.pump();
  await gesture.moveBy(delta);
  await tester.pump();
  return gesture;
}

void main() {
  group('время', () {
    test('«мм:сс» с точностью до секунд', () {
      expect(mediaPlayerTimeLabel(Duration.zero), '00:00');
      expect(mediaPlayerTimeLabel(const Duration(seconds: 5)), '00:05');
      expect(
        mediaPlayerTimeLabel(const Duration(minutes: 1, seconds: 7)),
        '01:07',
      );
      expect(
        mediaPlayerTimeLabel(const Duration(minutes: 90)),
        '90:00',
      );
      expect(
        mediaPlayerTimeLabel(const Duration(milliseconds: -500)),
        '00:00',
      );
    });
  });

  group('плейлист', () {
    test('только видео, стартовый индекс — в отфильтрованном списке', () {
      final specs = [
        _spec('a.png', MediaKind.image),
        _video('b.mp4'),
        _spec('c.mp3', MediaKind.audio),
        _video('d.mp4'),
      ];
      final playlist = mediaVideoPlaylist(
        specs: specs,
        initialIndex: 3,
        pathFor: (spec) => '/root/${spec.relPath}',
      );
      expect(playlist.tracks.map((track) => track.name), ['b.mp4', 'd.mp4']);
      expect(playlist.start, 1);
      expect(playlist.tracks.first.absPath, '/root/b.mp4');
    });

    test('открыли не видео — старт с первого видео набора', () {
      final specs = [
        _spec('a.png', MediaKind.image),
        _video('b.mp4'),
      ];
      final playlist = mediaVideoPlaylist(
        specs: specs,
        initialIndex: 0,
        pathFor: (spec) => '/root/${spec.relPath}',
      );
      expect(playlist.start, 0);
      expect(playlist.tracks.length, 1);
    });
  });

  late _FakeEngine engine;

  setUp(() {
    engine = _FakeEngine();
    engine.durationValue = const Duration(minutes: 1);
  });

  testWidgets('открывается на нужном видео и начинает играть', (tester) async {
    await _pump(
      tester,
      _screen(
        specs: [
          _spec('a.png', MediaKind.image),
          _video('b.mp4'),
          _spec('c.mp3', MediaKind.audio),
          _video('d.mp4'),
        ],
        initialIndex: 1,
        engine: engine,
      ),
    );

    expect(engine.opens, ['/root/b.mp4']);
    expect(engine.openPlays, [false]); // первый кадр — без звука
    expect(engine.playingValue, isTrue); // автозапуск
    expect(find.byIcon(Icons.pause), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget); // текущее время
    expect(find.text('01:00'), findsOneWidget); // длительность
    await _close(tester);
  });

  testWidgets('пуск/пауза переключают воспроизведение', (tester) async {
    await _pump(
      tester,
      _screen(specs: [_video('a.mp4')], engine: engine),
    );
    expect(engine.playingValue, isTrue);

    await tester.tap(find.byTooltip('Пауза'));
    await tester.pump();
    expect(engine.playingValue, isFalse);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);

    await tester.tap(find.byTooltip('Смотреть'));
    await tester.pump();
    expect(engine.playingValue, isTrue);
    await _close(tester);
  });

  testWidgets('пред./след. идут по видео набора и не выходят за края',
      (tester) async {
    await _pump(
      tester,
      _screen(
        specs: [
          _video('a.mp4'),
          _spec('b.png', MediaKind.image),
          _video('c.mp4'),
          _video('d.mp4'),
        ],
        engine: engine,
      ),
    );

    // В начале списка «предыдущий» недоступен.
    var previous = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.skip_previous),
    );
    expect(previous.onPressed, isNull);

    await tester.tap(find.widgetWithIcon(IconButton, Icons.skip_next));
    await tester.pump();
    expect(engine.opens.last, '/root/c.mp4');

    await tester.tap(find.widgetWithIcon(IconButton, Icons.skip_next));
    await tester.pump();
    expect(engine.opens.last, '/root/d.mp4');
    // В конце списка «следующий» недоступен.
    final next = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.skip_next),
    );
    expect(next.onPressed, isNull);

    await tester.tap(find.widgetWithIcon(IconButton, Icons.skip_previous));
    await tester.pump();
    expect(engine.opens.last, '/root/c.mp4');
    previous = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.skip_previous),
    );
    expect(previous.onPressed, isNotNull);
    await _close(tester);
  });

  testWidgets('тап по экрану скрывает и показывает панель', (tester) async {
    await _pump(
      tester,
      _screen(specs: [_video('a.mp4')], engine: engine),
    );
    expect(_panelOpacity(tester), 1.0);

    await _tapScreen(tester, const Offset(400, 200));
    expect(_panelOpacity(tester), 0.0);

    await _tapScreen(tester, const Offset(400, 200));
    expect(_panelOpacity(tester), 1.0);
    await _close(tester);
  });

  testWidgets('панель гаснет сама после начала воспроизведения',
      (tester) async {
    await _pump(
      tester,
      _screen(specs: [_video('a.mp4')], engine: engine),
    );
    expect(_panelOpacity(tester), 1.0);

    await tester.pump(const Duration(seconds: mediaControlsHideSeconds));
    await tester.pumpAndSettle();
    expect(_panelOpacity(tester), 0.0);
    await _close(tester);
  });

  testWidgets('перемотка: пауза и показ кадра, после — снова играет',
      (tester) async {
    await _pump(
      tester,
      _screen(specs: [_video('a.mp4')], engine: engine),
    );
    expect(engine.playingValue, isTrue);

    final bar = find.byKey(MediaVideoScreen.progressKey);
    final rect = tester.getRect(bar);
    final gesture = await tester.startGesture(
      rect.centerLeft +
          const Offset(AppAppearance.mediaPlayerProgressThumbRadius, 0),
    );
    await tester.pump(const Duration(milliseconds: 120));
    await gesture.moveBy(const Offset(200, 0));
    await tester.pump();

    expect(engine.pauses, greaterThanOrEqualTo(1));
    expect(engine.playingValue, isFalse);
    expect(engine.seeks, isNotEmpty);

    await gesture.up();
    await tester.pump();
    await tester.pump();
    // Играло до перемотки — продолжает играть.
    expect(engine.playingValue, isTrue);
    await _close(tester);
  });

  testWidgets('клик по полосе перематывает и возвращает воспроизведение',
      (tester) async {
    await _pump(
      tester,
      _screen(specs: [_video('a.mp4')], engine: engine),
    );
    expect(engine.playingValue, isTrue);

    final bar = find.byKey(MediaVideoScreen.progressKey);
    final rect = tester.getRect(bar);
    await tester.tapAt(rect.center);
    // Нажатие и отпускание в одном событии: восстановление обязано
    // случиться ПОСЛЕ показа кадра, иначе видео осталось бы стоять.
    await tester.pump();
    await tester.pump();

    expect(engine.seeks, isNotEmpty);
    expect(engine.seeks.last.inSeconds, closeTo(30, 2)); // середина минуты
    expect(engine.playingValue, isTrue);
    await _close(tester);
  });

  testWidgets('перемотка стоящего видео оставляет его на паузе',
      (tester) async {
    await _pump(
      tester,
      _screen(specs: [_video('a.mp4')], engine: engine),
    );
    await tester.tap(find.byTooltip('Пауза'));
    await tester.pump();
    expect(engine.playingValue, isFalse);
    final playsBefore = engine.plays;

    final bar = find.byKey(MediaVideoScreen.progressKey);
    final rect = tester.getRect(bar);
    final gesture = await tester.startGesture(
      rect.centerLeft +
          const Offset(AppAppearance.mediaPlayerProgressThumbRadius, 0),
    );
    await tester.pump(const Duration(milliseconds: 120));
    await gesture.moveBy(const Offset(200, 0));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(engine.playingValue, isFalse);
    expect(engine.plays, playsBefore); // возобновления не было
    await _close(tester);
  });

  testWidgets('кнопка «на весь экран» и возврат режима при выходе',
      (tester) async {
    final toggles = <bool>[];
    await _pump(
      tester,
      _screen(
        specs: [_video('a.mp4')],
        engine: engine,
        onToggleFullscreen: (value) async {
          toggles.add(value);
        },
      ),
    );
    expect(find.byIcon(Icons.fullscreen), findsOneWidget);

    await tester.tap(find.byTooltip('На весь экран'));
    await tester.pump();
    expect(toggles, [true]);
    expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);

    await _close(tester);
    expect(toggles, [true, false]); // уход с экрана вернул режим
  });

  // ── Режим запуска (media.videoStartMode) ───────────────────────────────

  testWidgets('«на весь экран» — полный экран сразу при открытии',
      (tester) async {
    final toggles = <bool>[];
    await _pump(
      tester,
      _screen(
        specs: [_video('a.mp4')],
        engine: engine,
        startMode: MediaVideoStartMode.fullscreen,
        onToggleFullscreen: (value) async {
          toggles.add(value);
        },
      ),
    );
    // Режим включён ещё до воспроизведения: кнопка предлагает выйти.
    expect(toggles, [true]);
    expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);

    await _close(tester);
    expect(toggles, [true, false]); // уход вернул платформу
  });

  testWidgets('«в окне» — полный экран при открытии не включается',
      (tester) async {
    final toggles = <bool>[];
    await _pump(
      tester,
      _screen(
        specs: [_video('a.mp4')],
        engine: engine,
        startMode: MediaVideoStartMode.windowed,
        onToggleFullscreen: (value) async {
          toggles.add(value);
        },
      ),
    );
    expect(toggles, isEmpty);
    expect(find.byIcon(Icons.fullscreen), findsOneWidget);

    await _close(tester);
    expect(toggles, isEmpty); // и при выходе возвращать нечего
  });

  // ── Жесты по кадру (этап 4) ────────────────────────────────────────────

  testWidgets('вертикальный свайп справа — системная громкость и оверлей',
      (tester) async {
    final brightness = _FakeBrightness(initial: 0.5);
    final volume = _FakeVolume(initial: 1.0);
    await _pump(
      tester,
      _screen(
        specs: [_video('a.mp4')],
        engine: engine,
        brightness: brightness,
        volume: volume,
      ),
    );
    expect(_overlayOpacity(tester, MediaVideoScreen.volumeOverlayKey), 0.0);

    // От верха вниз: системная громкость (была 100%) должна упасть.
    final gesture = await _swipe(
      tester,
      const Offset(600, 200),
      delta: const Offset(0, 120),
    );
    expect(volume.sets, isNotEmpty);
    expect(volume.sets.last, lessThan(1.0));
    expect(volume.sets.last, greaterThan(0.5));
    // Громкость mpv не трогаем: звук регулирует система.
    expect(engine.volumes.every((level) => level == 1.0), isTrue);
    expect(_overlayOpacity(tester, MediaVideoScreen.volumeOverlayKey), 1.0);
    expect(_overlayOpacity(tester, MediaVideoScreen.brightnessOverlayKey), 0.0);
    // Яркость вертикаль справа не трогает.
    expect(brightness.sets, isEmpty);
    final changedLevel = volume.sets.last;

    await gesture.up();
    await tester.pump();
    // Оверлей висит ещё немного после отпускания: человек видит уровень.
    expect(_overlayOpacity(tester, MediaVideoScreen.volumeOverlayKey), 1.0);
    await tester.pump(const Duration(milliseconds: mediaGestureOverlayHideMs));
    await tester.pumpAndSettle();
    expect(_overlayOpacity(tester, MediaVideoScreen.volumeOverlayKey), 0.0);

    await _close(tester);
    expect(volume.sets.last, 1.0, reason: 'выход вернул исходный уровень');
    expect(volume.sets.last, isNot(changedLevel));
  });

  testWidgets('вертикальный свайп слева — реальная яркость и её возврат',
      (tester) async {
    final brightness = _FakeBrightness(initial: 0.5);
    final volume = _FakeVolume(initial: 0.8);
    await _pump(
      tester,
      _screen(
        specs: [_video('a.mp4')],
        engine: engine,
        brightness: brightness,
        volume: volume,
      ),
    );

    final gesture = await _swipe(
      tester,
      const Offset(100, 300),
      delta: const Offset(0, -120),
    );
    expect(brightness.sets, isNotEmpty);
    expect(brightness.sets.last, greaterThan(0.5));
    expect(brightness.sets.last, lessThanOrEqualTo(1.0));
    expect(_overlayOpacity(tester, MediaVideoScreen.brightnessOverlayKey), 1.0);
    expect(_overlayOpacity(tester, MediaVideoScreen.volumeOverlayKey), 0.0);
    // Громкость вертикаль слева не трогает — ни системную, ни mpv.
    expect(volume.sets, isEmpty);
    expect(engine.volumes.every((level) => level == 1.0), isTrue);

    await gesture.up();
    await tester.pump();
    await _close(tester);
    expect(brightness.resets, 1); // уход с экрана вернул системную яркость
    expect(volume.sets, isEmpty); // а громкость и не менялась
  });

  testWidgets('громкость не меняли — при выходе платформу не трогаем',
      (tester) async {
    final volume = _FakeVolume(initial: 0.6);
    await _pump(
      tester,
      _screen(specs: [_video('a.mp4')], engine: engine, volume: volume),
    );
    await _close(tester);
    expect(volume.sets, isEmpty);
  });

  testWidgets('панель без плашки: значки и время с тенью', (tester) async {
    await _pump(
      tester,
      _screen(specs: [_video('a.mp4')], engine: engine),
    );

    // Прозрачного серого фона панели больше нет.
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.color == AppAppearance.mediaPlayerPanelBackground,
      ),
      findsNothing,
    );
    // Белые значки и время читаются за счёт заблюренной чёрной копии.
    final pause = tester.widget<Icon>(find.byIcon(Icons.pause));
    expect(pause.shadows, isNotEmpty);
    final back = tester.widget<Icon>(find.byIcon(Icons.arrow_back));
    expect(back.shadows, isNotEmpty);
    final time = tester.widget<Text>(find.text('00:00'));
    expect(time.style?.shadows, isNotEmpty);
    await _close(tester);
  });

  testWidgets('яркость не выходит за нижнюю границу жеста', (tester) async {
    final brightness = _FakeBrightness(initial: 0.5);
    await _pump(
      tester,
      _screen(
        specs: [_video('a.mp4')],
        engine: engine,
        brightness: brightness,
      ),
    );

    // Тянем вниз через весь экран: ниже границы из config не уходим.
    final gesture = await _swipe(
      tester,
      const Offset(100, 100),
      delta: const Offset(0, 400),
    );
    expect(brightness.sets.last, greaterThan(0));
    expect(brightness.sets.last, lessThan(0.5));
    await gesture.up();
    await tester.pump();
    await _close(tester);
  });

  testWidgets('горизонтальный свайп — перемотка с паузой и восстановлением',
      (tester) async {
    await _pump(
      tester,
      _screen(specs: [_video('a.mp4')], engine: engine),
    );
    expect(engine.playingValue, isTrue);

    final gesture = await _swipe(
      tester,
      const Offset(200, 300),
      delta: const Offset(200, 0),
    );
    expect(engine.pauses, greaterThanOrEqualTo(1));
    expect(engine.playingValue, isFalse);
    expect(engine.seeks, isNotEmpty);
    // Вправо на четверть ширины экрана: перемотка вперёд, но не в конец.
    expect(engine.seeks.last, greaterThan(Duration.zero));
    expect(engine.seeks.last, lessThan(const Duration(seconds: 60)));

    await gesture.up();
    await tester.pump();
    await tester.pump();
    expect(engine.playingValue, isTrue);
    await _close(tester);
  });

  testWidgets('двойной тап: справа +шаг, слева −шаг', (tester) async {
    engine.positionValue = const Duration(seconds: 30);
    await _pump(
      tester,
      _screen(specs: [_video('a.mp4')], engine: engine),
    );

    await _doubleTapScreen(tester, const Offset(600, 300));
    expect(
      engine.seeks.last,
      const Duration(seconds: 30 + mediaDoubleTapSeekSeconds),
    );

    await _doubleTapScreen(tester, const Offset(100, 300));
    // После правого тапа позиция 40 с, левый отнимает шаг — снова 30 с.
    expect(engine.seeks.last, const Duration(seconds: 30));
    await _close(tester);
  });

  // ── Превью из текущего кадра ───────────────────────────────────────────

  testWidgets('кнопка «превью из кадра» видна только на паузе',
      (tester) async {
    await _pump(
      tester,
      _screen(
        specs: [_video('a.mp4')],
        engine: engine,
        customPreviews: _FakePreviews(),
      ),
    );
    expect(engine.playingValue, isTrue);
    expect(find.byTooltip('Превью из кадра'), findsNothing);

    await tester.tap(find.byTooltip('Пауза'));
    await tester.pump();
    expect(find.byTooltip('Превью из кадра'), findsOneWidget);

    await tester.tap(find.byTooltip('Смотреть'));
    await tester.pump();
    expect(find.byTooltip('Превью из кадра'), findsNothing);
    await _close(tester);
  });

  testWidgets('нажатие сохраняет кадр обложкой и сносит старый тумбнейл',
      (tester) async {
    final shot = Uint8List.fromList([1, 2, 3]);
    engine.shot = shot;
    final cache = _FakeCache();
    final previews = _FakePreviews();
    await _pump(
      tester,
      _screen(
        specs: [_video('a.mp4')],
        engine: engine,
        cache: cache,
        customPreviews: previews,
      ),
    );
    await tester.tap(find.byTooltip('Пауза'));
    await tester.pump();

    await tester.tap(find.byTooltip('Превью из кадра'));
    // Кадр снимается и пишется через await — даём микрозадачам пройти.
    await tester.pump();
    await tester.pump();

    expect(engine.shots, 1);
    expect(previews.saved['/root/a.mp4'], shot);
    // Кэш держал автоматический кадр — снесён во всех корзинах.
    expect(cache.invalidated, ['a/a.mp4']);
    // Сохранение видно: значок на время стал галочкой.
    expect(find.byIcon(Icons.check), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.byIcon(Icons.check), findsNothing);
    expect(find.byIcon(Icons.photo_camera_outlined), findsOneWidget);
    await _close(tester);
  });

  testWidgets('кадр не снялся — обложка прежняя, кэш не трогаем',
      (tester) async {
    engine.shot = null;
    final cache = _FakeCache();
    final previews = _FakePreviews();
    await _pump(
      tester,
      _screen(
        specs: [_video('a.mp4')],
        engine: engine,
        cache: cache,
        customPreviews: previews,
      ),
    );
    await tester.tap(find.byTooltip('Пауза'));
    await tester.pump();

    await tester.tap(find.byTooltip('Превью из кадра'));
    await tester.pump();
    await tester.pump();

    expect(engine.shots, 1);
    expect(previews.saved, isEmpty);
    expect(cache.invalidated, isEmpty);
    expect(find.byIcon(Icons.check), findsNothing);
    await _close(tester);
  });
}
