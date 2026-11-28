// ─────────────────────────────────────────────────────────────────────────
// reader_geometry_test.dart — шаг перелистывания читалки (чистая функция)
//
// Проверяем:
//   • панели нет — шаг равен высоте текста (как было);
//   • панель показана — шаг = видимая над панелью часть, с учётом нижнего
//     поля текста (панель перекрывает и его);
//   • слишком большая панель — шаг не меньше минимума;
//   • нулевая высота текста — 0 (нечего листать).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/reader/reader_geometry.dart';
import 'package:py_tasks2/ui/appearance.dart' show AppAppearance;

void main() {
  test('панели нет — шаг на весь экран', () {
    expect(
      readerPageStep(textHeight: 800, panelHeight: 0, bottomPadding: 10),
      800,
    );
  });

  test('панель показана — шаг = видимая часть (с нижним полем)', () {
    // 800 + 10 - 100 = 710: панель закрывает и нижнее поле текста.
    expect(
      readerPageStep(textHeight: 800, panelHeight: 100, bottomPadding: 10),
      710,
    );
  });

  test('тонкая панель не даёт шаг больше экрана', () {
    expect(
      readerPageStep(textHeight: 800, panelHeight: 5, bottomPadding: 10),
      800,
    );
  });

  test('огромная панель — шаг не меньше минимума', () {
    expect(
      readerPageStep(textHeight: 300, panelHeight: 290, bottomPadding: 10),
      AppAppearance.readerMinPageStep,
    );
  });

  test('нулевая высота текста — шаг 0', () {
    expect(
      readerPageStep(textHeight: 0, panelHeight: 100, bottomPadding: 10),
      0,
    );
  });
}
