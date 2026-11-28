// Проверки блока «Повтор»: просмотр/правка, добавление и удаление,
// окончание «после N раз» в тексте.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/recurrence/rule.dart';
import 'package:py_tasks2/ui/recurrence_block.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    List<RecurrenceRule> initial,
    void Function(List<RecurrenceRule>) onChanged,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RecurrenceBlock(initialRules: initial, onChanged: onChanged),
        ),
      ),
    );
    await tester.pump(); // кадр с начальным onChanged
  }

  testWidgets('«+ повтор» открывает правку; галочка сворачивает в просмотр',
      (tester) async {
    await pump(tester, const [], (_) {});

    await tester.tap(find.text('+ повтор'));
    await tester.pump();
    expect(find.text('ежедневно'), findsWidgets); // настройка видна

    await tester.tap(find.byIcon(Icons.check));
    await tester.pump();
    expect(find.text('ежедневно'), findsNothing); // настройка скрыта
    expect(find.text('Каждый день'), findsOneWidget); // текст правила
  });

  testWidgets('тап по тексту снова открывает правку', (tester) async {
    await pump(tester, const [], (_) {});
    await tester.tap(find.text('+ повтор'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.check));
    await tester.pump();

    await tester.tap(find.text('Каждый день'));
    await tester.pump();
    expect(find.text('ежедневно'), findsWidgets);
  });

  testWidgets('корзинка удаляет карточку', (tester) async {
    List<RecurrenceRule>? changed;
    await pump(tester, const [], (r) => changed = r);
    await tester.tap(find.text('+ повтор'));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pump();
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    expect(changed, isEmpty);
  });

  testWidgets('окончание «после N раз» появляется в тексте', (tester) async {
    await pump(tester, const [], (_) {});
    await tester.tap(find.text('+ повтор'));
    await tester.pump();

    await tester.tap(find.text('после'));
    await tester.pump();
    expect(find.text('Каждый день, всего 1 раз'), findsOneWidget);
  });
}