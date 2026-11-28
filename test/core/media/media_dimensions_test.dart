// ─────────────────────────────────────────────────────────────────────────
// media_dimensions_test.dart — разбор головы картинок и кэш на сеанс
//
// Тесты чистые: байты головы собираются вручную по спецификациям форматов,
// диск не нужен. Проверяем PNG/JPEG/WebP(VP8/VP8L/VP8X)/GIF, мусор,
// обрезанные головы и то, что повторный запрос не читает файл заново.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:typed_data' show Uint8List;

import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/external/external_gateway.dart'
    show FakeFolderGateway;
import 'package:py_tasks2/core/media/media_dimensions.dart';

// ── Сборка голов по форматам ──────────────────────────────────────────────

/// PNG: сигнатура + IHDR (длина 13, 'IHDR', ширина BE32, высота BE32).
List<int> pngHead(int width, int height) => <int>[
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
      0x00, 0x00, 0x00, 0x0D,
      0x49, 0x48, 0x44, 0x52, // 'IHDR'
      (width >> 24) & 0xFF, (width >> 16) & 0xFF,
      (width >> 8) & 0xFF, width & 0xFF,
      (height >> 24) & 0xFF, (height >> 16) & 0xFF,
      (height >> 8) & 0xFF, height & 0xFF,
    ];

/// JPEG: SOI, APP0 (длиной 4), SOF0 с высотой/шириной, EOI.
List<int> jpegHead(int width, int height) => <int>[
      0xFF, 0xD8,
      0xFF, 0xE0, 0x00, 0x04, 0x41, 0x42, // APP0: длина + 2 байта
      0xFF, 0xC0, 0x00, 0x11, // SOF0: длина 17
      0x08, // точность
      (height >> 8) & 0xFF, height & 0xFF,
      (width >> 8) & 0xFF, width & 0xFF,
      0x03, 0x01, 0x11, 0x00, // компоненты (в длине 17 — хвост)
      0xFF, 0xD9,
    ];

/// GIF89a: ширина и высота экрана — LE16 сразу за сигнатурой.
List<int> gifHead(int width, int height) => <int>[
      0x47, 0x49, 0x46, 0x38, 0x39, 0x61, // 'GIF89a'
      width & 0xFF, (width >> 8) & 0xFF,
      height & 0xFF, (height >> 8) & 0xFF,
      0x00, 0x00,
    ];

/// WebP (VP8X): размер холста хранится явно, (w-1)/(h-1) по 24 бита LE.
List<int> webpVp8xHead(int width, int height) {
  final w = width - 1;
  final h = height - 1;
  return <int>[
    0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, // 'RIFF' + размер
    0x57, 0x45, 0x42, 0x50, // 'WEBP'
    0x56, 0x50, 0x38, 0x58, // 'VP8X'
    0x0A, 0x00, 0x00, 0x00, // длина чанка
    0x00, // флаги
    0x00, 0x00, 0x00, // зарезервировано
    w & 0xFF, (w >> 8) & 0xFF, (w >> 16) & 0xFF,
    h & 0xFF, (h >> 8) & 0xFF, (h >> 16) & 0xFF,
  ];
}

/// WebP (VP8, lossy): заголовок кадра, синхрокод, ширина и высота LE16.
List<int> webpVp8Head(int width, int height) => <int>[
      0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0,
      0x57, 0x45, 0x42, 0x50,
      0x56, 0x50, 0x38, 0x20, // 'VP8 '
      0x00, 0x00, 0x00, 0x00, // длина чанка
      0x00, 0x00, 0x00, // тег кадра
      0x9D, 0x01, 0x2A, // синхрокод
      width & 0xFF, (width >> 8) & 0xFF,
      height & 0xFF, (height >> 8) & 0xFF,
    ];

/// WebP (VP8L, lossless): сигнатура 0x2F и LE32 из (w-1) и (h-1) по 14 бит.
List<int> webpVp8lHead(int width, int height) {
  final bits = (width - 1) | ((height - 1) << 14);
  return <int>[
    0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0,
    0x57, 0x45, 0x42, 0x50,
    0x56, 0x50, 0x38, 0x4C, // 'VP8L'
    0x00, 0x00, 0x00, 0x00, // длина чанка
    0x2F,
    bits & 0xFF, (bits >> 8) & 0xFF,
    (bits >> 16) & 0xFF, (bits >> 24) & 0xFF,
  ];
}

/// Считать голову файла и вернуть «WxH» (null — не распознали).
String? dimsOf(List<int> head) {
  final d = mediaDimensionsFromHead(head);
  return d == null ? null : '${d.width}x${d.height}';
}

// ── Шлюз со счётчиком чтений ──────────────────────────────────────────────

class _CountingGateway extends FakeFolderGateway {
  _CountingGateway({required super.files});

  int reads = 0;
  int lastLimit = 0;

  @override
  Future<Uint8List?> readBytes(String path, int limit) {
    reads++;
    lastLimit = limit;
    return super.readBytes(path, limit);
  }
}

void main() {
  setUp(clearMediaDimensionsCache);

  group('mediaDimensionsFromHead', () {
    test('PNG — ширина и высота из IHDR', () {
      expect(dimsOf(pngHead(800, 600)), '800x600');
    });

    test('JPEG — размеры из SOF0 после APP0', () {
      expect(dimsOf(jpegHead(640, 480)), '640x480');
    });

    test('GIF — размеры из логического экрана', () {
      expect(dimsOf(gifHead(320, 200)), '320x200');
    });

    test('WebP VP8 (lossy)', () {
      expect(dimsOf(webpVp8Head(320, 240)), '320x240');
    });

    test('WebP VP8L (lossless)', () {
      expect(dimsOf(webpVp8lHead(100, 50)), '100x50');
    });

    test('WebP VP8X (расширенный)', () {
      expect(dimsOf(webpVp8xHead(4000, 3000)), '4000x3000');
    });

    test('неизвестный формат — null', () {
      expect(dimsOf(<int>[0x42, 0x4D, 0, 0, 0, 0]), isNull); // 'BM' (BMP)
      expect(dimsOf('просто текст, не картинка'.codeUnits), isNull);
      expect(dimsOf(const <int>[]), isNull);
      expect(dimsOf(const <int>[0xFF]), isNull);
    });

    test('обрезанная голова — null, а не исключение', () {
      expect(dimsOf(pngHead(800, 600).sublist(0, 12)), isNull);
      expect(dimsOf(jpegHead(640, 480).sublist(0, 9)), isNull);
      expect(dimsOf(gifHead(320, 200).sublist(0, 8)), isNull);
      expect(dimsOf(webpVp8Head(320, 240).sublist(0, 26)), isNull);
    });

    test('нулевые размеры — null', () {
      expect(dimsOf(pngHead(0, 600)), isNull);
      expect(dimsOf(gifHead(320, 0)), isNull);
    });

    test('JPEG без SOF (только EOI) — null', () {
      expect(dimsOf(<int>[0xFF, 0xD8, 0xFF, 0xD9]), isNull);
    });

    test('aspect = ширина / высота', () {
      final d = mediaDimensionsFromHead(pngHead(300, 150))!;
      expect(d.aspect, 2.0);
      expect(MediaDimensions(width: 0, height: 5).aspect, 1.0);
    });
  });

  group('MediaDimensionsReader', () {
    test('читает голову через шлюз и отдаёт размеры', () async {
      final gateway = _CountingGateway(files: {
        '/dir/a.png': pngHead(1920, 1080),
      });
      final reader = MediaDimensionsReader(gateway: gateway);

      final dims = await reader.dimensionsOf('/dir/a.png');

      expect(dims, const MediaDimensions(width: 1920, height: 1080));
      expect(gateway.reads, 1);
      expect(gateway.lastLimit, 65536); // 64 КБ головы
    });

    test('кэш на сеанс: второй запрос файл не читает', () async {
      final gateway = _CountingGateway(files: {
        '/dir/a.png': pngHead(10, 20),
      });
      final reader = MediaDimensionsReader(gateway: gateway);
      // Новый экземпляр читателя — кэш всё равно общий на сеанс.
      final other = MediaDimensionsReader(gateway: gateway);

      final first = await reader.dimensionsOf('/dir/a.png');
      final second = await other.dimensionsOf('/dir/a.png');

      expect(first, const MediaDimensions(width: 10, height: 20));
      expect(second, first);
      expect(gateway.reads, 1);
    });

    test('путь пустой — null без обращения к диску', () async {
      final gateway = _CountingGateway(files: {});
      final reader = MediaDimensionsReader(gateway: gateway);

      expect(await reader.dimensionsOf(''), isNull);
      expect(gateway.reads, 0);
    });

    test('файла нет или формат неизвестен — null', () async {
      final gateway = _CountingGateway(files: {
        '/dir/b.bmp': <int>[0x42, 0x4D, 0, 0, 0, 0],
      });
      final reader = MediaDimensionsReader(gateway: gateway);

      expect(await reader.dimensionsOf('/dir/none.png'), isNull);
      expect(await reader.dimensionsOf('/dir/b.bmp'), isNull);
    });
  });
}
