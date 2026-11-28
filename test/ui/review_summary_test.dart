// Проверки чистой сборки «Саммари»: порядок источников (дата → тип →
// заголовки), префикс даты у текста, привязка к существующим заголовкам,
// вставка новых заголовков, блоки без заголовка после имеющихся
// «безголовых», пропуск невыделенных и пустых блоков.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/review_repository.dart' show ReviewBlockKinds;
import 'package:py_tasks2/ui/review_summary.dart';

void main() {
  ReviewSummaryBlock heading(String uuid) => ReviewSummaryBlock(
    kind: ReviewBlockKinds.heading,
    value: uuid,
  );

  ReviewSummaryBlock text(String value, {bool selected = true}) =>
      ReviewSummaryBlock(
        kind: ReviewBlockKinds.text,
        value: value,
        selected: selected,
      );

  ReviewSummaryBlock rating(int stars, {bool selected = true}) =>
      ReviewSummaryBlock(
        kind: ReviewBlockKinds.rating,
        value: '$stars',
        selected: selected,
      );

  ReviewSummaryBlock forecast({bool selected = true}) => ReviewSummaryBlock(
    kind: ReviewBlockKinds.forecast,
    value: '{"top":"прогноз","due":"2026-12-31"}',
    selected: selected,
  );

  ReviewSummarySource source(
    String dateKey,
    String typeUuid,
    List<ReviewSummaryBlock> blocks, {
    int sortId = 0,
  }) => ReviewSummarySource(
    dateKey: dateKey,
    typeUuid: typeUuid,
    blocks: blocks,
    sortId: sortId,
  );

  List<String> values(ReviewSummaryResult result) =>
      result.blocks.map((b) => b.value).toList();

  test('старые обзоры идут первыми', () {
    final result = applyReviewSummary(
      current: const [],
      sources: [
        source('2026-11-02', 't1', [text('новый')]),
        source('2026-11-01', 't1', [text('старый')]),
      ],
      typeOrder: const ['t1'],
      headingOrder: const [],
    );

    expect(values(result), ['01.11.2026 старый', '02.11.2026 новый']);
    expect(result.imported, 2);
  });

  test('в рамках даты — порядок типов из настроек', () {
    final result = applyReviewSummary(
      current: const [],
      sources: [
        source('2026-11-01', 't2', [text('второй тип')]),
        source('2026-11-01', 't1', [text('первый тип')]),
      ],
      typeOrder: const ['t1', 't2'],
      headingOrder: const [],
    );

    expect(values(result), ['01.11.2026 первый тип', '01.11.2026 второй тип']);
  });

  test('внутри обзора — порядок заголовков, без заголовка первым', () {
    final result = applyReviewSummary(
      current: const [],
      sources: [
        source('2026-11-01', 't1', [
          text('без заголовка'),
          heading('h2'),
          text('два'),
          heading('h1'),
          text('один'),
        ]),
      ],
      typeOrder: const ['t1'],
      headingOrder: const ['h1', 'h2'],
    );

    expect(values(result), [
      '01.11.2026 без заголовка',
      'h1',
      '01.11.2026 один',
      'h2',
      '01.11.2026 два',
    ]);
    expect(result.imported, 3);
  });

  test('существующий заголовок — блок в конец его раздела', () {
    final result = applyReviewSummary(
      current: [
        heading('h1'),
        text('свой'),
        heading('h2'),
        text('чужой раздел'),
      ],
      sources: [
        source('2026-11-01', 't1', [heading('h1'), text('импорт')]),
      ],
      typeOrder: const ['t1'],
      headingOrder: const ['h1', 'h2'],
    );

    expect(values(result), [
      'h1',
      'свой',
      '01.11.2026 импорт',
      'h2',
      'чужой раздел',
    ]);
  });

  test('нового заголовка нет — сперва заголовок, под ним блок', () {
    final result = applyReviewSummary(
      current: [text('свой')],
      sources: [
        source('2026-11-01', 't1', [heading('h1'), text('импорт')]),
      ],
      typeOrder: const ['t1'],
      headingOrder: const ['h1'],
    );

    expect(values(result), ['свой', 'h1', '01.11.2026 импорт']);
  });

  test('безголовые блоки — после уже имеющихся безголовых', () {
    final result = applyReviewSummary(
      current: [text('свой1'), text('свой2'), heading('h1'), text('раздел')],
      sources: [
        source('2026-11-01', 't1', [text('импорт')]),
      ],
      typeOrder: const ['t1'],
      headingOrder: const ['h1'],
    );

    expect(values(result), [
      'свой1',
      'свой2',
      '01.11.2026 импорт',
      'h1',
      'раздел',
    ]);
  });

  test('невыделенные и пустые блоки не переносятся', () {
    final result = applyReviewSummary(
      current: const [],
      sources: [
        source('2026-11-01', 't1', [
          text(''),
          text('   '),
          rating(0),
          text('ok'),
          text('нет отметки', selected: false),
          rating(5, selected: false),
        ]),
      ],
      typeOrder: const ['t1'],
      headingOrder: const [],
    );

    expect(values(result), ['01.11.2026 ok']);
    expect(result.imported, 1);
  });

  test('оценка копируется без даты, импорт не выделен', () {
    final result = applyReviewSummary(
      current: const [],
      sources: [
        source('2026-11-01', 't1', [
          heading('h1'),
          text('текст'),
          rating(4),
        ]),
      ],
      typeOrder: const ['t1'],
      headingOrder: const ['h1'],
    );

    expect(result.blocks.map((b) => b.kind).toList(), [
      ReviewBlockKinds.heading,
      ReviewBlockKinds.text,
      ReviewBlockKinds.rating,
    ]);
    expect(values(result), ['h1', '01.11.2026 текст', '4']);
    expect(result.blocks.every((b) => !b.selected), isTrue);
  });

  test('один заголовок из нескольких обзоров — блоки подряд по датам', () {
    final result = applyReviewSummary(
      current: const [],
      sources: [
        source('2026-11-02', 't1', [heading('h1'), text('второй')]),
        source('2026-11-01', 't1', [heading('h1'), text('первый')]),
      ],
      typeOrder: const ['t1'],
      headingOrder: const ['h1'],
    );

    expect(values(result), ['h1', '01.11.2026 первый', '02.11.2026 второй']);
  });

  test('безголовые блоки разных обзоров — по датам', () {
    final result = applyReviewSummary(
      current: [text('свой'), heading('h1')],
      sources: [
        source('2026-11-02', 't1', [text('б')]),
        source('2026-11-01', 't1', [text('а')]),
      ],
      typeOrder: const ['t1'],
      headingOrder: const ['h1'],
    );

    expect(values(result), ['свой', '01.11.2026 а', '02.11.2026 б', 'h1']);
  });

  test('неизвестный заголовок — после известных', () {
    final result = applyReviewSummary(
      current: const [],
      sources: [
        source('2026-11-01', 't1', [
          heading('hX'),
          text('чужой'),
          heading('h1'),
          text('свой'),
        ]),
      ],
      typeOrder: const ['t1'],
      headingOrder: const ['h1'],
    );

    expect(values(result), [
      'h1',
      '01.11.2026 свой',
      'hX',
      '01.11.2026 чужой',
    ]);
  });

  test('нет источников — черновик не меняется', () {
    final current = [text('свой'), heading('h1'), rating(3)];
    final result = applyReviewSummary(
      current: current,
      sources: const [],
      typeOrder: const ['t1'],
      headingOrder: const ['h1'],
    );

    expect(result.imported, 0);
    expect(result.isEmpty, isTrue);
    expect(values(result), ['свой', 'h1', '3']);
  });

  test('«Прогноз» в «Саммари» не переносится', () {
    final result = applyReviewSummary(
      current: const [],
      sources: [
        source('2026-11-01', 't1', [forecast()]),
      ],
      typeOrder: const ['t1'],
      headingOrder: const [],
    );

    expect(result.imported, 0);
    expect(result.blocks, isEmpty);
  });
}
