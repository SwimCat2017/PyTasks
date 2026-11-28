// ─────────────────────────────────────────────────────────────────────────
// media_playback_controller.dart — общий контроллер воспроизведения
//
// Один контроллер на видеоэкран (этап 3) и аудиоэкран (этап 5): кнопки,
// перемотка, переключение трека и восстановление состояния после
// «показа кадра» живут здесь, а экраны только рисуют панель и слушают
// стримы.
//
// media_kit — сам проигрыватель (Player), которому нужен нативный mpv.
// Прямо здесь его не зовём: конструктор `Player` на тестовом хосте
// поднимать нечего, а Unit-тесты пишутся на чистой логике. Поэтому
// контроллер работает поверх интерфейса MediaPlaybackEngine, а
// реализация на media_kit — в media_kit_playback_engine.dart.
//
// ПРЕВЬЮ КАДРА (seekPreview): во время перетаскивания полосы видео стоит
// на паузе, а положение в файле уже целевое (media_kit рисует кадр и в
// паузе). Контроллер запоминает, играло ли видео ДО перемотки, и
// восстанавливает это состояние по endSeekPreview: играло — играет
// дальше, стояло — остаётся на паузе. Повторные seekPreview во время
// одного перетаскивания состояние не пересчитывают: опорное «играло/не
// играло» берётся при первом вызове.
//
// ОЧЕРЕДИ ПЕРЕМОТКИ НЕТ: в один момент идёт один seek, а новая цель только
// перезаписывает ожидающую. При перетаскивании важна последняя позиция,
// промежуточные пропускаются — иначе плеер «догонял» бы все движения
// пальца уже после отпускания.
//
// ГРАНИЦЫ ПЛЕЙЛИСТА: next/previous за края не выходят (у кнопок
// hasPrevious/hasNext, чтобы их можно было приглушить). Переключение
// трека переносит и громкость, и состояние воспроизведения: играли —
// новый играет, стояли — новый стоит на паузе.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'media_thumb_source.dart' show MediaThumbSpec;
import 'media_types.dart' show MediaKind;

/// Один трек плейлиста плеера.
class MediaTrack {
  const MediaTrack({
    required this.absPath,
    required this.name,
    required this.kind,
  });

  /// Абсолютный путь к файлу на диске.
  final String absPath;

  /// Имя файла (или подпись, которую дал вызывающий) — для панели плеера.
  final String name;

  /// Тип медиа: по нему решается, нужен ли видеовыход проигрывателя.
  final MediaKind kind;

  /// Трек из элемента превью: [spec] даёт имя и тип, [absPath] —
  /// абсолютный путь (его разрешает вызывающий: контроллер про алиасы
  /// и папки ничего не знает).
  factory MediaTrack.fromSpec(MediaThumbSpec spec, {required String absPath}) {
    return MediaTrack(absPath: absPath, name: spec.name, kind: spec.kind);
  }

  @override
  bool operator ==(Object other) =>
      other is MediaTrack &&
      other.absPath == absPath &&
      other.name == name &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(absPath, name, kind);

  @override
  String toString() => 'MediaTrack($name, $kind)';
}

/// Плейлист плеера из набора медиа: только элементы типа [kind], в исходном
/// порядке, и [start] — индекс открытого файла уже в отфильтрованном списке.
///
/// Открыли файл другого типа (плеер просили там, где выбрано фото) — играем
/// с первого подходящего: пустого плейлиста из-за одного тапа не бывает.
/// Чистая функция: видеоэкран (этап 3) и аудиоэкран (этап 5) берут плейлист
/// отсюда, поэтому «следующий» никогда не откроет в плеере фото или PDF.
({List<MediaTrack> tracks, int start}) mediaPlaylistForKind({
  required List<MediaThumbSpec> specs,
  required int initialIndex,
  required MediaKind kind,
  required String Function(MediaThumbSpec spec) pathFor,
}) {
  final startSpec = specs.isEmpty
      ? null
      : specs[initialIndex.clamp(0, specs.length - 1)];
  final tracks = <MediaTrack>[];
  var start = 0;
  for (final spec in specs) {
    if (spec.kind != kind) continue;
    if (spec == startSpec) start = tracks.length;
    tracks.add(MediaTrack.fromSpec(spec, absPath: pathFor(spec)));
  }
  return (tracks: tracks, start: start);
}

/// Движок воспроизведения: тонкая прослойка между контроллером и
/// платформенным плеером (media_kit). Отдельный тип — ради тестов:
/// media_kit поднимает нативный mpv, а Unit-тесты подменяют движок
/// фейком и проверяют логику контроллера без платформы.
///
/// Все стримы — широковещательные: их слушают и панель, и полоса
/// прогресса, и сам контроллер.
abstract class MediaPlaybackEngine {
  /// Поднять движок. Для видео — дождаться готовности видеовыхода:
  /// до этого момента кадр показывать нечем. Вызывается лениво и
  /// повторно — реализация обязана быть идемпотентной.
  Future<void> init();

  /// Открыть файл. [play] false — открыть на паузе (первый кадр видео
  /// уже виден, звука нет).
  Future<void> open(String absPath, {required bool play});

  /// Текущая позиция (обновляется во время воспроизведения).
  Stream<Duration> get positionStream;

  /// Длительность открытого файла.
  Stream<Duration> get durationStream;

  /// Играет / стоит.
  Stream<bool> get playingStream;

  /// Дошло до конца файла.
  Stream<bool> get completedStream;

  /// Текущая позиция без подписки на стрим.
  Duration get position;

  /// Длительность без подписки на стрим (ноль — ещё неизвестна).
  Duration get duration;

  /// Играет ли сейчас.
  bool get playing;

  Future<void> play();
  Future<void> pause();

  /// Перемотка. Позиция вне файла приводится к границам контроллером.
  Future<void> seek(Duration position);

  /// Громкость 0..1. Значение вне диапазона приводится контроллером.
  Future<void> setVolume(double volume);

  /// Освободить платформенные ресурсы. После этого движок не нужен.
  Future<void> dispose();
}

/// Общий контроллер плеера: плейлист, текущий трек, громкость и
/// отложенное восстановление после показа кадра при перемотке.
///
/// Экран создаёт контроллер один раз (в initState), зовёт init() и
/// подписывается на стримы; всё остальное — методов отсюда.
class MediaPlaybackController {
  MediaPlaybackController({
    required MediaPlaybackEngine engine,
    List<MediaTrack> tracks = const <MediaTrack>[],
    int initialIndex = 0,
  })  : _engine = engine,
        _tracks = List<MediaTrack>.unmodifiable(tracks),
        _index = _startIndex(tracks.length, initialIndex);

  /// Какой индекс открыть первым: пустой плейлист — -1, иначе в границах.
  static int _startIndex(int length, int wanted) {
    if (length <= 0) return -1;
    if (wanted < 0) return 0;
    return wanted >= length ? length - 1 : wanted;
  }

  final MediaPlaybackEngine _engine;
  final List<MediaTrack> _tracks;

  /// Индекс текущего трека; -1 — плейлист пуст.
  int _index;

  /// Громкость плеера, 0..1. Держим сами: при смене трека движок мог
  /// сбросить её к своей, а пользователь ждёт прежнюю.
  double _volume = 1.0;

  /// Движок поднят (init уже отработал).
  bool _inited = false;

  /// Текущий трек уже открыт в движке.
  bool _opened = false;

  /// Идёт показ кадра при перемотке (видео на паузе).
  bool _previewing = false;

  /// Играло ли до начала показа кадра — это состояние и восстановим.
  bool _playingBeforePreview = false;

  /// Цель перемотки, которую ещё не применили. Хранится только ПОСЛЕДНЯЯ:
  /// промежуточные положения при перетаскивании не нужны.
  Duration? _seekTargetWanted;

  /// Применение перемотки в работе (в один момент — один seek).
  Future<void>? _seekFlush;

  /// Начало показа кадра (открытие, пауза) ещё в работе.
  Future<void>? _previewStart;

  /// Контроллер освобождён — методы больше ничего не делают.
  bool _disposed = false;

  // ── Состояние и стримы ─────────────────────────────────────────────────

  /// Плейлист (в порядке показа). Неизменяемый.
  List<MediaTrack> get tracks => _tracks;

  /// Индекс текущего трека; -1 — плейлиста нет.
  int get currentIndex => _index;

  /// Текущий трек; null — плейлист пуст.
  MediaTrack? get currentTrack =>
      _index >= 0 && _index < _tracks.length ? _tracks[_index] : null;

  /// Есть ли предыдущий трек (кнопка «назад» в начале списка гаснет).
  bool get hasPrevious => _index > 0;

  /// Есть ли следующий трек (кнопка «вперёд» в конце списка гаснет).
  bool get hasNext => _index >= 0 && _index + 1 < _tracks.length;

  /// Идёт показ кадра при перемотке (видео на паузе, полоса «в руке»).
  bool get isPreviewing => _previewing;

  Stream<Duration> get positionStream => _engine.positionStream;
  Stream<Duration> get durationStream => _engine.durationStream;
  Stream<bool> get playingStream => _engine.playingStream;
  Stream<bool> get completedStream => _engine.completedStream;

  Duration get position => _engine.position;
  Duration get duration => _engine.duration;
  bool get playing => _engine.playing;

  /// Громкость 0..1 (наша, а не движка: после смены трека движок её
  /// переустанавливает).
  double get volume => _volume;

  // ── Запуск и воспроизведение ────────────────────────────────────────────

  /// Поднять движок и открыть текущий трек на паузе: видео показывает
  /// первый кадр, аудио ждёт кнопки. Повторный вызов безопасен.
  Future<void> init() async {
    if (_disposed) return;
    await _ensureOpened();
  }

  /// Играть. Если трек ещё не открыт — сначала открыть его.
  Future<void> play() async {
    if (_disposed) return;
    // Пользователь просит играть: отложенное восстановление после
    // перемотки больше не нужно.
    _previewing = false;
    _playingBeforePreview = false;
    _seekTargetWanted = null;
    if (currentTrack == null) return;
    await _ensureOpened();
    await _engine.play();
  }

  /// Пауза. Если ничего не открыто — нечего и останавливать.
  Future<void> pause() async {
    if (_disposed || !_opened) return;
    // Пауза во время показа кадра — это уже осознанное «стоим»,
    // восстанавливать прежнее воспроизведение после перемотки не надо.
    _previewing = false;
    _playingBeforePreview = false;
    _seekTargetWanted = null;
    await _engine.pause();
  }

  /// Переключить пуск/паузу (центральная кнопка панели).
  Future<void> togglePlay() => playing ? pause() : play();

  // ── Перемотка ───────────────────────────────────────────────────────────

  /// Обычная перемотка: состояние воспроизведения не меняется. Во время
  /// показа кадра остаётся показ кадра — двигается только позиция.
  Future<void> seek(Duration target) async {
    if (_disposed || !_opened) return;
    await _engine.seek(_clampPosition(target));
  }

  /// Показ кадра целевой позиции: поставить на паузу и перейти в [target].
  ///
  /// Запоминает, играло ли видео ДО перемотки; повторные вызовы (полоса
  /// тянется) опорное состояние не пересчитывают.
  ///
  /// Очереди нет: пока идёт один seek, новая цель только перезаписывает
  /// ожидающую. Применяется последнее положение, промежуточные (при
  /// перетаскивании их десятки) пропускаются — плеер не «догоняет» палец
  /// после отпускания. Future завершается, когда очередь опустела.
  Future<void> seekPreview(Duration target) async {
    if (_disposed || currentTrack == null) return;
    _seekTargetWanted = _clampPosition(target);
    if (_previewing) {
      // Пауза/открытие ещё идут: цель уже записана, её подхватит первый
      // вызов. Запускать seek раньше паузы нельзя.
      if (_previewStart != null) return;
      await _awaitSeekFlush();
      return;
    }
    _previewing = true;
    _playingBeforePreview = _engine.playing;
    final start = _beginPreview();
    _previewStart = start;
    try {
      await start;
    } finally {
      if (identical(_previewStart, start)) _previewStart = null;
    }
  }

  /// Закончить показ кадра и восстановить состояние ДО перемотки:
  /// играло — продолжаем играть, стояло — остаёмся на паузе.
  ///
  /// Вызывать по отпусканию полосы. Дожидается последней запрошенной
  /// перемотки (промежуточные к этому моменту уже отброшены). Повторный
  /// вызов ничего не делает.
  Future<void> endSeekPreview() async {
    if (_disposed || !_previewing) return;
    final start = _previewStart;
    if (start != null) await start;
    await _awaitSeekFlush();
    // Пока ждали, пауза/пуск/смена трека могли отменить восстановление.
    if (!_previewing) return;
    final shouldPlay = _playingBeforePreview;
    _previewing = false;
    _playingBeforePreview = false;
    _seekTargetWanted = null;
    if (!shouldPlay) return;
    try {
      await _engine.play();
    } catch (_) {
      // Платформа не дала играть — состояние осталось на паузе.
    }
  }

  /// Начать показ кадра: открыть трек, поставить на паузу и применить
  /// накопленную цель (только последнюю).
  Future<void> _beginPreview() async {
    try {
      await _ensureOpened();
    } catch (_) {
      // Открыть файл не удалось — показа кадра не будет; не оставляем
      // контроллер в состоянии «перематываем».
      _previewing = false;
      _playingBeforePreview = false;
      _seekTargetWanted = null;
      return;
    }
    if (_disposed || !_previewing) return;
    try {
      await _engine.pause();
    } catch (_) {
      // Пауза не удалась — перемотка всё равно должна отработать.
    }
    await _awaitSeekFlush();
  }

  /// Запустить применение перемотки, если оно ещё не идёт.
  void _startSeekFlush() {
    if (_disposed ||
        !_previewing ||
        _seekFlush != null ||
        _seekTargetWanted == null) {
      return;
    }
    final flush = _flushSeekPreview();
    _seekFlush = flush;
    unawaited(
      flush.whenComplete(() {
        if (!identical(_seekFlush, flush)) return;
        _seekFlush = null;
        // Новая цель могла прийти между концом цикла и очисткой _seekFlush.
        _startSeekFlush();
      }),
    );
  }

  /// Дождаться, пока применится последняя запрошенная цель перемотки.
  Future<void> _awaitSeekFlush() async {
    while (true) {
      _startSeekFlush();
      final pending = _seekFlush;
      if (pending == null) return;
      await pending;
      if (_disposed) return;
    }
  }

  /// Применять перемотку, пока есть запросы: берём самую свежую цель.
  Future<void> _flushSeekPreview() async {
    while (!_disposed && _previewing && _seekTargetWanted != null) {
      final target = _seekTargetWanted!;
      _seekTargetWanted = null;
      try {
        await _engine.seek(target);
      } catch (_) {
        // Перемотка не удалась — следующая цель или отпускание важнее.
      }
    }
  }

  // ── Плейлист ────────────────────────────────────────────────────────────

  /// Следующий трек списка. В конце списка — ничего не делает.
  Future<void> next() => _switchTrack(_index + 1);

  /// Предыдущий трек списка. В начале списка — ничего не делает.
  Future<void> previous() => _switchTrack(_index - 1);

  /// Открыть трек [index]. Переносит громкость и состояние
  /// воспроизведения; границы списка не пробивает.
  Future<void> _switchTrack(int index) async {
    if (_disposed) return;
    if (index < 0 || index >= _tracks.length) return;
    // Играло ли до переключения. Во время показа кадра движок стоит на
    // паузе, поэтому смотрим на запомненное «играло до перемотки».
    final wasPlaying = _previewing ? _playingBeforePreview : _engine.playing;
    _previewing = false;
    _playingBeforePreview = false;
    _seekTargetWanted = null;
    await _ensureInited();
    _index = index;
    await _engine.open(_tracks[index].absPath, play: wasPlaying);
    _opened = true;
    // Открытие могло сбросить громкость — возвращаем свою.
    await _applyVolume();
  }

  // ── Громкость ───────────────────────────────────────────────────────────

  /// Громкость 0..1. Вне диапазона — прижимается к ближайшей границе;
  /// NaN игнорируется (жест не должен ронять плеер).
  Future<void> setVolume(double value) async {
    if (_disposed) return;
    if (!value.isNaN) _volume = _clampVolume(value);
    await _applyVolume();
  }

  // ── Освобождение ────────────────────────────────────────────────────────

  /// Освободить движок (и видеовыход вместе с ним). После dispose
  /// контроллер не используется.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _previewing = false;
    _playingBeforePreview = false;
    _seekTargetWanted = null;
    try {
      await _engine.dispose();
    } catch (_) {
      // Платформа уже могла освободить ресурсы — не наша забота.
    }
  }

  // ── Внутреннее ──────────────────────────────────────────────────────────

  /// Движок поднят ровно один раз.
  Future<void> _ensureInited() async {
    if (_inited || _disposed) return;
    _inited = true;
    await _engine.init();
    await _applyVolume();
  }

  /// Открыть текущий трек, если он ещё не открыт (init/open лениво).
  Future<void> _ensureOpened() async {
    if (_disposed) return;
    await _ensureInited();
    if (_opened) return;
    final track = currentTrack;
    if (track == null) return;
    await _engine.open(track.absPath, play: false);
    _opened = true;
    await _applyVolume();
  }

  Future<void> _applyVolume() async {
    if (_disposed) return;
    await _engine.setVolume(_volume);
  }

  /// Позиция в границах файла: длительность может быть ещё неизвестна
  /// (ноль) — тогда ограничиваем только снизу.
  Duration _clampPosition(Duration target) {
    if (target < Duration.zero) return Duration.zero;
    final total = _engine.duration;
    if (total > Duration.zero && target > total) return total;
    return target;
  }

  static double _clampVolume(double value) {
    if (value <= 0) return 0.0;
    return value >= 1 ? 1.0 : value;
  }
}
