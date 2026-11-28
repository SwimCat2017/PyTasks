// ─────────────────────────────────────────────────────────────────────────
// media_types.dart — что считать медиа и какого оно типа
//
// Единственный источник правды о расширениях: и пикер файлов, и галерея,
// и кэш тумбнейлов спрашивают тип здесь. Списки — белые: всё, чего нет
// в них, медиа не считается (папка с .exe в галерею не попадёт).
//
// SVG сознательно НЕ включён: Flutter не декодирует его без flutter_svg,
// а тащить зависимость ради одного формата в Phase 1 не хотим.
// ─────────────────────────────────────────────────────────────────────────

/// Тип медиа-файла. Порядок не важен, но менять его нельзя без причины:
/// он используется в equals/switch по всему проекту.
/// Новые типы добавляются В КОНЕЦ: старый порядок остаётся как был.
enum MediaKind {
  image,
  video,
  audio,

  /// Документ PDF: превью — первая страница (pdfx), просмотр — этап 6.
  pdf,

  /// Файл без превью (txt, документы, архивы и т.п.). В галерею и пикер
  /// не попадает — kindOf() его не возвращает; тип есть только у
  /// закреплённых файлов: они показываются всегда, а кадра у них нет.
  file,
}

/// Классификатор расширений. Чистые функции, без I/O — тестируется без
/// диска и платформы.
class MediaTypes {
  MediaTypes._(); // утилитный класс, экземпляры не нужны

  /// Расширения — с точкой, в нижнем регистре. Сравнение — по
  /// toLowerCase(), так что «JPG» и «jpg» — одно и то же.
  static const Set<String> imageExt = {
    '.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp', '.heic', '.heif',
    '.avif',
  };
  static const Set<String> videoExt = {
    '.mp4', '.mkv', '.webm', '.mov', '.avi', '.m4v',
  };
  static const Set<String> audioExt = {
    '.mp3', '.ogg', '.wav', '.m4a', '.flac', '.opus', '.aac',
  };
  static const Set<String> pdfExt = {
    '.pdf',
  };

  /// Расширение имени файла (в нижнем регистре, с точкой). Нет точки —
  /// пустая строка. Скрытые файлы ('.DS_Store') — тоже пустая строка:
  /// у них нет «тела» перед точкой.
  static String extOf(String fileName) {
    final i = fileName.lastIndexOf('.');
    if (i <= 0 || i == fileName.length - 1) return '';
    return fileName.substring(i).toLowerCase();
  }

  /// Тип медиа по имени файла; null — не медиа (или скрытый/без
  /// расширения). Это ГЛАВНЫЙ вход для пикера и галереи.
  static MediaKind? kindOf(String fileName) {
    final e = extOf(fileName);
    if (e.isEmpty) return null;
    if (imageExt.contains(e)) return MediaKind.image;
    if (videoExt.contains(e)) return MediaKind.video;
    if (audioExt.contains(e)) return MediaKind.audio;
    if (pdfExt.contains(e)) return MediaKind.pdf;
    return null;
  }

  /// Короткая проверка «это медиа?» — без уточнения типа.
  static bool isMedia(String fileName) => kindOf(fileName) != null;
}