import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/media/media_types.dart';

void main() {
  group('MediaTypes.extOf', () {
    test('обычное имя', () {
      expect(MediaTypes.extOf('photo.JPG'), '.jpg');
      expect(MediaTypes.extOf('clip.mp4'), '.mp4');
    });
    test('без расширения — пусто', () {
      expect(MediaTypes.extOf('README'), '');
    });
    test('скрытый файл (.DS_Store) — пусто', () {
      expect(MediaTypes.extOf('.DS_Store'), '');
    });
    test('точка в конце — пусто', () {
      expect(MediaTypes.extOf('file.'), '');
    });
    test('две точки — берём последнюю', () {
      expect(MediaTypes.extOf('archive.tar.gz'), '.gz');
    });
  });

  group('MediaTypes.kindOf', () {
    test('картинки', () {
      for (final n in [
        'a.jpg', 'b.jpeg', 'c.png', 'd.gif', 'e.webp', 'f.bmp',
        'g.heic', 'h.heif', 'i.avif', 'UPPER.PNG',
      ]) {
        expect(MediaTypes.kindOf(n), MediaKind.image, reason: n);
      }
    });
    test('видео', () {
      for (final n in ['a.mp4', 'b.mkv', 'c.webm', 'd.mov', 'e.avi', 'f.m4v']) {
        expect(MediaTypes.kindOf(n), MediaKind.video, reason: n);
      }
    });
    test('аудио', () {
      for (final n in ['a.mp3', 'b.ogg', 'c.wav', 'd.m4a', 'e.flac',
        'f.opus', 'g.aac']) {
        expect(MediaTypes.kindOf(n), MediaKind.audio, reason: n);
      }
    });
    test('PDF', () {
      for (final n in ['a.pdf', 'b.PDF', 'документ.Pdf']) {
        expect(MediaTypes.kindOf(n), MediaKind.pdf, reason: n);
      }
    });
    test('не медиа', () {
      for (final n in ['a.txt', 'b.zip', 'c.exe', 'README', '.DS_Store',
        'd.svg']) {
        expect(MediaTypes.kindOf(n), isNull, reason: n);
      }
    });
  });

  group('MediaTypes.isMedia', () {
    test('согласовано с kindOf', () {
      expect(MediaTypes.isMedia('x.png'), isTrue);
      expect(MediaTypes.isMedia('x.txt'), isFalse);
    });
  });
}