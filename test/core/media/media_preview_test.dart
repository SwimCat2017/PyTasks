import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/media/media_preview.dart';

void main() {
  group('merge', () {
    test('все null — берём глобальное', () {
      const g = MediaPreviewOverride(cols: 2, rows: 1, height: 60,
        showInList: true);
      const l = MediaPreviewOverride();
      final r = l.merge(g);
      expect(r.cols, 2);
      expect(r.rows, 1);
      expect(r.height, 60);
      expect(r.showInList, true);
    });

    test('частичное переопределение', () {
      const g = MediaPreviewOverride(cols: 2, rows: 1, height: 60);
      const l = MediaPreviewOverride(cols: 4, showInList: false);
      final r = l.merge(g);
      expect(r.cols, 4);
      expect(r.rows, 1);
      expect(r.height, 60);
      expect(r.showInList, false);
    });

    test('кламп диапазонов', () {
      const g = MediaPreviewOverride();
      const l = MediaPreviewOverride(cols: 100, rows: 0, height: 5);
      final r = l.merge(g);
      expect(r.cols, 6);
      expect(r.rows, 1);
      expect(r.height, 30);
    });
  });

  group('parse/encode', () {
    test('encode → parse: обратная совместимость', () {
      const o = MediaPreviewOverride(cols: 3, rows: 2, height: 80,
        showInList: false);
      final json = encodePreviewOverride(o);
      final back = parsePreviewOverride(json);
      expect(back.cols, 3);
      expect(back.rows, 2);
      expect(back.height, 80);
      expect(back.showInList, false);
    });

    test('null и мусор — пусто', () {
      expect(parsePreviewOverride(null).isEmpty, isTrue);
      expect(parsePreviewOverride('').isEmpty, isTrue);
      expect(parsePreviewOverride('{bad').isEmpty, isTrue);
      expect(parsePreviewOverride('42').isEmpty, isTrue);
    });

    test('отдельные битые поля игнорируются', () {
      final r = parsePreviewOverride('{"cols": "x", "rows": 2}');
      expect(r.cols, isNull);
      expect(r.rows, 2);
    });

    test('encode пустого — "{}"', () {
      expect(encodePreviewOverride(const MediaPreviewOverride()), '{}');
    });

    test('isEmpty', () {
      expect(const MediaPreviewOverride().isEmpty, isTrue);
      expect(const MediaPreviewOverride(cols: 2).isEmpty, isFalse);
    });
  });
}