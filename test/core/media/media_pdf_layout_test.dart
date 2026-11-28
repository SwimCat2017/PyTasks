// ─────────────────────────────────────────────────────────────────────────
// media_pdf_layout_test.dart — чистая геометрия экрана PDF (этап 6)
//
// Проверяем то, от чего зависит раскладка страниц: ширину/высоту страницы,
// границы и шаги зума, верхние координаты страниц в столбце и «какая
// страница видна». Pdfx, диск и виджеты не нужны — только числа.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/media/media_pdf_layout.dart';

void main() {
  group('страница: ширина и высота', () {
    test('без зума страница вписана по ширине вьюпорта без полей', () {
      expect(
        mediaPdfPageWidth(viewWidth: 800, margin: 8, zoom: 1),
        closeTo(784, 1e-9),
      );
    });

    test('зум умножает ширину страницы', () {
      expect(
        mediaPdfPageWidth(viewWidth: 800, margin: 8, zoom: 2),
        closeTo(1568, 1e-9),
      );
    });

    test('мусорный зум считается «по ширине»', () {
      expect(
        mediaPdfPageWidth(viewWidth: 800, margin: 8, zoom: double.nan),
        closeTo(784, 1e-9),
      );
      expect(
        mediaPdfPageWidth(viewWidth: 800, margin: 8, zoom: 0),
        closeTo(784, 1e-9),
      );
    });

    test('вырожденный вьюпорт даёт ширину не меньше единицы', () {
      expect(mediaPdfPageWidth(viewWidth: 4, margin: 8, zoom: 1), 1);
      expect(
        mediaPdfPageWidth(viewWidth: double.nan, margin: 8, zoom: 1),
        1,
      );
    });

    test('высота — по пропорции страницы', () {
      expect(
        mediaPdfPageHeight(pageWidth: 595, widthPt: 595, heightPt: 842),
        closeTo(842, 1e-9),
      );
      expect(
        mediaPdfPageHeight(pageWidth: 100, widthPt: 200, heightPt: 100),
        closeTo(50, 1e-9),
      );
    });

    test('битые размеры страницы — запасная пропорция A4', () {
      expect(
        mediaPdfPageHeight(pageWidth: 595, widthPt: 0, heightPt: 0),
        closeTo(842, 1e-9),
      );
      expect(
        mediaPdfPageHeight(
          pageWidth: 595,
          widthPt: double.nan,
          heightPt: double.infinity,
        ),
        closeTo(842, 1e-9),
      );
    });

    test('битая ширина не даёт NaN в высоте', () {
      final height = mediaPdfPageHeight(
        pageWidth: double.nan,
        widthPt: 595,
        heightPt: 842,
      );
      expect(height.isFinite, isTrue);
      expect(height, greaterThan(0));
    });
  });

  group('зум', () {
    test('прижимается к границам, мусор — к минимуму', () {
      expect(mediaPdfZoomClamp(0.2, min: 1, max: 4), 1);
      expect(mediaPdfZoomClamp(9, min: 1, max: 4), 4);
      expect(mediaPdfZoomClamp(2, min: 1, max: 4), 2);
      expect(mediaPdfZoomClamp(double.nan, min: 1, max: 4), 1);
    });

    test('шаг «+» — проценты от текущего, не больше максимума', () {
      expect(mediaPdfZoomIn(1, stepPercent: 25, max: 4), closeTo(1.25, 1e-9));
      expect(mediaPdfZoomIn(3.9, stepPercent: 25, max: 4), 4);
      // Мусорный зум считается «по ширине», шаг — обычный.
      expect(
        mediaPdfZoomIn(double.nan, stepPercent: 25, max: 4),
        closeTo(1.25, 1e-9),
      );
    });

    test('шаг «−» — не меньше минимума', () {
      expect(mediaPdfZoomOut(4, stepPercent: 25, min: 1), closeTo(3.2, 1e-9));
      expect(mediaPdfZoomOut(1.1, stepPercent: 25, min: 1), 1);
    });
  });

  group('столбец страниц', () {
    test('верхние координаты — по высотам с зазором', () {
      expect(
        mediaPdfPageTops(heights: [10, 20, 5], gap: 2),
        [0, 12, 34],
      );
    });

    test('битые высоты не двигают столбец', () {
      expect(mediaPdfPageTops(heights: [double.nan, 10], gap: 0), [0, 0]);
    });

    test('общая высота — без зазора после последней страницы', () {
      expect(mediaPdfContentHeight(heights: [10, 20], gap: 2), 32);
      expect(mediaPdfContentHeight(heights: const [], gap: 2), 0);
    });

    test('видимая страница — та, что на середине экрана', () {
      const heights = <double>[100, 100, 100];
      final tops = mediaPdfPageTops(heights: heights, gap: 0);
      expect(
        mediaPdfVisiblePageIndex(
          tops: tops,
          heights: heights,
          scrollOffset: 0,
          viewportHeight: 100,
        ),
        0,
      );
      expect(
        mediaPdfVisiblePageIndex(
          tops: tops,
          heights: heights,
          scrollOffset: 90,
          viewportHeight: 100,
        ),
        1,
      );
      // Прокрутили дальше конца — подпись остаётся на последней странице.
      expect(
        mediaPdfVisiblePageIndex(
          tops: tops,
          heights: heights,
          scrollOffset: 1000,
          viewportHeight: 100,
        ),
        2,
      );
    });

    test('индекс вне столбца прижимается к краям', () {
      const heights = <double>[50, 50];
      final tops = mediaPdfPageTops(heights: heights, gap: 0);
      expect(
        mediaPdfPageIndexAt(tops: tops, heights: heights, offset: -100),
        0,
      );
      expect(
        mediaPdfPageIndexAt(tops: tops, heights: heights, offset: 1000),
        1,
      );
      expect(
        mediaPdfPageIndexAt(tops: const [], heights: const [], offset: 5),
        0,
      );
    });
  });
}
