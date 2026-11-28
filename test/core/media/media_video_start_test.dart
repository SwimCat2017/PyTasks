// media_video_start_test.dart — режим запуска видео (media.videoStartMode).
//
// Покрываем:
//   • код режима в settings и разбор обратно (пусто/мусор → «по умолчанию»);
//   • «по умолчанию»: Android — полный экран, Windows — окно;
//   • «в окне» и «на весь экран» — одинаково на всех платформах.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/media/media_video_start.dart';

void main() {
  group('код режима', () {
    test('каждый режим печатается и разбирается обратно', () {
      for (final mode in MediaVideoStartMode.values) {
        expect(mediaVideoStartModeFromCode(mode.code), mode);
      }
    });

    test('пусто/мусор/неизвестный код — «по умолчанию»', () {
      expect(
        mediaVideoStartModeFromCode(null),
        MediaVideoStartMode.byDefault,
      );
      expect(
        mediaVideoStartModeFromCode(''),
        MediaVideoStartMode.byDefault,
      );
      expect(
        mediaVideoStartModeFromCode('oops'),
        MediaVideoStartMode.byDefault,
      );
    });
  });

  group('запускать ли сразу на весь экран', () {
    test('«по умолчанию»: Android — да, Windows — нет', () {
      expect(
        mediaVideoStartsFullscreen(
          MediaVideoStartMode.byDefault,
          android: true,
        ),
        isTrue,
      );
      expect(
        mediaVideoStartsFullscreen(
          MediaVideoStartMode.byDefault,
          android: false,
        ),
        isFalse,
      );
    });

    test('«в окне» — никогда, на любой платформе', () {
      expect(
        mediaVideoStartsFullscreen(
          MediaVideoStartMode.windowed,
          android: true,
        ),
        isFalse,
      );
      expect(
        mediaVideoStartsFullscreen(
          MediaVideoStartMode.windowed,
          android: false,
        ),
        isFalse,
      );
    });

    test('«на весь экран» — всегда, на любой платформе', () {
      expect(
        mediaVideoStartsFullscreen(
          MediaVideoStartMode.fullscreen,
          android: true,
        ),
        isTrue,
      );
      expect(
        mediaVideoStartsFullscreen(
          MediaVideoStartMode.fullscreen,
          android: false,
        ),
        isTrue,
      );
    });
  });
}
