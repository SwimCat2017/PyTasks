// Текст ошибки внешнего открытия: каждая причина — понятное сообщение,
// код платформы — только когда он есть.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/external/external_open_result.dart';

void main() {
  test('успех: текста ошибки нет', () {
    expect(externalOpenErrorMessage(const ExternalOpenResult.opened(), 'a.txt'), '');
  });

  test('причины переводятся в сообщения с именем файла', () {
    expect(
      externalOpenErrorMessage(
        const ExternalOpenResult.failed(ExternalOpenFailure.notFound),
        'книга.txt',
      ),
      'Файл не найден: книга.txt',
    );
    expect(
      externalOpenErrorMessage(
        const ExternalOpenResult.failed(ExternalOpenFailure.noHandler),
        'док.docx',
      ),
      'Нет программы, назначенной для открытия файла: док.docx',
    );
    expect(
      externalOpenErrorMessage(
        const ExternalOpenResult.failed(ExternalOpenFailure.accessDenied),
        'файл.pdf',
      ),
      'Нет доступа к файлу: файл.pdf',
    );
    expect(
      externalOpenErrorMessage(
        const ExternalOpenResult.failed(ExternalOpenFailure.unsupportedPlatform),
        'a.txt',
      ),
      'Открытие внешней программой не поддерживается на этой платформе.',
    );
  });

  test('other: код платформы — только если он есть', () {
    expect(
      externalOpenErrorMessage(
        const ExternalOpenResult.failed(ExternalOpenFailure.other),
        'a.txt',
      ),
      'Не удалось открыть файл: a.txt',
    );
    expect(
      externalOpenErrorMessage(
        const ExternalOpenResult.failed(ExternalOpenFailure.other, code: 26),
        'a.txt',
      ),
      'Не удалось открыть файл: a.txt (код 26)',
    );
  });
}
