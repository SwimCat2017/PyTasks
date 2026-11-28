// ─────────────────────────────────────────────────────────────────────────
// reader_geometry.dart — ЧИСТАЯ геометрия перелистывания читалки
//
// Одна функция: шаг страницы по тапу. Нужна, потому что при открытой
// панели листать «на весь экран» нельзя: то, что закрыто панелью, ещё не
// прочитано (согласовано 2026-11-27). Шаг = видимая над панелью часть
// текста; панель перекрывает и нижний отступ текста, поэтому он входит в
// видимую высоту.
//
// Без зависимостей от виджетов и БД: тесты — в test/core/reader/.
// ─────────────────────────────────────────────────────────────────────────

import '../../ui/appearance.dart' show AppAppearance;

/// Шаг страницы читалки по тапу.
///
/// • [textHeight] — высота области текста (без полей читалки);
/// • [panelHeight] — высота нижней панели, 0 — панель скрыта;
/// • [bottomPadding] — нижнее поле текста (панель перекрывает и его).
///
/// Возвращает высоту видимой части текста, но не меньше
/// [AppAppearance.readerMinPageStep] (иначе на низком окне панель
/// «съест» весь шаг) и не больше самого текста. Панели нет — шаг равен
/// высоте экрана, как было до 2026-11-27.
double readerPageStep({
  required double textHeight,
  required double panelHeight,
  double bottomPadding = 0,
  double minStep = AppAppearance.readerMinPageStep,
}) {
  if (textHeight <= 0) return 0;
  if (panelHeight <= 0) return textHeight;
  final visible = textHeight + bottomPadding - panelHeight;
  if (visible >= textHeight) return textHeight;
  if (visible < minStep) return minStep;
  return visible;
}
