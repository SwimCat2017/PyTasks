// ─────────────────────────────────────────────────────────────────────────
// media_dimensions.dart — пропорции картинки по голове файла
//
// Зачем: раскладка превью в строке списка (justified_preview.dart) держит
// пропорции картинок, а для этого нужны width/height ДО декода. Полный
// декод ради двух чисел — непозволительная роскошь на тысячах файлов,
// поэтому читаем голову (те же 64 КБ, что у отпечатка) и разбираем
// сигнатуры сам: PNG, JPEG, WebP (VP8/VP8L/VP8X), GIF. Неизвестный
// формат — null, раскладка подставит квадрат.
//
// Разбор — чистая функция от байтов (тесты без диска и платформы).
// Чтение — через шлюз (external_gateway.dart), дерево зависимостей то же,
// что у тумбнейлов.
//
// Кэш на сеанс: строки списка пересоздаются при прокрутке, и без общего
// кэша голова перечитывалась бы на каждую постройку. Ключ — абсолютный
// путь: переименование в течение сеанса не отслеживаем (это смена файла
// для вызывающего, а не для нас).
// ─────────────────────────────────────────────────────────────────────────

import '../debug_trace.dart'; // ВРЕМЕННО: трассировка
import '../external/external_gateway.dart' show ExternalFolderGateway;
import '../external/file_fingerprint.dart' show FileFingerprint;

/// Размеры картинки в пикселях (ширина × высота).
class MediaDimensions {
  const MediaDimensions({required this.width, required this.height});

  final int width;
  final int height;

  /// Пропорция «ширина / высота». Битые размеры — 1.0 (квадрат):
  /// лучше ровная заглушка, чем деление на ноль в раскладке.
  double get aspect => (width > 0 && height > 0) ? width / height : 1.0;

  @override
  bool operator ==(Object other) =>
      other is MediaDimensions &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() => '${width}x$height';
}

/// Сигнатура PNG: «\x89PNG\r\n\x1a\n».
const List<int> _pngSignature = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
];

/// Разобрать голову файла → размеры картинки. null — формат не
/// распознан, голова обрезана или размеры нулевые.
MediaDimensions? mediaDimensionsFromHead(List<int> head) {
  // PNG: 8 байт сигнатуры, затем IHDR (длина, 'IHDR', ширина, высота).
  if (head.length >= 24 && _startsWith(head, _pngSignature)) {
    if (!_ascii(head, 12, 'IHDR')) return null;
    return _positive(_be32(head, 16), _be32(head, 20));
  }

  // JPEG: цепочка сегментов до кадра (SOF), где и лежат размеры.
  if (head.length >= 2 && head[0] == 0xFF && head[1] == 0xD8) {
    return _jpegDimensions(head);
  }

  // WebP: контейнер RIFF/WEBP, внутри — VP8 (lossy), VP8L (lossless)
  // или VP8X (расширенный, размер холста хранится явно). Минимум здесь —
  // 16 байт (RIFF + WEBP + тип чанка); длину данных проверяет ветка.
  if (head.length >= 16 && _ascii(head, 0, 'RIFF') && _ascii(head, 8, 'WEBP')) {
    return _webpDimensions(head);
  }

  // GIF: 'GIF87a' / 'GIF89a', дальше ширина и высота экрана (LE16).
  if (head.length >= 10 &&
      (_ascii(head, 0, 'GIF87a') || _ascii(head, 0, 'GIF89a'))) {
    return _positive(_le16(head, 6), _le16(head, 8));
  }

  return null;
}

// ── JPEG ──────────────────────────────────────────────────────────────────

/// Идти по сегментам JPEG до кадра (SOF0..SOF15, кроме служебных C4/C8/CC):
/// там точная высота и ширина. Сегменты до данных сжатия короткие, голова
/// их покрывает.
MediaDimensions? _jpegDimensions(List<int> head) {
  var i = 2; // после FF D8
  while (i + 1 < head.length) {
    if (head[i] != 0xFF) {
      i++; // мусор между сегментами — пропускаем
      continue;
    }
    // Заполнители 0xFF перед маркером — обычное дело.
    var m = i + 1;
    while (m < head.length && head[m] == 0xFF) {
      m++;
    }
    if (m >= head.length) return null;
    final marker = head[m];

    // Маркеры без поля длины: SOI, TEM, рестарты (RSTn).
    if (marker == 0xD8 || marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
      i = m + 1;
      continue;
    }
    // EOI и начало сжатых данных: дальше размеров уже не будет.
    if (marker == 0xD9 || marker == 0xDA) return null;

    // Длина сегмента — 2 байта сразу за маркером, включает сама себя.
    final length = _be16(head, m + 1);
    if (length == null || length < 2) return null;

    if (_isSofMarker(marker)) {
      // маркер, длина, точность, высота, ширина
      if (m + 8 > head.length) return null;
      final height = _be16(head, m + 4);
      final width = _be16(head, m + 6);
      return _positive(width, height);
    }
    i = m + 1 + length;
  }
  return null;
}

/// SOF-маркер? C4 (DHT), C8 (JPG) и CC (DAC) делят диапазон, но кадром
/// не являются.
bool _isSofMarker(int marker) {
  if (marker < 0xC0 || marker > 0xCF) return false;
  return marker != 0xC4 && marker != 0xC8 && marker != 0xCC;
}

// ── WebP ──────────────────────────────────────────────────────────────────

/// Размеры WebP по типу чанка. Смещения от начала файла:
///   12 — четырёхсимвольный тип чанка, 16 — его длина, 20 — данные.
MediaDimensions? _webpDimensions(List<int> head) {
  // VP8X: 1 байт флагов, 3 зарезервированных, затем (ширина-1) и
  // (высота-1) по 24 бита little-endian.
  if (_ascii(head, 12, 'VP8X')) {
    if (head.length < 30) return null;
    final width = (_le24(head, 24) ?? -1) + 1;
    final height = (_le24(head, 27) ?? -1) + 1;
    return _positive(width, height);
  }

  // VP8 (lossy): 3 байта заголовка кадра, синхрокод 9D 01 2A, затем
  // ширина и высота по 16 бит LE (старшие 2 бита — масштаб).
  if (_ascii(head, 12, 'VP8 ')) {
    if (head.length < 30) return null;
    if (head[23] != 0x9D || head[24] != 0x01 || head[25] != 0x2A) return null;
    final width = (_le16(head, 26) ?? 0) & 0x3FFF;
    final height = (_le16(head, 28) ?? 0) & 0x3FFF;
    return _positive(width, height);
  }

  // VP8L (lossless): сигнатура 0x2F, дальше 14 бит (ширина-1), 14 бит
  // (высота-1), 1 бит альфы, 3 бита версии — всё в одном LE32.
  if (_ascii(head, 12, 'VP8L')) {
    if (head.length < 25) return null;
    if (head[20] != 0x2F) return null;
    final bits = _le32(head, 21);
    if (bits == null) return null;
    final width = (bits & 0x3FFF) + 1;
    final height = ((bits >> 14) & 0x3FFF) + 1;
    return _positive(width, height);
  }

  return null;
}

// ── Низкоуровневые чтения (без RangeError: обрезанная голова — null) ──────

bool _startsWith(List<int> bytes, List<int> prefix) {
  if (bytes.length < prefix.length) return false;
  for (var i = 0; i < prefix.length; i++) {
    if (bytes[i] != prefix[i]) return false;
  }
  return true;
}

bool _ascii(List<int> bytes, int at, String text) {
  if (at < 0 || at + text.length > bytes.length) return false;
  for (var i = 0; i < text.length; i++) {
    if (bytes[at + i] != text.codeUnitAt(i)) return false;
  }
  return true;
}

int? _be16(List<int> bytes, int at) {
  if (at < 0 || at + 2 > bytes.length) return null;
  return (bytes[at] << 8) | bytes[at + 1];
}

int? _be32(List<int> bytes, int at) {
  if (at < 0 || at + 4 > bytes.length) return null;
  return (bytes[at] << 24) |
      (bytes[at + 1] << 16) |
      (bytes[at + 2] << 8) |
      bytes[at + 3];
}

int? _le16(List<int> bytes, int at) {
  if (at < 0 || at + 2 > bytes.length) return null;
  return bytes[at] | (bytes[at + 1] << 8);
}

int? _le24(List<int> bytes, int at) {
  if (at < 0 || at + 3 > bytes.length) return null;
  return bytes[at] | (bytes[at + 1] << 8) | (bytes[at + 2] << 16);
}

int? _le32(List<int> bytes, int at) {
  if (at < 0 || at + 4 > bytes.length) return null;
  return bytes[at] |
      (bytes[at + 1] << 8) |
      (bytes[at + 2] << 16) |
      (bytes[at + 3] << 24);
}

/// Собрать размеры, отбросив нулевые/битые (делить на них нельзя).
MediaDimensions? _positive(int? width, int? height) {
  if (width == null || height == null) return null;
  if (width <= 0 || height <= 0) return null;
  return MediaDimensions(width: width, height: height);
}

// ── Чтение головы и кэш на сеанс ──────────────────────────────────────────

/// Кэш на сеанс: абсолютный путь → размеры (Future, чтобы два одновременных
/// запроса одного файла не читали его дважды).
final Map<String, Future<MediaDimensions?>> _sessionCache =
    <String, Future<MediaDimensions?>>{};

/// Сбросить кэш (тесты; и если понадобится «перечитать» на ходу).
void clearMediaDimensionsCache() => _sessionCache.clear();

/// Читает голову файла через шлюз и разбирает её. Экземпляр можно держать
/// в State строки: кэш общий на сеанс, а не на экземпляр, поэтому
/// пересоздание строки при прокрутке чтений не добавляет.
class MediaDimensionsReader {
  MediaDimensionsReader({
    required this.gateway,
    this.headBytes = FileFingerprint.headBytes,
  });

  /// Шлюз к внешним папкам (реальный или фейковый в тестах).
  final ExternalFolderGateway gateway;

  /// Сколько байтов головы читать. Те же 64 КБ, что и у отпечатка:
  /// больше прошивки не нужно ни одному из поддерживаемых форматов.
  final int headBytes;

  /// Размеры картинки по абсолютному пути. null — файла нет / не читается /
  /// формат не распознан. Пустой путь — null без обращения к диску.
  Future<MediaDimensions?> dimensionsOf(String absPath) {
    if (absPath.isEmpty) return Future<MediaDimensions?>.value(null);
    final cached = _sessionCache[absPath];
    if (cached != null) {
      mediaTrace.headHit++;
      return cached;
    }
    final future = _read(absPath);
    _sessionCache[absPath] = future;
    return future;
  }

  Future<MediaDimensions?> _read(String absPath) async {
    // ВРЕМЕННО: чтение головы — на больших/сетевых файлах может быть
    // заметной долей «выхода» (пропорции для раскладки превью).
    final t0 = traceNowMs();
    final head = await gateway.readBytes(absPath, headBytes);
    final ms = traceNowMs() - t0;
    mediaTrace.headReads++;
    mediaTrace.headMs += ms;
    final dims = head == null ? null : mediaDimensionsFromHead(head);
    // ВРЕМЕННО
    trace('dims', '${dims ?? 'не распознано'} ${ms}мс ($absPath)');
    return dims;
  }
}
