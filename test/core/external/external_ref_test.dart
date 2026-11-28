// Проверки нормализации ссылки на внешнюю папку и её разбора.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/external/external_ref.dart';

void main() {
  group('normalizeExternalFolder', () {
    test('null и пустое → null', () {
      expect(normalizeExternalFolder(null), isNull);
      expect(normalizeExternalFolder(''), isNull);
      expect(normalizeExternalFolder('   '), isNull);
      expect(normalizeExternalFolder('/'), isNull);
      expect(normalizeExternalFolder('\\'), isNull);
      expect(normalizeExternalFolder('///'), isNull);
    });

    test('один сегмент — алиас', () {
      expect(normalizeExternalFolder('project'), 'project');
      expect(normalizeExternalFolder('  project  '), 'project');
    });

    test('подпапки через «/»', () {
      expect(normalizeExternalFolder('project/docs'), 'project/docs');
      expect(normalizeExternalFolder('a/b/c'), 'a/b/c');
    });

    test('хвостовой и двойные слэши схлопываются', () {
      expect(normalizeExternalFolder('project/'), 'project');
      expect(normalizeExternalFolder('project//docs'), 'project/docs');
      expect(normalizeExternalFolder('/project/docs'), 'project/docs');
    });

    test('«\\» — тоже разделитель (ручной ввод с Windows)', () {
      expect(normalizeExternalFolder('project\\docs'), 'project/docs');
      expect(
        normalizeExternalFolder('project\\docs\\2026'),
        'project/docs/2026',
      );
    });

    test('сегменты чистятся от пробелов', () {
      expect(normalizeExternalFolder('project / docs'), 'project/docs');
    });

    test('«.» выбрасывается', () {
      expect(normalizeExternalFolder('project/./docs'), 'project/docs');
      expect(normalizeExternalFolder('./project'), 'project');
    });

    test('«..» — недопустимо: вверх из алиаса нельзя', () {
      expect(normalizeExternalFolder('..'), isNull);
      expect(normalizeExternalFolder('project/../docs'), isNull);
      expect(normalizeExternalFolder('docs/..'), isNull);
    });
  });

  group('splitExternalFolder', () {
    test('алиас без подпути', () {
      final parts = splitExternalFolder('project');
      expect(parts, isNotNull);
      expect(parts!.alias, 'project');
      expect(parts.sub, '');
    });

    test('алиас с подпутём', () {
      final parts = splitExternalFolder('project/docs/2026');
      expect(parts!.alias, 'project');
      expect(parts.sub, 'docs/2026');
    });

    test('нормализует перед разбором', () {
      final parts = splitExternalFolder(' project//docs/ ');
      expect(parts!.alias, 'project');
      expect(parts.sub, 'docs');
    });

    test('мусор → null', () {
      expect(splitExternalFolder(null), isNull);
      expect(splitExternalFolder(''), isNull);
      expect(splitExternalFolder('..'), isNull);
    });
  });
}