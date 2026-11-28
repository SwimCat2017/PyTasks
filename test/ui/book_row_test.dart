// Проверки строки-книги: название (правленное/имя файла), звёзды только
// залитые и только при оценке, кольцо прочитанного ВСЕГДА (0% — пустая
// дорожка) с иконкой книги в центре, тап по кольцу открывает читалку
// (тап по остальной строке — забота списка, external_row_test).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/ui/book_row.dart';

void main() {
  Widget host(BookRow row) => MaterialApp(
        home: Material(child: SingleChildScrollView(child: row)),
      );

  testWidgets('название: правленное из таблицы, звёзды справа от текста',
      (tester) async {
    await tester.pumpWidget(host(BookRow(
      fileName: 'книга.txt',
      title: 'Война и мир',
      rating: 3,
      progress: 0.42,
      onRingTap: () {},
    )));

    expect(find.text('Война и мир'), findsOneWidget);
    // Только залитые, без контурных: как в старом проекте.
    expect(find.byIcon(Icons.star), findsNWidgets(3));
    expect(find.byIcon(Icons.star_border), findsNothing);
    expect(find.byIcon(Icons.menu_book), findsOneWidget);
  });

  testWidgets('нет правленного названия — имя файла без .txt', (tester) async {
    await tester.pumpWidget(host(BookRow(
      fileName: 'книга.txt',
      rating: 0,
      progress: 0,
      onRingTap: () {},
    )));

    expect(find.text('книга'), findsOneWidget);
    // Не оценена и не читана: звёзд нет, кольцо ЕСТЬ — пустая дорожка
    // (0%), с иконкой книги в центре.
    expect(find.byIcon(Icons.star), findsNothing);
    final ring = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(ring.value, 0);
    expect(find.byIcon(Icons.menu_book), findsOneWidget);
  });

  testWidgets('начали читать — кольцо прочитанного появилось', (tester) async {
    await tester.pumpWidget(host(BookRow(
      fileName: 'книга.txt',
      rating: 0,
      progress: 0.42,
      onRingTap: () {},
    )));

    final ring = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(ring.value, closeTo(0.42, 0.001));
  });

  testWidgets('тап по кольцу открывает читалку; тап по названию — нет',
      (tester) async {
    var opened = 0;
    await tester.pumpWidget(host(BookRow(
      fileName: 'книга.txt',
      rating: 5,
      progress: 1,
      onRingTap: () => opened++,
    )));

    // Кольцо (с иконкой в центре) — своя зона тапа: сразу читалка.
    await tester.tap(find.byIcon(Icons.menu_book));
    await tester.pumpAndSettle();
    expect(opened, 1);

    // Тап по названию строка НЕ трактует: выделение/чтение — забота
    // списка (external_row), здесь только кольцо.
    await tester.tap(find.text('книга'));
    await tester.pumpAndSettle();
    expect(opened, 1);
  });
}
