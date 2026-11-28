// ─────────────────────────────────────────────────────────────────────────
// media_player_gestures.dart — чистые функции жестов видеоплеера
//
// Экран (media_video_screen.dart) только ловит жесты; «что именно делать» —
// здесь, без BuildContext, без платформы и без проигрывателя. Поэтому
// логику зон можно покрыть обычными Unit-тестами.
//
// Зоны и действия — по ТЗ, п. 2.3:
//   • горизонтальное движение — перемотка в любом месте экрана;
//   • вертикальное в правой половине — громкость;
//   • вертикальное в левой половине — яркость;
//   • двойной тап справа — +mediaDoubleTapSeekSeconds,
//     двойной тап слева — −mediaDoubleTapSeekSeconds.
//
// Все «магические числа» (шаг двойного тапа, чувствительность свайпа,
// границы яркости) — из core/config.dart.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:ui' show Offset;

import '../config.dart'
    show
        mediaBrightnessMaxPercent,
        mediaBrightnessMinPercent,
        mediaDoubleTapSeekSeconds,
        mediaGestureLevelFullHeightPercent,
        mediaSwipeSeekFullWidthSeconds;

/// Половина экрана, на которой начался жест (ТЗ, п. 2.3).
enum MediaGestureHalf { left, right }

/// Половина экрана по координате [dx] в области шириной [width].
///
/// Ровно середина — правая: граничная точка не должна теряться. Ширина
/// неизвестна (нулевая/бесконечная) — правая, там «безопасное» действие
/// (перемотка и громкость, яркость не трогаем).
MediaGestureHalf mediaGestureHalfAt(double dx, double width) {
  if (!width.isFinite || width <= 0 || !dx.isFinite) {
    return MediaGestureHalf.right;
  }
  return dx < width / 2 ? MediaGestureHalf.left : MediaGestureHalf.right;
}

/// Ось, вдоль которой пошёл жест.
enum MediaDragAxis { horizontal, vertical }

/// Ось жеста по накопленному смещению. При равенстве модулей — горизонталь:
/// перемотка — основное действие плеера, а случайные диагональные движения
/// чаще идут вдоль кадра. Непонятное смещение (NaN) — тоже горизонталь.
MediaDragAxis mediaDragAxisOf(Offset delta) {
  if (!delta.dx.isFinite || !delta.dy.isFinite) {
    return MediaDragAxis.horizontal;
  }
  return delta.dx.abs() >= delta.dy.abs()
      ? MediaDragAxis.horizontal
      : MediaDragAxis.vertical;
}

/// Что делает свайп.
enum MediaSwipeAction { seek, volume, brightness }

/// Действие свайпа по оси и половине экрана: горизонталь — перемотка
/// в любой половине, вертикаль справа — громкость, слева — яркость.
MediaSwipeAction mediaSwipeActionOf({
  required MediaDragAxis axis,
  required MediaGestureHalf half,
}) {
  if (axis == MediaDragAxis.horizontal) return MediaSwipeAction.seek;
  return half == MediaGestureHalf.right
      ? MediaSwipeAction.volume
      : MediaSwipeAction.brightness;
}

/// Сдвиг перемотки двойным тапом: справа — вперёд, слева — назад.
Duration mediaDoubleTapSeekDelta(MediaGestureHalf half) {
  final seconds = half == MediaGestureHalf.right
      ? mediaDoubleTapSeekSeconds
      : -mediaDoubleTapSeekSeconds;
  return Duration(seconds: seconds);
}

/// Сдвиг перемотки горизонтальным свайпом: [dx] пикселей в области
/// шириной [width] — доля от mediaSwipeSeekFullWidthSeconds.
///
/// Свайп длиннее ширины экрана больше полного шага не даёт: перемотка не
/// должна «улетать» от одного движения.
Duration mediaSwipeSeekDelta({required double dx, required double width}) {
  if (!dx.isFinite || !width.isFinite || width <= 0) return Duration.zero;
  final fraction = (dx / width).clamp(-1.0, 1.0).toDouble();
  final ms = (mediaSwipeSeekFullWidthSeconds * 1000 * fraction).round();
  return Duration(milliseconds: ms);
}

/// Новая позиция после перемотки на [delta] в границах файла: раньше нуля
/// нельзя, дальше длительности тоже. Длительность ещё неизвестна (ноль) —
/// ограничиваем только снизу.
Duration mediaSeekTarget({
  required Duration position,
  required Duration delta,
  required Duration duration,
}) {
  final target = position + delta;
  if (target < Duration.zero) return Duration.zero;
  if (duration > Duration.zero && target > duration) return duration;
  return target;
}

/// Уровень 0..1 по вертикальному свайпу: [dy] отрицательный (палец/мышь
/// вверх) — прибавка. Через всю высоту экрана — ровно
/// mediaGestureLevelFullHeightPercent, то есть жест пропорционален пути.
double mediaLevelFromDrag({
  required double start,
  required double dy,
  required double height,
}) {
  final from = mediaLevelClamp(start);
  if (!dy.isFinite || !height.isFinite || height <= 0) return from;
  final delta = -(dy / height) * (mediaGestureLevelFullHeightPercent / 100);
  return mediaLevelClamp(from + delta);
}

/// Уровень громкости/яркости в 0..1. Непонятное значение (NaN) — ноль.
double mediaLevelClamp(double level) {
  if (level.isNaN || level <= 0) return 0;
  return level >= 1 ? 1.0 : level;
}

/// Проценты для оверлея: 0..100 целыми.
int mediaLevelPercent(double level) => (mediaLevelClamp(level) * 100).round();

/// Яркость экрана в границах из config: ниже mediaBrightnessMinPercent
/// экран не гасим — на чёрном не видно ни кадра, ни самого оверлея.
double mediaBrightnessClamp(double level) {
  final min = mediaBrightnessMinPercent / 100;
  final max = mediaBrightnessMaxPercent / 100;
  if (!level.isFinite || level <= min) return min;
  return level >= max ? max : level;
}
