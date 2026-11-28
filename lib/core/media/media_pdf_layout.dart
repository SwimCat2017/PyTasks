// ─────────────────────────────────────────────────────────────────────────
// media_pdf_layout.dart — чистая геометрия экрана PDF (этап 6 плана медиа)
//
// Экран просмотра PDF (media_pdf_screen.dart) раскладывает страницы вниз
// столбцом и умеет их увеличивать. Вся арифметика раскладки — здесь:
// ширина и высота страницы, границы зума, верхние координаты страниц в
// столбце и «какая страница сейчас видна». Функции чистые (только числа),
// поэтому покрываются тестами без pdfx, диска и виджетов.
//
// ПОВЕРХ РАЗМЕРОВ ИЗ PDFX: pdfx отдаёт размеры страницы в типографских
// пунктах (1/72 дюйма), а на экране нужна ширина в логических пикселях.
// Ширину задаёт вьюпорт (страница вписана по ширине, зум её умножает),
// высоту считаем по пропорции страницы. Нулевые/битые размеры (бывают у
// нестандартных документов) — пропорция A4: лучше показать лист, чем
// страницу нулевой высоты.
// ─────────────────────────────────────────────────────────────────────────

/// Формат A4 в пунктах — запасная пропорция страницы. Совпадает с форматом
/// по умолчанию у pdfx и с запасным размером в media_thumb_frames.dart.
const double kMediaPdfFallbackWidthPt = 595;
const double kMediaPdfFallbackHeightPt = 842;

/// Минимальный масштаб страницы: 1 — страница вписана по ширине экрана.
const double kMediaPdfMinZoom = 1;

/// Ширина страницы на экране: вьюпорт без полей, умноженный на [zoom].
/// Невалидная ширина/зум — как у «вписано по ширине»; результат никогда не
/// меньше 1, иначе страницы нулевого размера ломают прокрутку.
double mediaPdfPageWidth({
  required double viewWidth,
  required double margin,
  required double zoom,
}) {
  final m = margin.isFinite && margin > 0 ? margin : 0.0;
  final available = (viewWidth.isFinite ? viewWidth : 0.0) - m * 2;
  if (available <= 0) return 1;
  final z = zoom.isFinite && zoom > 0 ? zoom : kMediaPdfMinZoom;
  final width = available * z;
  return width < 1 ? 1.0 : width;
}

/// Высота страницы по её пропорции: ширина на экране × (высота/ширина в
/// пунктах). Битые размеры — пропорция A4, битая ширина — единица.
double mediaPdfPageHeight({
  required double pageWidth,
  required double widthPt,
  required double heightPt,
}) {
  final width = pageWidth.isFinite && pageWidth > 0 ? pageWidth : 1.0;
  final sizeOk =
      widthPt.isFinite && heightPt.isFinite && widthPt > 0 && heightPt > 0;
  final ratio = sizeOk
      ? heightPt / widthPt
      : kMediaPdfFallbackHeightPt / kMediaPdfFallbackWidthPt;
  final height = width * ratio;
  return height.isFinite && height > 0 ? height : width;
}

/// Зум, прижатый к границам [min]..[max]. Невалидные границы сводятся к
/// минимуму, мусорный зум (NaN/∞) — тоже минимум.
double mediaPdfZoomClamp(double zoom, {required double min, required double max}) {
  final lo = min.isFinite && min > 0 ? min : kMediaPdfMinZoom;
  // ∞ допустим: «уменьшению» верхняя граница не нужна.
  final hi = max.isNaN || max <= lo ? lo : max;
  if (!zoom.isFinite) return lo;
  if (zoom < lo) return lo;
  return zoom > hi ? hi : zoom;
}

/// Следующий зум кнопки «+»: шаг в процентах от текущего, не больше [max].
/// Нулевой/отрицательный шаг — минимальное увеличение (на 1%), чтобы кнопка
/// не «залипала» на месте.
double mediaPdfZoomIn(
  double zoom, {
  required int stepPercent,
  required double max,
}) {
  final base = zoom.isFinite && zoom > 0 ? zoom : kMediaPdfMinZoom;
  final step = stepPercent > 0 ? 1 + stepPercent / 100 : 1.01;
  return mediaPdfZoomClamp(base * step, min: kMediaPdfMinZoom, max: max);
}

/// Следующий зум кнопки «−»: шаг в процентах от текущего, не меньше [min].
double mediaPdfZoomOut(
  double zoom, {
  required int stepPercent,
  required double min,
}) {
  final base = zoom.isFinite && zoom > 0 ? zoom : kMediaPdfMinZoom;
  final step = stepPercent > 0 ? 1 + stepPercent / 100 : 1.01;
  return mediaPdfZoomClamp(base / step, min: min, max: double.infinity);
}

/// Верхние координаты страниц в столбце (первая — 0). Промежуток [gap]
/// между соседними страницами; после последней его нет.
List<double> mediaPdfPageTops({
  required List<double> heights,
  required double gap,
}) {
  final g = gap.isFinite && gap > 0 ? gap : 0.0;
  final tops = <double>[];
  var top = 0.0;
  for (final h in heights) {
    tops.add(top);
    top += (h.isFinite && h > 0 ? h : 0.0) + g;
  }
  return tops;
}

/// Общая высота столбца страниц: последняя страница без зазора после себя.
double mediaPdfContentHeight({
  required List<double> heights,
  required double gap,
}) {
  if (heights.isEmpty) return 0;
  final tops = mediaPdfPageTops(heights: heights, gap: gap);
  final last = heights.last;
  return tops.last + (last.isFinite && last > 0 ? last : 0.0);
}

/// Страница под координатой [offset] столбца (0-based). Пустой список — 0;
/// координата за последней страницей — последняя страница. Отрицательная
/// координата (прокрутка «выше начала») — первая.
int mediaPdfPageIndexAt({
  required List<double> tops,
  required List<double> heights,
  required double offset,
}) {
  if (tops.isEmpty) return 0;
  final y = offset.isFinite ? offset : 0.0;
  for (var i = 0; i < tops.length; i++) {
    final h = i < heights.length && heights[i].isFinite && heights[i] > 0
        ? heights[i]
        : 0.0;
    if (y < tops[i] + h) return i;
  }
  return tops.length - 1;
}

/// Страница, которая видна посередине экрана, — по ней подпись «стр. X / Y».
int mediaPdfVisiblePageIndex({
  required List<double> tops,
  required List<double> heights,
  required double scrollOffset,
  required double viewportHeight,
}) {
  final offset = (scrollOffset.isFinite ? scrollOffset : 0.0) +
      (viewportHeight.isFinite && viewportHeight > 0 ? viewportHeight / 2 : 0.0);
  return mediaPdfPageIndexAt(tops: tops, heights: heights, offset: offset);
}
