// Проверки содержимого карточки обзора: в карточку попадают только блоки
// с отметкой «выделен», сгруппированные по ближайшему заголовку выше;
// заголовок рисуется один раз на группу; блоки без содержимого не рисуются.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/review_repository.dart' show ReviewBlockKinds;
import 'package:py_tasks2/core/review/review_forecast.dart' show ReviewForecast;
import 'package:py_tasks2/ui/review_preview.dart';

const String headingOne = 'heading-1';
const String headingTwo = 'heading-2';

void main() {
  ReviewPreviewBlock headingBlock(String uuid) =>
      ReviewPreviewBlock(kind: ReviewBlockKinds.heading, value: uuid);

  ReviewPreviewBlock textBlock(String value, {bool selected = false}) =>
      ReviewPreviewBlock(
        kind: ReviewBlockKinds.text,
        value: value,
        selected: selected,
      );

  ReviewPreviewBlock ratingBlock(int stars, {bool selected = false}) =>
      ReviewPreviewBlock(
        kind: ReviewBlockKinds.rating,
        value: '$stars',
        selected: selected,
      );

  ReviewPreviewBlock forecastBlock({
    String top = '',
    String due = '2026-12-31',
    String bottom = '',
    int? percent,
    bool selected = false,
  }) => ReviewPreviewBlock(
    kind: ReviewBlockKinds.forecast,
    value: ReviewForecast(
      topText: top,
      dueKey: due,
      bottomText: bottom,
      percent: percent,
    ).toValue(),
    selected: selected,
  );

  List<ReviewPreviewSection> sections(
    List<ReviewPreviewBlock> blocks, {
    Map<String, String> names = const {
      headingOne: 'Введение',
      headingTwo: 'Итоги',
    },
  }) => reviewPreviewSections(
    blocks: blocks,
    headingOf: (uuid) => names[uuid],
  );

  group('разделы содержимого карточки', () {
    test('выделенные блоки делятся по ближайшему заголовку выше', () {
      final result = sections([
        headingBlock(headingOne),
        textBlock('первый', selected: true),
        textBlock('пропуск'),
        headingBlock(headingTwo),
        textBlock('второй', selected: true),
      ]);

      expect(result.length, 2);
      expect(result[0].heading, 'Введение');
      expect(result[0].blocks.map((b) => b.value).toList(), ['первый']);
      expect(result[1].heading, 'Итоги');
      expect(result[1].blocks.map((b) => b.value).toList(), ['второй']);
    });

    test('невыделенные блоки не попадают в карточку', () {
      final result = sections([
        headingBlock(headingOne),
        textBlock('обычный'),
        textBlock('выделенный', selected: true),
      ]);

      expect(result.single.blocks.map((b) => b.value).toList(), ['выделенный']);
    });

    test('заголовок без выделенных блоков не рисуется', () {
      final result = sections([
        headingBlock(headingOne),
        textBlock('обычный'),
        headingBlock(headingTwo),
        textBlock('да', selected: true),
      ]);

      expect(result.length, 1);
      expect(result.single.heading, 'Итоги');
      expect(result.single.blocks.single.value, 'да');
    });

    test('несколько блоков с одним заголовком — заголовок один', () {
      final result = sections([
        headingBlock(headingOne),
        textBlock('а', selected: true),
        ratingBlock(4, selected: true),
        textBlock('б', selected: true),
      ]);

      expect(result.length, 1);
      expect(result.single.heading, 'Введение');
      expect(result.single.blocks.length, 3);
      expect(
        result.single.blocks.map((b) => b.value).toList(),
        ['а', '4', 'б'],
      );
    });

    test('блок выше первого заголовка — раздел без подписи', () {
      final result = sections([
        textBlock('до', selected: true),
        headingBlock(headingOne),
        textBlock('после', selected: true),
      ]);

      expect(result.length, 2);
      expect(result[0].heading, isNull);
      expect(result[0].blocks.single.value, 'до');
      expect(result[1].heading, 'Введение');
      expect(result[1].blocks.single.value, 'после');
    });

    test('неизвестный заголовок не подписывается', () {
      final result = sections([
        headingBlock('нет-такого'),
        textBlock('текст', selected: true),
      ], names: const {});

      expect(result.single.heading, isNull);
      expect(result.single.blocks.single.value, 'текст');
    });

    test('пустой текст и оценка 0 не рисуются', () {
      final result = sections([
        textBlock('   ', selected: true),
        textBlock('', selected: true),
        ratingBlock(0, selected: true),
        ratingBlock(3, selected: true),
      ]);

      expect(result.single.blocks.single.value, '3');
    });

    test('всё содержимое скрыто — карточка без разделов', () {
      final result = sections([
        headingBlock(headingOne),
        textBlock('обычный'),
        ratingBlock(0, selected: true),
      ]);

      expect(result, isEmpty);
    });

    test('оценка разбирается из значения, мусор — 0', () {
      expect(ratingBlock(4).rating, 4);
      expect(
        const ReviewPreviewBlock(
          kind: ReviewBlockKinds.rating,
          value: 'x',
        ).rating,
        0,
      );
    });

    test('«Прогноз» с содержимым попадает, пустой — нет', () {
      final result = sections([
        textBlock('перед', selected: true),
        forecastBlock(due: '2026-12-31', selected: true),
        forecastBlock(top: '', due: '', bottom: '', selected: true),
        forecastBlock(top: 'скрыт', due: '2026-12-31'),
      ]);

      expect(result.single.blocks.length, 2);
      expect(result.single.blocks[0].isForecast, isFalse);
      final forecast = result.single.blocks[1].forecast!;
      expect(forecast.dueText, '31.12.2026');
    });

    test('«Прогноз» только с текстом (без срока) — содержимое есть', () {
      final result = sections([
        forecastBlock(top: 'текст', due: '', selected: true),
      ]);
      expect(result.single.blocks.single.forecast!.hasContent, isTrue);
    });
  });
}
