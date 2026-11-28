// ─────────────────────────────────────────────────────────────────────────
// media_pdf_source.dart — страницы PDF для экрана просмотра (pdfx)
//
// Экран PDF (ui/media/media_pdf_screen.dart) не знает про pdfx: он просит
// «открой файл» и «отрендери страницу N в ширину W», а реализация на pdfx
// живёт здесь. Отдельный тип — ради тестов: pdfium на тестовом хосте не
// поднимается, экран получает фейк и проверяет раскладку без платформы.
//
// ПОЧЕМУ НЕ ГОТОВЫЕ PdfView/PdfViewPinch: PdfViewPinch бросает
// UnimplementedError на Windows (см. pdf_view_pinch.dart), а PdfView
// показывает страницы своим оформлением и без зума. Нужен один экран на
// Windows и Android в оформлении проекта, поэтому страницы рендерим сами:
// PdfDocument.openFile → PdfPage.render(PNG) → картинка в списке.
//
// ОЧЕРЕДЬ: Android не умеет рендерить страницы параллельно (документация
// pdfx), а экран может одновременно попросить несколько видимых страниц.
// Поэтому все операции со страницами идут строго по одной.
//
// ОШИБКА ЛЮБОЙ ОПЕРАЦИИ = null: битый/запароленный файл не должен ронять
// экран, на месте страницы останется заглушка.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async' show TimeoutException, unawaited;
import 'dart:io' show Platform;
import 'dart:typed_data' show Uint8List;

import 'package:pdfx/pdfx.dart' show PdfDocument, PdfPage, PdfPageImageFormat;

import '../config.dart'
    show
        mediaPdfPageTimeoutMs,
        mediaPdfRenderMaxWidthPx,
        mediaPdfRenderMinWidthPx;
import 'media_pdf_layout.dart'
    show kMediaPdfFallbackHeightPt, kMediaPdfFallbackWidthPt;

/// Размер страницы PDF в типографских пунктах (1/72 дюйма).
class MediaPdfPageSize {
  const MediaPdfPageSize({required this.widthPt, required this.heightPt});

  /// A4 — запасной размер, пока pdfx не отдал настоящий.
  static const MediaPdfPageSize a4 = MediaPdfPageSize(
    widthPt: kMediaPdfFallbackWidthPt,
    heightPt: kMediaPdfFallbackHeightPt,
  );

  final double widthPt;
  final double heightPt;

  /// Размер пригоден для расчёта пропорции (нули и NaN — нет).
  bool get isValid =>
      widthPt.isFinite &&
      heightPt.isFinite &&
      widthPt > 0 &&
      heightPt > 0;
}

/// Открытый PDF: сколько в нём страниц и какого они размера.
///
/// Размеры выясняются по ходу: надёжно известен лишь формат, полученный
/// при открытии очередной страницы. До этого — [sizeOf] отдаёт запасной
/// A4 (документы почти всегда одного формата).
class MediaPdfDocument {
  MediaPdfDocument({required this.absPath, required this.pagesCount});

  /// Абсолютный путь к файлу.
  final String absPath;

  /// Число страниц (с единицы — как в pdfx и в подписи «стр. X / Y»).
  final int pagesCount;

  final Map<int, MediaPdfPageSize> _sizes = <int, MediaPdfPageSize>{};
  MediaPdfPageSize? _fallback;

  /// Запомнить размер страницы [pageNumber] (1-based).
  void rememberSize(int pageNumber, MediaPdfPageSize size) {
    if (pageNumber < 1 || !size.isValid) return;
    _sizes[pageNumber] = size;
  }

  /// Запасной размер документа (формат первой открытой страницы).
  void rememberFallback(MediaPdfPageSize size) {
    if (size.isValid) _fallback = size;
  }

  /// Размер страницы [pageNumber] (1-based); неизвестный — запасной A4.
  MediaPdfPageSize sizeOf(int pageNumber) =>
      _sizes[pageNumber] ?? _fallback ?? MediaPdfPageSize.a4;
}

/// Источник страниц PDF для экрана просмотра.
abstract class MediaPdfSource {
  /// Открыть документ. Предыдущий при этом закрывается. null — не открылся.
  Future<MediaPdfDocument?> open(String absPath);

  /// Отрендерить страницу [pageNumber] (1-based) в ширину [widthPx]: PNG.
  /// null — страница не открылась/не отрендерилась.
  Future<Uint8List?> renderPage(int pageNumber, {required double widthPx});

  /// Закрыть открытый документ (уход с экрана).
  Future<void> close();
}

/// Реализация на pdfx: документ pdfium, страница рендерится в PNG.
class PdfxMediaPdfSource implements MediaPdfSource {
  /// Открытый документ pdfx (null — ничего не открыто).
  PdfDocument? _pdf;

  /// Описание открытого документа для экрана.
  MediaPdfDocument? _document;

  /// Хвост очереди операций со страницами: Android не рендерит страницы
  /// параллельно.
  Future<void> _tail = Future<void>.value();

  /// Поколение открытия: open/close делают его новым. Документ, который
  /// открывался, пока экран уже закрыли или сменили файл, должен закрыться
  /// сам — иначе pdfium держал бы файл в памяти до конца работы.
  int _generation = 0;

  @override
  Future<MediaPdfDocument?> open(String absPath) async {
    await close();
    if (absPath.isEmpty) return null;
    final generation = ++_generation;
    final budget = const Duration(milliseconds: mediaPdfPageTimeoutMs);
    final Future<PdfDocument> opening;
    try {
      opening = PdfDocument.openFile(absPath);
    } catch (_) {
      return null;
    }
    PdfDocument pdf;
    try {
      pdf = await opening.timeout(budget);
    } on TimeoutException {
      // Таймаут не отменяет native-вызов: документ, который откроется уже
      // после него, закрываем сами — иначе pdfium держал бы файл до конца
      // работы приложения.
      _closeLateDocument(opening);
      return null;
    } catch (_) {
      return null;
    }
    if (generation != _generation) {
      // Пока документ открывался, экран закрыли или выбрали другой файл.
      await _closeDocument(pdf);
      return null;
    }
    final document = MediaPdfDocument(
      absPath: absPath,
      pagesCount: pdf.pagesCount,
    );
    _pdf = pdf;
    _document = document;
    // Формат первой страницы — запасной для всех: у многостраничного
    // документа страницы почти всегда одного размера, а открывать каждую
    // ради размера дорого. Настоящий размер придёт с рендером страницы.
    final first = await _pageSize(pdf, 1, budget);
    if (first != null) document.rememberFallback(first);
    return document;
  }

  @override
  Future<Uint8List?> renderPage(int pageNumber, {required double widthPx}) {
    final pdf = _pdf;
    final document = _document;
    if (pdf == null || document == null) return Future<Uint8List?>.value(null);
    if (pageNumber < 1 || pageNumber > document.pagesCount) {
      return Future<Uint8List?>.value(null);
    }
    final width = _renderWidth(widthPx);
    return _enqueue(() => _renderPage(pdf, document, pageNumber, width));
  }

  @override
  Future<void> close() async {
    _generation++; // открытие «в полёте» теперь устарело
    final pdf = _pdf;
    _pdf = null;
    _document = null;
    if (pdf == null) return;
    await _enqueue(() => _closeDocument(pdf));
  }

  // ── Внутреннее ─────────────────────────────────────────────────────────

  /// Поставить операцию в очередь: следующая начнётся после предыдущей.
  /// Ошибка операции не рвёт очередь — хвост её гасит, а вызывающий видит
  /// её сам (ему возвращается будущее самой операции).
  Future<T> _enqueue<T>(Future<T> Function() job) {
    final start = _tail;
    _tail = start.then<void>((_) {}, onError: (Object error) {});
    return start.then((_) => job());
  }

  /// Ширина рендера в допустимых границах конфига (дробная на входе —
  /// допустима: pdfx сам её округлит).
  static double _renderWidth(double widthPx) {
    const lo = mediaPdfRenderMinWidthPx;
    const hi = mediaPdfRenderMaxWidthPx;
    if (!widthPx.isFinite || widthPx <= lo) return lo.toDouble();
    return widthPx >= hi ? hi.toDouble() : widthPx;
  }

  /// Открыть страницу с таймаутом. Опоздавшую (после таймаута) закрываем
  /// сами: native-вызов не отменяется, и объект иначе останется в pdfium.
  /// null — страница не открылась.
  static Future<PdfPage?> _openPage(
    PdfDocument pdf,
    int pageNumber,
    Duration budget,
  ) async {
    final Future<PdfPage> opening;
    try {
      opening = pdf.getPage(pageNumber, autoCloseAndroid: Platform.isAndroid);
    } catch (_) {
      return null;
    }
    try {
      return await opening.timeout(budget);
    } on TimeoutException {
      _closeLatePage(opening);
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Размер страницы без рендера (для формата по умолчанию).
  Future<MediaPdfPageSize?> _pageSize(
    PdfDocument pdf,
    int pageNumber,
    Duration budget,
  ) async {
    final page = await _openPage(pdf, pageNumber, budget);
    if (page == null) return null;
    try {
      final size = MediaPdfPageSize(widthPt: page.width, heightPt: page.height);
      return size.isValid ? size : null;
    } finally {
      await _closePage(page);
    }
  }

  /// Отрендерить страницу в PNG нужной ширины. Высота — по пропорции
  /// страницы, фон белый (PNG прозрачный по умолчанию, а страница PDF —
  /// лист бумаги, а не картинка на чёрном фоне).
  ///
  /// Таймаута на сам рендер нет: закрыть страницу посреди рендера нельзя,
  /// а отпускать очередь раньше времени — значит запустить второй рендер
  /// параллельно (Android этого не умеет).
  Future<Uint8List?> _renderPage(
    PdfDocument pdf,
    MediaPdfDocument document,
    int pageNumber,
    double widthPx,
  ) async {
    // Документ сменили, пока операция ждала очереди.
    if (!identical(pdf, _pdf)) return null;
    final budget = const Duration(milliseconds: mediaPdfPageTimeoutMs);
    final page = await _openPage(pdf, pageNumber, budget);
    if (page == null) return null;
    try {
      final size = MediaPdfPageSize(widthPt: page.width, heightPt: page.height);
      document.rememberSize(pageNumber, size);
      final source = size.isValid ? size : MediaPdfPageSize.a4;
      final height = widthPx * source.heightPt / source.widthPt;
      final image = await page.render(
        width: widthPx,
        height: height < 1 ? 1.0 : height,
        format: PdfPageImageFormat.png,
        backgroundColor: '#FFFFFF',
      );
      return image?.bytes;
    } catch (_) {
      return null;
    } finally {
      await _closePage(page);
    }
  }

  /// Закрыть документ, который откроется уже после таймаута.
  static void _closeLateDocument(Future<PdfDocument> opening) {
    unawaited(
      opening.then<void>(
        (pdf) => _closeDocument(pdf),
        onError: (Object error) {},
      ),
    );
  }

  /// Закрыть страницу, которая откроется уже после таймаута.
  static void _closeLatePage(Future<PdfPage> opening) {
    unawaited(
      opening.then<void>(
        (page) => _closePage(page),
        onError: (Object error) {},
      ),
    );
  }

  /// Закрыть документ, не мешая вернуть уже готовый результат.
  static Future<void> _closeDocument(PdfDocument pdf) async {
    try {
      if (!pdf.isClosed) await pdf.close();
    } catch (_) {
      // Документ уже мог закрыться сам — не наша забота.
    }
  }

  /// Закрыть страницу, не мешая вернуть уже готовый кадр. На Android с
  /// autoCloseAndroid страница закрывается после рендера сама.
  static Future<void> _closePage(PdfPage page) async {
    if (page.isClosed) return;
    try {
      await page.close();
    } catch (_) {
      // Уже закрыта — обычное дело на Android.
    }
  }
}
