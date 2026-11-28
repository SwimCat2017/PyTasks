// ─────────────────────────────────────────────────────────────────────────
// media_player_gestures_test.dart — логика жестов видеоплеера (этап 4)
//
// Покрываем чистые функции без платформы и виджетов:
//   • зоны (левая/правая половина);
//   • ось жеста (горизонталь/вертикаль);
//   • действие жеста (перемотка / громкость / яркость);
//   • двойной тап (±шаг из config);
//   • сдвиг перемотки свайпом и границы файла;
//   • уровень громкости/яркости от вертикального пути.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/config.dart'
    show
        mediaBrightnessMaxPercent,
        mediaBrightnessMinPercent,
        mediaDoubleTapSeekSeconds,
        mediaGestureLevelFullHeightPercent,
        mediaSwipeSeekFullWidthSeconds;
import 'package:py_tasks2/core/media/media_player_gestures.dart';

void main() {
  group('половина экрана', () {
    test('левая и правая, середина — правая', () {
      expect(mediaGestureHalfAt(0, 800), MediaGestureHalf.left);
      expect(mediaGestureHalfAt(399, 800), MediaGestureHalf.left);
      // Ровно середина — правая: граничная точка не теряется.
      expect(mediaGestureHalfAt(400, 800), MediaGestureHalf.right);
      expect(mediaGestureHalfAt(800, 800), MediaGestureHalf.right);
    });

    test('непонятная ширина и координата — правая половина', () {
      expect(mediaGestureHalfAt(10, 0), MediaGestureHalf.right);
      expect(mediaGestureHalfAt(10, double.infinity), MediaGestureHalf.right);
      expect(mediaGestureHalfAt(double.nan, 800), MediaGestureHalf.right);
    });
  });

  group('ось жеста', () {
    test('по преобладанию смещения', () {
      expect(mediaDragAxisOf(const Offset(30, 10)), MediaDragAxis.horizontal);
      expect(mediaDragAxisOf(const Offset(-30, 10)), MediaDragAxis.horizontal);
      expect(mediaDragAxisOf(const Offset(10, 30)), MediaDragAxis.vertical);
      expect(mediaDragAxisOf(const Offset(10, -30)), MediaDragAxis.vertical);
    });

    test('равные модули, ноль и NaN — горизонталь', () {
      expect(mediaDragAxisOf(const Offset(10, 10)), MediaDragAxis.horizontal);
      expect(mediaDragAxisOf(const Offset(-10, 10)), MediaDragAxis.horizontal);
      expect(mediaDragAxisOf(Offset.zero), MediaDragAxis.horizontal);
      expect(
        mediaDragAxisOf(const Offset(double.nan, 5)),
        MediaDragAxis.horizontal,
      );
    });
  });

  group('действие жеста', () {
    test('горизонталь — перемотка в любой половине', () {
      expect(
        mediaSwipeActionOf(
          axis: MediaDragAxis.horizontal,
          half: MediaGestureHalf.left,
        ),
        MediaSwipeAction.seek,
      );
      expect(
        mediaSwipeActionOf(
          axis: MediaDragAxis.horizontal,
          half: MediaGestureHalf.right,
        ),
        MediaSwipeAction.seek,
      );
    });

    test('вертикаль: справа громкость, слева яркость', () {
      expect(
        mediaSwipeActionOf(
          axis: MediaDragAxis.vertical,
          half: MediaGestureHalf.right,
        ),
        MediaSwipeAction.volume,
      );
      expect(
        mediaSwipeActionOf(
          axis: MediaDragAxis.vertical,
          half: MediaGestureHalf.left,
        ),
        MediaSwipeAction.brightness,
      );
    });
  });

  group('двойной тап', () {
    test('справа вперёд, слева назад, шаг — из config', () {
      expect(
        mediaDoubleTapSeekDelta(MediaGestureHalf.right),
        Duration(seconds: mediaDoubleTapSeekSeconds),
      );
      expect(
        mediaDoubleTapSeekDelta(MediaGestureHalf.left),
        Duration(seconds: -mediaDoubleTapSeekSeconds),
      );
    });
  });

  group('перемотка свайпом', () {
    test('вся ширина — полный шаг, полширины — половина', () {
      expect(
        mediaSwipeSeekDelta(dx: 800, width: 800),
        Duration(seconds: mediaSwipeSeekFullWidthSeconds),
      );
      expect(
        mediaSwipeSeekDelta(dx: 400, width: 800),
        Duration(seconds: mediaSwipeSeekFullWidthSeconds ~/ 2),
      );
      expect(
        mediaSwipeSeekDelta(dx: -800, width: 800),
        Duration(seconds: -mediaSwipeSeekFullWidthSeconds),
      );
    });

    test('свайп длиннее экрана больше полного шага не даёт', () {
      expect(
        mediaSwipeSeekDelta(dx: 5000, width: 800),
        Duration(seconds: mediaSwipeSeekFullWidthSeconds),
      );
    });

    test('непонятная ширина — без перемотки', () {
      expect(mediaSwipeSeekDelta(dx: 100, width: 0), Duration.zero);
      expect(mediaSwipeSeekDelta(dx: 100, width: double.nan), Duration.zero);
      expect(mediaSwipeSeekDelta(dx: double.nan, width: 800), Duration.zero);
    });
  });

  group('границы позиции', () {
    const duration = Duration(minutes: 1);

    test('сдвиг в обе стороны внутри файла', () {
      expect(
        mediaSeekTarget(
          position: const Duration(seconds: 30),
          delta: const Duration(seconds: 10),
          duration: duration,
        ),
        const Duration(seconds: 40),
      );
      expect(
        mediaSeekTarget(
          position: const Duration(seconds: 30),
          delta: const Duration(seconds: -10),
          duration: duration,
        ),
        const Duration(seconds: 20),
      );
    });

    test('раньше нуля и дальше конца файла не уходим', () {
      expect(
        mediaSeekTarget(
          position: const Duration(seconds: 3),
          delta: const Duration(seconds: -10),
          duration: duration,
        ),
        Duration.zero,
      );
      expect(
        mediaSeekTarget(
          position: const Duration(seconds: 55),
          delta: const Duration(seconds: 10),
          duration: duration,
        ),
        duration,
      );
    });

    test('длительность ещё неизвестна — только нижняя граница', () {
      expect(
        mediaSeekTarget(
          position: const Duration(seconds: 55),
          delta: const Duration(seconds: 10),
          duration: Duration.zero,
        ),
        const Duration(seconds: 65),
      );
    });
  });

  group('уровень от вертикального свайпа', () {
    test('вверх — больше, вниз — меньше, путь пропорционален', () {
      // Через всю высоту — ровно mediaGestureLevelFullHeightPercent.
      final full = mediaGestureLevelFullHeightPercent / 100;
      expect(
        mediaLevelFromDrag(start: 0, dy: -600, height: 600),
        closeTo(full, 1e-9),
      );
      expect(
        mediaLevelFromDrag(start: 0.5, dy: 300, height: 600),
        closeTo(0.5 - full / 2, 1e-9),
      );
    });

    test('ниже нуля и выше единицы прижимается', () {
      expect(mediaLevelFromDrag(start: 0.9, dy: -600, height: 600), 1.0);
      expect(mediaLevelFromDrag(start: 0.1, dy: 600, height: 600), 0.0);
    });

    test('непонятные входы не ломают жест', () {
      expect(mediaLevelFromDrag(start: 0.4, dy: -100, height: 0), 0.4);
      expect(
        mediaLevelFromDrag(start: 0.4, dy: -100, height: double.infinity),
        0.4,
      );
      expect(
        mediaLevelFromDrag(start: 0.4, dy: double.nan, height: 600),
        0.4,
      );
      expect(mediaLevelFromDrag(start: double.nan, dy: 100, height: 600), 0.0);
    });
  });

  group('проценты и границы яркости', () {
    test('процент для оверлея', () {
      expect(mediaLevelPercent(0), 0);
      expect(mediaLevelPercent(0.456), 46);
      expect(mediaLevelPercent(1), 100);
      expect(mediaLevelPercent(2), 100);
      expect(mediaLevelPercent(-1), 0);
      expect(mediaLevelPercent(double.nan), 0);
    });

    test('яркость не ниже нижней границы и не выше верхней', () {
      final min = mediaBrightnessMinPercent / 100;
      final max = mediaBrightnessMaxPercent / 100;
      expect(mediaBrightnessClamp(0), closeTo(min, 1e-9));
      expect(mediaBrightnessClamp(min / 2), closeTo(min, 1e-9));
      expect(mediaBrightnessClamp(0.5), closeTo(0.5, 1e-9));
      expect(mediaBrightnessClamp(5), closeTo(max, 1e-9));
      expect(mediaBrightnessClamp(double.nan), closeTo(min, 1e-9));
    });
  });
}
