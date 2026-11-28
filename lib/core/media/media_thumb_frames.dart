// ─────────────────────────────────────────────────────────────────────────
// media_thumb_frames.dart — кадр-обложка видео и первая страница PDF
//
// У картинки кадр лежит в самом файле, а у видео и PDF его надо получить
// рендером. Оба источника отдают уже готовый JPEG — формат дискового кэша
// (media_cache.dart), поэтому дальше путь общий: кэш, корзины ширины,
// MediaThumb.
//
//   • видео — media_kit: Player + VideoController, seek на N-ю секунду,
//     Player.screenshot('image/jpeg'). Контроллер обязателен: без него у
//     mpv нет видеовыхода, и screenshot всегда возвращает null
//     (media-kit#990, ответ мейнтейнера). В дерево виджетов его выводить
//     не нужно — кадр рендерится в текстуру и снимается оттуда.
//   • PDF — pdfx: первая страница рендерится сразу в JPEG нужной ширины
//     (PdfPage.render(format: jpeg)) — второй раз кодировать нечего.
//   • аудио кадра не имеет: в сетке остаётся иконка типа (media_thumb.dart).
//
// Проигрыватель ОДИН на приложение и создаётся лениво: mpv на каждый файл —
// это сотни миллисекунд и лишняя видеотекстура. Превью генерируются в
// единственной очереди (media_thumb.dart), поэтому одновременных open на
// одном Player не бывает.
//
// Всё — с таймаутом (mediaFrameThumbTimeoutMs): превью производное, битый
// файл не должен держать очередь. Любая ошибка = null (в сетке останется
// иконка типа), наружу исключения не летят.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:typed_data' show Uint8List;

import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:media_kit/media_kit.dart'
    show Media, Player, PlayerConfiguration;
import 'package:media_kit_video/media_kit_video.dart' show VideoController;
import 'package:pdfx/pdfx.dart'
    show PdfDocument, PdfPage, PdfPageImageFormat;

import '../config.dart' show mediaFrameThumbTimeoutMs, mediaVideoThumbSeconds;
import '../debug_trace.dart'; // ВРЕМЕННО: трассировка
import 'media_thumb_source.dart' show videoThumbPositionOf;

/// Источник кадров для типов медиа, у которых кадра нет в файле.
///
/// Отдельный тип (а не функции) — чтобы тесты подменяли источник фейком и
/// не поднимали mpv/pdfium: у MediaThumb есть параметр `frames`.
abstract class MediaFrameThumbSource {
  /// Кадр-обложка видео: JPEG (размер исходного видео, ужимает вызывающий).
  /// null — файл не открылся/кадр не пришёл.
  Future<Uint8List?> videoFrame(String absPath);

  /// Первая страница PDF, отрендеренная в ширину [widthPx]: JPEG.
  /// null — документ не открылся/страница не отрендерилась.
  Future<Uint8List?> pdfFirstPage(String absPath, {required int widthPx});

  /// Освободить ресурсы (проигрыватель превью). Превью после этого не
  /// генерируются — вызывается при выходе из приложения.
  Future<void> dispose();
}

/// Общий на приложение источник кадров. Один проигрыватель на все превью.
final MediaFrameThumbSource mediaFrameThumbSource = MediaKitFrameThumbSource();

/// Реализация на media_kit (видео) и pdfx (PDF).
class MediaKitFrameThumbSource implements MediaFrameThumbSource {
  /// Проигрыватель превью. Создаётся при первом видео, живёт до dispose.
  Player? _player;

  /// Инициализация, которая ещё идёт (её ждут все заходы).
  Future<void>? _starting;

  /// Платформа не дала проигрыватель (нет libmpv, не вызван
  /// MediaKit.ensureInitialized) — больше не пробуем, показываем иконки.
  bool _unavailable = false;

  /// Источник закрыт — новые кадры не генерируем.
  bool _disposed = false;

  /// Пауза между попытками снять кадр: видеовыход отдаёт его не мгновенно
  /// после seek, первые попытки возвращают null.
  static const Duration _screenshotRetry = Duration(milliseconds: 80);

  /// Сколько ждать готовности видеовыхода при создании проигрывателя.
  static const Duration _startupTimeout = Duration(seconds: 5);

  /// Сколько ждать длительность после open: без неё не выбрать секунду
  /// кадра. Не дождались — берём кадр по конфигу как есть.
  static const Duration _durationWait = Duration(milliseconds: 600);

  /// Сколько ждать остановки проигрывателя после кадра (файл отпускаем
  /// сразу — см. videoFrame).
  static const Duration _stopTimeout = Duration(seconds: 2);

  /// Качество JPEG страницы PDF (кодирует pdfx, наш JPEG — 80).
  static const int _pdfJpegQuality = 80;

  /// Формат A4 в пунктах — запасной размер, если pdfx не отдал размеры
  /// страницы (битый/нестандартный документ).
  static const double _fallbackPageWidthPt = 595;
  static const double _fallbackPageHeightPt = 842;

  /// Ширина, если вызывающий не задал корзину (0/мусор).
  static const int _fallbackWidthPx = 256;

  @override
  Future<Uint8List?> videoFrame(String absPath) async {
    if (absPath.isEmpty || _disposed) return null;
    if (!await _ensureStarted()) return null;
    final player = _player!;
    final budget = const Duration(milliseconds: mediaFrameThumbTimeoutMs);
    final t0 = traceNowMs(); // ВРЕМЕННО: open+seek+кадр
    try {
      await player.open(Media(absPath), play: false).timeout(budget);
      final duration = await _durationOf(player);
      final position = videoThumbPositionOf(
        duration,
        seconds: mediaVideoThumbSeconds,
      );
      await player.seek(position).timeout(budget);
      final bytes = await _waitForJpeg(player, budget);
      // ВРЕМЕННО: сколько занял кадр и с какой секунды он снят.
      trace(
        'gen',
        'превью видео ${_shortName(absPath)} поз=$position '
            'кадр=${bytes?.length ?? 0}B за ${traceNowMs() - t0}мс',
      );
      return bytes;
    } catch (e) {
      // ВРЕМЕННО: причина, почему кадра нет (в сетке будет иконка типа).
      trace('gen', 'превью видео не снялось: $e (${_shortName(absPath)})');
      return null;
    } finally {
      // Файл отпускаем сразу: иначе mpv держит его открытым, и удалить /
      // переименовать последний показанный ролик на Windows не выйдет.
      // Ждём недолго: зависший stop() не должен держать очередь генерации
      // (следующий open всё равно встанет в тот же lock проигрывателя).
      try {
        await player.stop().timeout(_stopTimeout);
      } catch (_) {
        // Не остановили — медиа заменит следующий open.
      }
    }
  }

  @override
  Future<Uint8List?> pdfFirstPage(
    String absPath, {
    required int widthPx,
  }) async {
    if (absPath.isEmpty || _disposed) return null;
    final budget = const Duration(milliseconds: mediaFrameThumbTimeoutMs);
    final t0 = traceNowMs(); // ВРЕМЕННО: open+render
    // Оба объекта закрываются в finally, поэтому объявлены заранее и с
    // null: документ мог не открыться.
    PdfDocument? document = null;
    PdfPage? page = null;
    try {
      final doc = await PdfDocument.openFile(absPath).timeout(budget);
      document = doc;
      if (doc.pagesCount < 1) return null;
      final first = await doc.getPage(1).timeout(budget);
      page = first;
      // Соотношение сторон — из самой страницы (пункты), а не из превью:
      // ширину задаёт корзина, высоту считаем по пропорции.
      final sourceWidth =
          first.width > 0 ? first.width : _fallbackPageWidthPt;
      final sourceHeight =
          first.height > 0 ? first.height : _fallbackPageHeightPt;
      final targetWidth =
          widthPx > 0 ? widthPx.toDouble() : _fallbackWidthPx.toDouble();
      final targetHeight = targetWidth * sourceHeight / sourceWidth;
      final image = await first
          .render(
            width: targetWidth,
            height: targetHeight < 1 ? 1 : targetHeight,
            format: PdfPageImageFormat.jpeg,
            quality: _pdfJpegQuality,
          )
          .timeout(budget);
      final bytes = image?.bytes;
      // ВРЕМЕННО
      trace(
        'gen',
        'превью PDF ${_shortName(absPath)} '
            '${targetWidth.toInt()}x${targetHeight.toInt()} '
            '${bytes?.length ?? 0}B за ${traceNowMs() - t0}мс',
      );
      return bytes;
    } catch (e) {
      // ВРЕМЕННО: причина, почему страницы нет (в сетке будет иконка).
      trace('gen', 'превью PDF не отрендерилось: $e (${_shortName(absPath)})');
      return null;
    } finally {
      await _closeQuietly(page, document);
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    final player = _player;
    _player = null;
    if (player == null) return;
    try {
      await player.dispose();
    } catch (_) {
      // Проигрыватель уже мог быть освобождён платформой — не наша забота.
    }
  }

  // ── Внутреннее ─────────────────────────────────────────────────────────

  /// Проигрыватель создан? Инициализация одна на приложение: параллельные
  /// заходы ждут её, а не поднимают второй mpv.
  Future<bool> _ensureStarted() {
    if (_unavailable) return Future<bool>.value(false);
    if (_player != null) return Future<bool>.value(true);
    final started = _starting ??= _start();
    return started.then((_) => _player != null);
  }

  Future<void> _start() async {
    final t0 = traceNowMs(); // ВРЕМЕННО
    Player? player;
    try {
      // muted: превью не должно издавать звук даже на мгновение.
      player = Player(
        configuration: const PlayerConfiguration(title: 'PyTasks', muted: true),
      );
      // Контроллер создаёт видеовыход и текстуру; без него screenshot
      // возвращает null. Показывать Video в дереве не нужно. Ссылку не
      // держим: контроллер зарегистрирован в release проигрывателя и
      // освобождается вместе с ним.
      final controller = VideoController(player);
      // Инициализация контроллера стартует из post-frame callback: если
      // кадров приложения нет (окно скрыто, планировщик стоит), она не
      // начнётся вовсе. Просим кадр явно.
      WidgetsBinding.instance.ensureVisualUpdate();
      await controller.platform.future.timeout(_startupTimeout);
      if (_disposed) {
        await player.dispose();
        return;
      }
      _player = player;
      // ВРЕМЕННО
      trace('gen', 'превью: проигрыватель готов за ${traceNowMs() - t0}мс');
    } catch (e) {
      // ВРЕМЕННО: нет libmpv / не позвали MediaKit.ensureInitialized() /
      // платформа без видеовыхода — превью видео не будет вовсе.
      _unavailable = true;
      trace('gen', 'превью: проигрыватель недоступен — $e');
      // Проигрыватель без видеовыхода для превью бесполезен.
      try {
        await player?.dispose();
      } catch (_) {}
    }
  }

  /// Длительность открытого ролика. Приходит не мгновенно: mpv отвечает
  /// после разбора контейнера. Не дождались — нулевая (кадр по конфигу).
  Future<Duration> _durationOf(Player player) async {
    var duration = player.state.duration;
    final deadline = DateTime.now().add(_durationWait);
    while (duration <= Duration.zero && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(_screenshotRetry);
      duration = player.state.duration;
    }
    return duration;
  }

  /// Снять кадр, повторяя попытки до конца бюджета: сразу после seek
  /// видеовыход ещё не отрисовал кадр, и screenshot отвечает null.
  Future<Uint8List?> _waitForJpeg(Player player, Duration budget) async {
    final deadline = DateTime.now().add(budget);
    while (DateTime.now().isBefore(deadline)) {
      if (_disposed) return null;
      try {
        final bytes = await player.screenshot(format: 'image/jpeg');
        if (bytes != null && bytes.isNotEmpty) return bytes;
      } catch (_) {
        // Кадра ещё нет — обычное дело на первых попытках.
      }
      await Future<void>.delayed(_screenshotRetry);
    }
    return null;
  }

  /// Закрыть страницу и документ, не мешая вернуть уже готовый кадр.
  static Future<void> _closeQuietly(PdfPage? page, PdfDocument? document) async {
    try {
      if (page != null && !page.isClosed) await page.close();
    } catch (_) {}
    try {
      if (document != null && !document.isClosed) await document.close();
    } catch (_) {}
  }

  // ВРЕМЕННО: имя файла без папок — лог не тонет в длинных путях.
  static String _shortName(String path) {
    final i = path.lastIndexOf(RegExp(r'[\\/]'));
    return i < 0 ? path : path.substring(i + 1);
  }
}
