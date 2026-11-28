// ─────────────────────────────────────────────────────────────────────────
// media_system_volume.dart — системная громкость плееров
//
// Жест громкости (видео и аудио) меняет громкость УСТРОЙСТВА, а не
// громкость mpv: пользователь ждёт, что свайп работает как системный
// регулятор. За платформу отвечает пакет volume_controller (Windows —
// Core Audio, Android — AudioManager).
//
// MediaSystemVolume — тонкая прослойка ради тестов: плагина в виджет-тестах
// нет, экран получает фейк. Ошибки платформы глотаются: не умеет платформа
// менять громкость — воспроизведение от этого страдать не должно.
//
// MediaSystemVolumeSession — состояние одного открытого плеера:
//   • запоминает уровень до входа и возвращает его при выходе;
//   • запросы жеста «схлопывает»: в платформу уходит только последний
//     уровень, промежуточные не нужны (как и при перемотке).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:volume_controller/volume_controller.dart'
    show VolumeController;

/// Системная громкость: прочитать текущий уровень и выставить новый.
///
/// Уровень — доля 0..1. Mute не трогаем: это отдельное системное состояние.
abstract class MediaSystemVolume {
  /// Текущий уровень системной громкости (0..1).
  Future<double> current();

  /// Выставить уровень 0..1.
  Future<void> set(double level);
}

/// Системная громкость через `volume_controller`. Плагин — единственное
/// место в проекте, которое знает про этот пакет.
class PluginMediaSystemVolume implements MediaSystemVolume {
  const PluginMediaSystemVolume();

  @override
  Future<double> current() async {
    try {
      return _systemVolumeClamp(await VolumeController.instance.getVolume());
    } catch (_) {
      // Платформа не отдала громкость — считаем её максимальной: жест
      // начнёт уменьшать от неё, а не «прыгнет» в тишину.
      return 1.0;
    }
  }

  @override
  Future<void> set(double level) async {
    try {
      // У плеера свой оверлей уровня — системную плашку громкости на
      // Android не дублируем. Нужна системная плашка — убери строку ниже.
      VolumeController.instance.showSystemUI = false;
      await VolumeController.instance.setVolume(_systemVolumeClamp(level));
    } catch (_) {
      // Платформа не умеет менять громкость — кадр и звук важнее.
    }
  }
}

/// Сеанс системной громкости на время открытого плеера.
///
/// Создаётся экраном, живёт до dispose: запомнить исходный уровень,
/// принимать уровни от жеста и вернуть исходный при выходе. В один момент
/// в работе один вызов платформы, а выставляется последний запрошенный
/// уровень — очередь запросов отставала бы от пальца.
class MediaSystemVolumeSession {
  MediaSystemVolumeSession(this._volume);

  final MediaSystemVolume _volume;

  /// Исходный уровень до первого изменения с этого экрана.
  double? _before;

  /// Чтение исходного уровня запущено (повторно не читаем).
  Future<void>? _loadFuture;

  /// Уровень уже меняли — при выходе его надо вернуть.
  bool _touched = false;

  /// Сеанс закрыт: новые запросы и повторный возврат ничего не делают.
  bool _restored = false;

  /// Последний запрошенный уровень (ещё не ушёл в платформу).
  double? _wanted;

  /// Уровень, который платформа уже получила, — база следующего жеста.
  double? _applied;

  /// Вызов платформы в работе: второй параллельный не нужен.
  Future<void>? _flush;

  /// Запомнить исходный уровень. Повторный вызов ничего не перечитывает.
  Future<void> load() => _loadFuture ??= _readBefore();

  Future<void> _readBefore() async {
    try {
      _before = _systemVolumeClamp(await _volume.current());
    } catch (_) {
      // Платформа не отдала уровень — возвращать будет нечего.
      _before = null;
    }
  }

  /// База для следующего жеста: последнее применённое значение, иначе
  /// исходное, иначе максимум (пока платформа не ответила).
  double get level => _applied ?? _before ?? 1.0;

  /// Уровень уже меняли с этого экрана.
  bool get touched => _touched;

  /// Попросить уровень из жеста. Значение вне 0..1 прижимается, NaN
  /// игнорируется; в платформу уйдёт только последний запрос.
  void request(double level) {
    if (_restored || level.isNaN) return;
    _wanted = _systemVolumeClamp(level);
    _startFlushIfNeeded();
  }

  /// Запустить отправку уровня, если она ещё не идёт.
  void _startFlushIfNeeded() {
    if (_restored || _flush != null || _wanted == null) return;
    final flush = _flushRequests();
    _flush = flush;
    unawaited(
      flush.whenComplete(() {
        if (!identical(_flush, flush)) return;
        _flush = null;
        // Запрос мог прийти между концом цикла и очисткой _flush — не теряем.
        _startFlushIfNeeded();
      }),
    );
  }

  /// Уровень последнего запроса уже в платформе (или отменён).
  Future<void> get settled async {
    final pending = _flush;
    if (pending != null) await pending;
  }

  Future<void> _flushRequests() async {
    while (_wanted != null) {
      final target = _wanted!;
      _wanted = null;
      if (_applied == target) continue;
      _applied = target;
      _touched = true;
      try {
        await _volume.set(target);
      } catch (_) {
        // Платформа не умеет менять громкость — жест всё равно продолжается.
      }
    }
  }

  /// Вернуть исходный уровень (уход с экрана). Не меняли — ничего не
  /// делаем. Незакончённый запрос жеста ложится в платформу раньше
  /// возврата: иначе он вернул бы громкость после сброса.
  Future<void> restore() async {
    if (_restored) return;
    _restored = true;
    _wanted = null;
    final pending = _flush;
    if (pending != null) await pending;
    final touched = _touched;
    // Исходный уровень мог ещё читаться — дожидаемся, чтобы вернуть его.
    await load();
    final before = _before;
    _touched = false;
    _applied = null;
    _before = null;
    if (!touched || before == null) return;
    try {
      await _volume.set(before);
    } catch (_) {
      // Платформа не дала вернуть громкость — звук важнее.
    }
  }
}

/// Уровень 0..1. Непонятное значение — ноль (не гасим звук случайно).
double _systemVolumeClamp(double value) {
  if (!value.isFinite || value <= 0) return 0;
  return value >= 1 ? 1.0 : value;
}
