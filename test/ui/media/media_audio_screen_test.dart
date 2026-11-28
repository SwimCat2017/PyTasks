// ─────────────────────────────────────────────────────────────────────────
// media_audio_screen_test.dart — аудиоплеер (этап 5 плана медиа)
//
// Покрываем:
//   • плейлист: только аудио текущего набора, стартовый индекс;
//   • экран открывается на нужном файле и начинает играть;
//   • пуск/пауза и переключение трека (границы списка);
//   • перемотка полосой: пауза + показ кадра, восстановление состояния;
//   • вертикальный свайп меняет СИСТЕМНУЮ громкость и возвращает её при
//     выходе; кнопки полного экрана по-прежнему нет;
//   • уход с экрана освобождает движок.
//
// Движок подменён фейком: media_kit поднимает нативный mpv. Плагин
// системной громкости тоже не поднимаем — экран получает фейк.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/config.dart'
    show mediaGestureOverlayHideMs;
import 'package:py_tasks2/core/media/media_playback_controller.dart'
    show MediaPlaybackEngine;
import 'package:py_tasks2/core/media/media_system_volume.dart'
    show MediaSystemVolume;
import 'package:py_tasks2/core/media/media_thumb_source.dart' show MediaThumbSpec;
import 'package:py_tasks2/core/media/media_types.dart' show MediaKind;
import 'package:py_tasks2/ui/appearance.dart' show AppAppearance;
import 'package:py_tasks2/ui/media/media_audio_screen.dart';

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

  /// Громкости (жестов в аудиоплеере нет, но контроллер её выставляет).
  final List<double> volumes = <double>[];

  int plays = 0;
  int pauses = 0;
  bool disposed = false;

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
  }

  @override
  Future<void> setVolume(double volume) async {
    volumes.add(volume);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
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
}

MediaThumbSpec _spec(String name, MediaKind kind) => MediaThumbSpec(
      alias: 'a',
      relPath: name,
      kind: kind,
      name: name,
      size: 10,
      mtimeMs: 1,
    );

MediaThumbSpec _audio(String name) => _spec(name, MediaKind.audio);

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

/// Собрать экран с фейковым движком и фейковой системной громкостью.
MediaAudioScreen _screen({
  required List<MediaThumbSpec> specs,
  required _FakeEngine engine,
  int initialIndex = 0,
  MediaSystemVolume? volume,
}) {
  return MediaAudioScreen(
    specs: specs,
    initialIndex: initialIndex,
    pathFor: (spec) => '/root/${spec.relPath}',
    engineFactory: () => engine,
    systemVolume: volume ?? _FakeVolume(),
  );
}

/// Показать экран и дать отработать post-frame автозапуску.
Future<void> _pump(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(MaterialApp(home: screen));
  // Кадр → post-frame callback автозапуска → микрозадачи init/play →
  // кадр с уже играющим звуком.
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

/// Закрыть экран: освобождает контроллер. Так каждый тест заканчивается без
/// «висящих» микрозадач движка.
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  await tester.pump();
}

double _overlayOpacity(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(find.byKey(MediaAudioScreen.volumeOverlayKey))
    .opacity;

void main() {
  group('плейлист', () {
    test('только аудио, стартовый индекс — в отфильтрованном списке', () {
      final specs = [
        _spec('a.png', MediaKind.image),
        _audio('b.mp3'),
        _spec('c.mp4', MediaKind.video),
        _audio('d.flac'),
      ];
      final playlist = mediaAudioPlaylist(
        specs: specs,
        initialIndex: 3,
        pathFor: (spec) => '/root/${spec.relPath}',
      );
      expect(playlist.tracks.map((track) => track.name), ['b.mp3', 'd.flac']);
      expect(playlist.start, 1);
      expect(playlist.tracks.first.absPath, '/root/b.mp3');
    });

    test('открыли не аудио — старт с первого аудио набора', () {
      final specs = [
        _spec('a.png', MediaKind.image),
        _audio('b.mp3'),
      ];
      final playlist = mediaAudioPlaylist(
        specs: specs,
        initialIndex: 0,
        pathFor: (spec) => '/root/${spec.relPath}',
      );
      expect(playlist.start, 0);
      expect(playlist.tracks.length, 1);
    });

    test('в наборе нет аудио — плейлист пуст', () {
      final playlist = mediaAudioPlaylist(
        specs: [_spec('a.png', MediaKind.image)],
        initialIndex: 0,
        pathFor: (spec) => '/root/${spec.relPath}',
      );
      expect(playlist.tracks, isEmpty);
      expect(playlist.start, 0);
    });
  });

  late _FakeEngine engine;

  setUp(() {
    engine = _FakeEngine();
    engine.durationValue = const Duration(minutes: 3);
  });

  testWidgets('открывается на нужном аудио и начинает играть', (tester) async {
    await _pump(
      tester,
      _screen(
        specs: [
          _spec('a.png', MediaKind.image),
          _audio('b.mp3'),
          _spec('c.mp4', MediaKind.video),
        ],
        initialIndex: 1,
        engine: engine,
      ),
    );

    expect(engine.opens, ['/root/b.mp3']);
    expect(engine.openPlays, [false]); // открытие без автозвука
    expect(engine.playingValue, isTrue); // автозапуск
    expect(find.byIcon(Icons.pause), findsOneWidget);
    expect(find.text('b.mp3'), findsOneWidget); // название трека
    expect(find.text('1 / 1'), findsOneWidget); // счётчик плейлиста
    expect(find.text('00:00'), findsOneWidget); // текущее время
    expect(find.text('03:00'), findsOneWidget); // длительность
    expect(find.byKey(MediaAudioScreen.panelKey), findsOneWidget);
    await _close(tester);
  });

  testWidgets('пуск/пауза переключают воспроизведение', (tester) async {
    await _pump(
      tester,
      _screen(specs: [_audio('a.mp3')], engine: engine),
    );
    expect(engine.playingValue, isTrue);

    await tester.tap(find.byTooltip('Пауза'));
    await tester.pump();
    expect(engine.playingValue, isFalse);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);

    await tester.tap(find.byTooltip('Слушать'));
    await tester.pump();
    expect(engine.playingValue, isTrue);
    await _close(tester);
  });

  testWidgets('пред./след. идут по аудио набора и не выходят за края',
      (tester) async {
    await _pump(
      tester,
      _screen(
        specs: [
          _audio('a.mp3'),
          _spec('b.png', MediaKind.image),
          _audio('c.ogg'),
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
    expect(engine.opens.last, '/root/c.ogg');

    // В конце списка «следующий» недоступен.
    final next = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.skip_next),
    );
    expect(next.onPressed, isNull);

    await tester.tap(find.widgetWithIcon(IconButton, Icons.skip_previous));
    await tester.pump();
    expect(engine.opens.last, '/root/a.mp3');
    previous = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.skip_previous),
    );
    expect(previous.onPressed, isNull);
    await _close(tester);
  });

  testWidgets('клик по полосе перематывает и возвращает воспроизведение',
      (tester) async {
    await _pump(
      tester,
      _screen(specs: [_audio('a.mp3')], engine: engine),
    );
    expect(engine.playingValue, isTrue);

    final bar = find.byKey(MediaAudioScreen.progressKey);
    final rect = tester.getRect(bar);
    await tester.tapAt(rect.center);
    // Нажатие и отпускание в одном событии: восстановление обязано
    // случиться ПОСЛЕ перемотки, иначе звук остался бы стоять.
    await tester.pump();
    await tester.pump();

    expect(engine.seeks, isNotEmpty);
    expect(engine.seeks.last.inSeconds, closeTo(90, 5)); // середина 3 минут
    expect(engine.playingValue, isTrue);
    await _close(tester);
  });

  testWidgets('перемотка стоящего трека оставляет его на паузе',
      (tester) async {
    await _pump(
      tester,
      _screen(specs: [_audio('a.mp3')], engine: engine),
    );
    await tester.tap(find.byTooltip('Пауза'));
    await tester.pump();
    expect(engine.playingValue, isFalse);
    final playsBefore = engine.plays;

    final bar = find.byKey(MediaAudioScreen.progressKey);
    final rect = tester.getRect(bar);
    final gesture = await tester.startGesture(
      rect.centerLeft +
          const Offset(AppAppearance.mediaPlayerProgressThumbRadius, 0),
    );
    await tester.pump(const Duration(milliseconds: 120));
    await gesture.moveBy(const Offset(200, 0));
    await tester.pump();
    expect(engine.seeks, isNotEmpty);
    await gesture.up();
    await tester.pump();
    await tester.pump();

    expect(engine.playingValue, isFalse);
    expect(engine.plays, playsBefore); // возобновления не было
    await _close(tester);
  });

  testWidgets('вертикальный свайп — системная громкость и оверлей, '
      'кнопки полного экрана нет', (tester) async {
    final volume = _FakeVolume(initial: 0.8);
    await _pump(
      tester,
      _screen(specs: [_audio('a.mp3')], engine: engine, volume: volume),
    );

    expect(find.byTooltip('На весь экран'), findsNothing);
    expect(_overlayOpacity(tester), 0.0);

    // Сверху вниз: системная громкость должна упасть.
    final gesture = await tester.startGesture(const Offset(600, 200));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 120));
    await tester.pump();

    expect(volume.sets, isNotEmpty);
    expect(volume.sets.last, lessThan(0.8));
    expect(volume.sets.last, greaterThan(0.3));
    expect(_overlayOpacity(tester), 1.0);
    // Громкость mpv не трогаем: звук регулирует система.
    expect(engine.volumes.every((level) => level == 1.0), isTrue);
    final changed = volume.sets.last;

    await gesture.up();
    await tester.pump();
    // Оверлей висит ещё немного после отпускания.
    expect(_overlayOpacity(tester), 1.0);
    await tester.pump(const Duration(milliseconds: mediaGestureOverlayHideMs));
    await tester.pumpAndSettle();
    expect(_overlayOpacity(tester), 0.0);

    await _close(tester);
    expect(volume.sets.last, 0.8, reason: 'выход вернул исходный уровень');
    expect(volume.sets.last, isNot(changed));
  });

  testWidgets('громкость не меняли — при выходе платформу не трогаем',
      (tester) async {
    final volume = _FakeVolume(initial: 0.5);
    await _pump(
      tester,
      _screen(specs: [_audio('a.mp3')], engine: engine, volume: volume),
    );
    await _close(tester);
    expect(volume.sets, isEmpty);
  });

  testWidgets('уход с экрана освобождает движок', (tester) async {
    await _pump(
      tester,
      _screen(specs: [_audio('a.mp3')], engine: engine),
    );
    expect(engine.disposed, isFalse);
    await _close(tester);
    expect(engine.disposed, isTrue);
  });
}
