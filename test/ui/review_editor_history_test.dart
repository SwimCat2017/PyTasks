// Проверки локальной истории редактора обзора: шаг создаётся только на
// реальное изменение, отмена/повтор возвращают снимки, новое действие
// выбрасывает «повтор».

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/ui/review_editor_history.dart';

void main() {
  ReviewEditorSnapshot snap({
    DateTime? date,
    String? typeUuid = 'тип',
    List<ReviewEditorBlockSnapshot> blocks = const [],
    int? selected,
  }) {
    return ReviewEditorSnapshot(
      date: date ?? DateTime(2026, 11, 27),
      typeUuid: typeUuid,
      blocks: blocks,
      selectedBlock: selected,
    );
  }

  const textBlock = ReviewEditorBlockSnapshot(
    kind: 'text',
    value: 'первый',
  );
  const ratingBlock = ReviewEditorBlockSnapshot(
    kind: 'rating',
    rating: 3,
  );
  const selectedTextBlock = ReviewEditorBlockSnapshot(
    kind: 'text',
    value: 'первый',
    selected: true,
  );

  test('шаг не создаётся, если черновик не изменился', () {
    final history = ReviewEditorHistory();
    final a = snap(blocks: const [textBlock]);
    final b = snap(blocks: const [textBlock]);

    history.pushIfChanged(a, b);

    expect(history.undoDepth, 0);
    expect(history.canUndo, isFalse);
  });

  test('изменение текста, порядка, типа, даты, выделения и признака — шаги', () {
    final history = ReviewEditorHistory();
    final base = snap(blocks: const [textBlock, ratingBlock]);

    history.pushIfChanged(
      base,
      snap(
        blocks: const [
          ReviewEditorBlockSnapshot(kind: 'text', value: 'второй'),
          ratingBlock,
        ],
      ),
    );
    history.pushIfChanged(
      base,
      snap(blocks: const [ratingBlock, textBlock]),
    );
    history.pushIfChanged(base, snap(blocks: const [textBlock, ratingBlock],
        typeUuid: 'другой'));
    history.pushIfChanged(
      base,
      snap(
        blocks: const [textBlock, ratingBlock],
        date: DateTime(2026, 11, 28),
      ),
    );
    history.pushIfChanged(
      base,
      snap(blocks: const [textBlock, ratingBlock], selected: 1),
    );
    // Признак «выделен» — тоже часть черновика.
    history.pushIfChanged(
      base,
      snap(blocks: const [selectedTextBlock, ratingBlock]),
    );

    expect(history.undoDepth, 6);
    expect(history.redoDepth, 0);
  });

  test('отмена и повтор возвращают снимки и стопки', () {
    final history = ReviewEditorHistory();
    final before = snap(blocks: const [textBlock]);
    final after = snap(blocks: const [textBlock, ratingBlock]);

    history.pushIfChanged(before, after);
    expect(history.undoDepth, 1);

    final undone = history.undo(after);
    expect(undone, isNotNull);
    expect(undone!.sameAs(before), isTrue);
    expect(history.undoDepth, 0);
    expect(history.redoDepth, 1);
    expect(history.canRedo, isTrue);

    final redone = history.redo(before);
    expect(redone, isNotNull);
    expect(redone!.sameAs(after), isTrue);
    expect(history.undoDepth, 1);
    expect(history.redoDepth, 0);
  });

  test('отменять и повторять нечего — null, стопки не меняются', () {
    final history = ReviewEditorHistory();
    final current = snap();

    expect(history.undo(current), isNull);
    expect(history.redo(current), isNull);
    expect(history.canUndo, isFalse);
    expect(history.canRedo, isFalse);
  });

  test('новое действие выбрасывает стопку повтора', () {
    final history = ReviewEditorHistory();
    final a = snap(blocks: const [textBlock]);
    final b = snap(blocks: const [textBlock, ratingBlock]);
    final c = snap(blocks: const [ratingBlock]);

    history.pushIfChanged(a, b);
    history.undo(b);
    expect(history.canRedo, isTrue);

    history.pushIfChanged(a, c);

    expect(history.canRedo, isFalse);
    expect(history.undoDepth, 1);
  });
}
