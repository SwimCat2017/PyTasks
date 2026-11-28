// Проверки диалога фильтра обзоров: начальные значения из настроек,
// сохранение изменённых галочек и чисел, отмена без изменений.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/review/review_filter.dart';
import 'package:py_tasks2/ui/review_filter_dialog.dart';

void main() {
  const types = [
    ReviewFilterTypeOption(uuid: 't1', name: 'День'),
    ReviewFilterTypeOption(uuid: 't2', name: 'Год'),
  ];

  /// Открыть диалог кнопкой-обёрткой; результат отдаётся в [onResult]
  /// после закрытия диалога.
  Future<void> openDialog(
    WidgetTester tester,
    ReviewFilter filter,
    void Function(ReviewFilter?) onResult,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                onResult(
                  await showReviewFilterDialog(
                    context: context,
                    filter: filter,
                    types: types,
                  ),
                );
              },
              child: const Text('открыть'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();
  }

  List<bool?> checkboxValues(WidgetTester tester) => [
    for (final box in tester.widgetList<Checkbox>(find.byType(Checkbox)))
      box.value,
  ];

  testWidgets('показывает сохранённые значения', (tester) async {
    const saved = ReviewFilter(
      enabled: true,
      typeUuids: {'t1'},
      week: true,
      month: false,
      year: true,
      daysBefore: 3,
      daysAfter: 5,
    );

    await openDialog(tester, saved, (_) {});

    final fields = tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(fields, hasLength(2));
    expect(fields[0].controller?.text, '3');
    expect(fields[1].controller?.text, '5');

    // Типы (t1, t2), затем периоды, галочка «По сроку «Прогноз»», затем
    // включённость.
    expect(
      checkboxValues(tester),
      [true, false, true, false, true, true, true],
    );
  });

  testWidgets('сохраняет снятые галочки и числа', (tester) async {
    ReviewFilter? result;
    await openDialog(
      tester,
      const ReviewFilter(typeUuids: {'t1', 't2'}),
      (r) => result = r,
    );

    await tester.tap(find.text('День')); // снять тип t1
    await tester.pump();
    await tester.tap(find.text('Неделя'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(0), '2');
    await tester.enterText(find.byType(TextField).at(1), '7');
    await tester.tap(find.text('Фильтр включен'));
    await tester.pump();
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.enabled, isTrue);
    expect(result!.typeUuids, {'t2'});
    expect(result!.week, isTrue);
    expect(result!.month, isFalse);
    expect(result!.year, isFalse);
    expect(result!.daysBefore, 2);
    expect(result!.daysAfter, 7);
    // «По сроку «Прогноз»» не трогали — осталось включённым.
    expect(result!.forecast, isTrue);
  });

  testWidgets('галочка «По сроку «Прогноз»» по умолчанию включена и снимается',
      (tester) async {
    ReviewFilter? result;
    await openDialog(
      tester,
      const ReviewFilter(typeUuids: {'t1'}),
      (r) => result = r,
    );

    // По умолчанию (в настройке поле отсутствовало) — включена.
    expect(find.text('По сроку «Прогноз»'), findsOneWidget);
    expect(checkboxValues(tester).last, isFalse); // пока выключен сам фильтр
    expect(checkboxValues(tester)[5], isTrue); // галочка срока

    await tester.tap(find.text('По сроку «Прогноз»'));
    await tester.pump();
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();

    expect(result!.forecast, isFalse);
  });

  testWidgets('пустое поле дней — ноль', (tester) async {
    ReviewFilter? result;
    await openDialog(
      tester,
      const ReviewFilter(daysBefore: 4, daysAfter: 6),
      (r) => result = r,
    );

    await tester.enterText(find.byType(TextField).at(0), '');
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();

    expect(result!.daysBefore, 0);
    expect(result!.daysAfter, 6);
  });

  testWidgets('отмена возвращает null и ничего не меняет', (tester) async {
    ReviewFilter? result;
    await openDialog(
      tester,
      const ReviewFilter(enabled: true, typeUuids: {'t1'}),
      (r) => result = r,
    );

    await tester.tap(find.text('Неделя'));
    await tester.pump();
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();

    expect(result, isNull);
  });
}
