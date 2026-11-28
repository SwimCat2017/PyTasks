// Проверки модели блока «Прогноз»: JSON-кодек значения, терпимое чтение,
// просрочка (срок ≤ сегодня и пустой процент) и строгая проверка для
// сохранения (срок обязателен, процент 0–100 или пусто).

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/review/review_forecast.dart';

void main() {
  group('JSON-кодек значения', () {
    test('все поля сохраняются и читаются обратно', () {
      final forecast = ReviewForecast(
        topText: 'Снизить вес',
        dueKey: '2026-12-31',
        bottomText: 'План на квартал',
        percent: 40,
      );

      final read = ReviewForecast.fromValue(forecast.toValue());

      expect(read.topText, 'Снизить вес');
      expect(read.dueKey, '2026-12-31');
      expect(read.bottomText, 'План на квартал');
      expect(read.percent, 40);
      expect(read.due, DateTime(2026, 12, 31));
      expect(read.dueText, '31.12.2026');
    });

    test('пустой процент остаётся пустым', () {
      final read = ReviewForecast.fromValue(
        const ReviewForecast(dueKey: '2026-12-31').toValue(),
      );
      expect(read.percent, isNull);
    });

    test('пустое значение — пустой блок', () {
      final read = ReviewForecast.fromValue('');
      expect(read.topText, isEmpty);
      expect(read.dueKey, isEmpty);
      expect(read.bottomText, isEmpty);
      expect(read.percent, isNull);
      expect(read.hasContent, isFalse);
    });

    test('не JSON — вся строка считается верхним текстом', () {
      final read = ReviewForecast.fromValue('просто текст');
      expect(read.topText, 'просто текст');
      expect(read.dueKey, isEmpty);
      expect(read.hasContent, isTrue);
    });

    test('мусор в отдельных полях не роняет разбор', () {
      final read = ReviewForecast.fromValue(
        '{"top":5,"due":null,"bottom":[],"percent":"много"}',
      );
      expect(read.topText, isEmpty);
      expect(read.dueKey, isEmpty);
      expect(read.bottomText, isEmpty);
      expect(read.percent, isNull);
    });

    test('процент вне пределов читается как пусто', () {
      expect(
        ReviewForecast.fromValue('{"due":"2026-12-31","percent":101}').percent,
        isNull,
      );
      expect(
        ReviewForecast.fromValue('{"due":"2026-12-31","percent":-1}').percent,
        isNull,
      );
      expect(
        ReviewForecast.fromValue('{"due":"2026-12-31","percent":"55"}').percent,
        55,
      );
    });

    test('испорченный срок датой не считается', () {
      expect(ReviewForecast.fromValue('{"due":"2026-02-30"}').due, isNull);
      expect(ReviewForecast.fromValue('{"due":"2026-02-30"}').dueText, isEmpty);
    });
  });

  group('Содержимое и просрочка', () {
    final today = DateTime(2026, 11, 28);

    test('содержимым считаются тексты или срок', () {
      expect(const ReviewForecast().hasContent, isFalse);
      expect(const ReviewForecast(topText: 'а').hasContent, isTrue);
      expect(const ReviewForecast(bottomText: 'б').hasContent, isTrue);
      expect(const ReviewForecast(dueKey: '2026-12-31').hasContent, isTrue);
      expect(const ReviewForecast(topText: '   ').hasContent, isFalse);
    });

    test('срок в прошлом при пустом проценте — просрочен', () {
      const forecast = ReviewForecast(dueKey: '2026-11-27');
      expect(forecast.isOverdue(today), isTrue);
    });

    test('срок сегодня при пустом проценте — тоже просрочен', () {
      const forecast = ReviewForecast(dueKey: '2026-11-28');
      expect(forecast.isOverdue(today), isTrue);
    });

    test('срок в будущем не просрочен', () {
      const forecast = ReviewForecast(dueKey: '2026-11-29');
      expect(forecast.isOverdue(today), isFalse);
    });

    test('заполненный процент снимает просрочку', () {
      const forecast = ReviewForecast(dueKey: '2026-11-01', percent: 0);
      expect(forecast.isOverdue(today), isFalse);
    });

    test('без срока просрочки нет', () {
      expect(const ReviewForecast(percent: null).isOverdue(today), isFalse);
    });

    test('время суток сегодняшнего дня не мешает', () {
      const forecast = ReviewForecast(dueKey: '2026-11-28');
      expect(forecast.isOverdue(DateTime(2026, 11, 28, 23, 59)), isTrue);
    });
  });

  group('Строгая проверка значения', () {
    test('правильные значения проходят', () {
      validateReviewForecastValue(
        const ReviewForecast(
          topText: 'текст',
          dueKey: '2026-12-31',
          bottomText: 'низ',
          percent: 100,
        ).toValue(),
      );
      validateReviewForecastValue(
        const ReviewForecast(dueKey: '2026-12-31').toValue(),
      );
    });

    test('срок обязателен', () {
      expect(
        () => validateReviewForecastValue(
          const ReviewForecast(topText: 'без срока').toValue(),
        ),
        throwsArgumentError,
      );
      expect(() => validateReviewForecastValue(''), throwsArgumentError);
      expect(() => validateReviewForecastValue('не json'), throwsArgumentError);
    });

    test('срок должен существовать в календаре', () {
      expect(
        () => validateReviewForecastValue('{"due":"2026-02-30"}'),
        throwsArgumentError,
      );
    });

    test('процент — пусто или целое 0–100', () {
      validateReviewForecastValue(
        '{"due":"2026-12-31","percent":null}',
      );
      validateReviewForecastValue('{"due":"2026-12-31","percent":""}');
      validateReviewForecastValue('{"due":"2026-12-31","percent":0}');
      validateReviewForecastValue('{"due":"2026-12-31","percent":"100"}');
      expect(
        () => validateReviewForecastValue('{"due":"2026-12-31","percent":101}'),
        throwsArgumentError,
      );
      expect(
        () => validateReviewForecastValue('{"due":"2026-12-31","percent":-1}'),
        throwsArgumentError,
      );
      expect(
        () =>
            validateReviewForecastValue('{"due":"2026-12-31","percent":"х"}'),
        throwsArgumentError,
      );
    });
  });
}
