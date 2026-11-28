// ─────────────────────────────────────────────────────────────────────────
// media_pdf_source_test.dart — модель открытого PDF (этап 6)
//
// Проверяем только чистую часть источника: как документ отдаёт размер
// страницы, пока pdfx ещё не назвал настоящий. Сам рендер требует pdfium —
// он на тестовом хосте не поднимается, экран подменяет источник фейком
// (test/ui/media/media_pdf_screen_test.dart).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/media/media_pdf_source.dart'
    show MediaPdfDocument, MediaPdfPageSize;

void main() {
  const a4 = MediaPdfPageSize(widthPt: 595, heightPt: 842);
  const wide = MediaPdfPageSize(widthPt: 1190, heightPt: 842);

  test('неизвестная страница — запасной A4', () {
    final doc = MediaPdfDocument(absPath: '/a.pdf', pagesCount: 3);
    expect(doc.sizeOf(1).widthPt, 595);
    expect(doc.sizeOf(3).heightPt, 842);
  });

  test('формат первой страницы становится запасным', () {
    final doc = MediaPdfDocument(absPath: '/a.pdf', pagesCount: 2);
    doc.rememberFallback(wide);
    expect(doc.sizeOf(2).widthPt, 1190);
  });

  test('настоящий размер страницы важнее запасного', () {
    final doc = MediaPdfDocument(absPath: '/a.pdf', pagesCount: 2);
    doc.rememberFallback(wide);
    doc.rememberSize(2, a4);
    expect(doc.sizeOf(2).widthPt, 595);
    expect(doc.sizeOf(1).widthPt, 1190); // остальные — запасной
  });

  test('битые размеры не запоминаются', () {
    final doc = MediaPdfDocument(absPath: '/a.pdf', pagesCount: 2);
    doc.rememberFallback(const MediaPdfPageSize(widthPt: 0, heightPt: 0));
    doc.rememberSize(1, const MediaPdfPageSize(widthPt: 0, heightPt: 10));
    doc.rememberSize(0, a4); // страницы с нулём не бывает
    expect(doc.sizeOf(1).widthPt, 595);
    expect(doc.sizeOf(0).widthPt, 595);
  });
}
