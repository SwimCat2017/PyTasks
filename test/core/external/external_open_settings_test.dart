// Чистые правила текста расширений внешнего открытия: нормализация
// ввода, разбор текста (строки, «;», комментарии «-»), решение
// «открывать ли файл внешней программой».

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/external/external_open_settings.dart';

void main() {
  group('normalizeExtension', () {
    test('точка добавляется, регистр — нижний', () {
      expect(normalizeExtension('DOCX'), '.docx');
      expect(normalizeExtension('.DocX'), '.docx');
      expect(normalizeExtension('  .docx  '), '.docx');
      expect(normalizeExtension('7z'), '.7z');
      expect(normalizeExtension('.c++'), '.c++');
    });

    test('мусор не принимается', () {
      expect(normalizeExtension(''), isNull);
      expect(normalizeExtension('   '), isNull);
      expect(normalizeExtension('.'), isNull);
      expect(normalizeExtension('.tar.gz'), isNull); // две точки
      expect(normalizeExtension('a/b'), isNull);
      expect(normalizeExtension('a b'), isNull);
      expect(normalizeExtension('*.png'), isNull);
      expect(
        normalizeExtension('abcdefghijklmnopqrstuvwxyz'), // 26 знаков
        isNull,
      );
    });
  });

  group('parseExternalOpenText', () {
    test('пустой текст и пробелы — пустой список', () {
      expect(parseExternalOpenText(null), isEmpty);
      expect(parseExternalOpenText(''), isEmpty);
      expect(parseExternalOpenText('   \n\t \n'), isEmpty);
    });

    test('строки и «;» — равноправные разделители', () {
      expect(parseExternalOpenText('.docx\n.pdf'), ['.docx', '.pdf']);
      expect(parseExternalOpenText('.docx; .pdf'), ['.docx', '.pdf']);
      expect(
        parseExternalOpenText('.docx;.pdf\n.txt;.docx'),
        ['.docx', '.pdf', '.txt'],
      );
    });

    test('строка с «-» в начале — комментарий целиком', () {
      expect(
        parseExternalOpenText('- .docx; .pdf\n.txt'),
        ['.txt'],
      );
      expect(parseExternalOpenText('  - .pdf'), isEmpty);
      // «-» посреди строки — не комментарий: токен просто не расширение.
      expect(parseExternalOpenText('.pdf; - .docx'), ['.pdf']);
    });

    test('нормализация, мусор и дубликаты', () {
      expect(
        parseExternalOpenText('DOCX\n.docx\n a/b \n.pdf;'),
        ['.docx', '.pdf'],
      );
    });
  });

  group('isExternalOpenFile', () {
    test('совпадение по расширению без учёта регистра', () {
      expect(isExternalOpenFile(['.docx'], 'Письмо.DOCX'), isTrue);
      expect(isExternalOpenFile(['.docx'], 'письмо.docx'), isTrue);
      expect(isExternalOpenFile(['.docx'], 'письмо.pdf'), isFalse);
      expect(isExternalOpenFile(const [], 'письмо.docx'), isFalse);
    });

    test('файл без расширения и скрытый — никогда', () {
      expect(isExternalOpenFile(['.docx'], 'readme'), isFalse);
      expect(isExternalOpenFile(['.docx'], '.gitignore'), isFalse);
    });
  });
}
