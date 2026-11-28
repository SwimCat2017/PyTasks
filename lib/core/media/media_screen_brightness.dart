// ─────────────────────────────────────────────────────────────────────────
// media_screen_brightness.dart — реальная яркость экрана для видеоплеера
//
// Жест яркости (ТЗ, п. 2.3–2.4) меняет настоящую подсветку экрана, а не
// рисует затемняющий оверлей: за это отвечает пакет screen_brightness.
// Плагин правит яркость на уровне приложения (системную не трогает), поэтому
// разрешения ему не нужны, а по уходу приложения в фон сам возвращает
// системное значение.
//
// Отдельный интерфейс — ради тестов: в виджет-тестах плагина нет, экран
// получает фейк и проверяет, что яркость меняли и вернули.
//
// Все ошибки платформы глотаются: не умеет платформа менять яркость —
// воспроизведение от этого страдать не должно.
// ─────────────────────────────────────────────────────────────────────────

import 'package:screen_brightness/screen_brightness.dart' show ScreenBrightness;

import '../config.dart' show mediaBrightnessMaxPercent, mediaBrightnessMinPercent;

/// Реальная яркость экрана: прочитать, поставить, вернуть системную.
///
/// Уровень — доля 0..1; реализация сама прижимает его к границам из
/// config (яркость ниже mediaBrightnessMinPercent не выставляем).
abstract class MediaScreenBrightness {
  /// Текущая яркость приложения (доля 0..1).
  Future<double> current();

  /// Выставить яркость приложения (доля 0..1, приводится к границам).
  Future<void> set(double level);

  /// Снять яркость приложения: платформа возвращает системную.
  Future<void> reset();
}

/// Яркость через `screen_brightness`. Плагин — единственное место в проекте,
/// которое знает про этот пакет.
class PluginMediaScreenBrightness implements MediaScreenBrightness {
  const PluginMediaScreenBrightness();

  /// Нижняя граница яркости из config: 5% по умолчанию.
  static double get _minLevel => mediaBrightnessMinPercent / 100;

  /// Верхняя граница яркости из config: 100% по умолчанию.
  static double get _maxLevel => mediaBrightnessMaxPercent / 100;

  @override
  Future<double> current() async {
    try {
      return _clamp(await ScreenBrightness.instance.application);
    } catch (_) {
      // Платформа не отдала яркость — считаем её максимальной: жест начнёт
      // уменьшать от неё, а не «прыгнет» в темноту.
      return _maxLevel;
    }
  }

  @override
  Future<void> set(double level) async {
    try {
      await ScreenBrightness.instance.setApplicationScreenBrightness(
        _clamp(level),
      );
    } catch (_) {
      // Платформа не умеет менять яркость — кадр и звук важнее.
    }
  }

  @override
  Future<void> reset() async {
    try {
      await ScreenBrightness.instance.resetApplicationScreenBrightness();
    } catch (_) {
      // Возвращать нечего: яркость и не менялась.
    }
  }

  /// Доля 0..1 в границах config. NaN — нижняя граница (непонятное значение
  /// не должно гасить экран в ноль).
  static double _clamp(double value) {
    if (!value.isFinite || value <= _minLevel) return _minLevel;
    if (value >= _maxLevel) return _maxLevel;
    return value;
  }
}
