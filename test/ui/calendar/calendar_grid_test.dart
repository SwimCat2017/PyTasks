// Проверки сетки календаря (monthly): fillRow заполняет ровно один ряд —
// месяцев столько, сколько влезает по ширине, но не меньше одного.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/calendar/calendar_layout.dart';
import 'package:py_tasks2/core/calendar/date_key.dart';
import 'package:py_tasks2/core/calendar/task_calendar.dart';
import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/calendar/calendar_grid.dart';

final RegExp _monthTitlePattern = RegExp(
  '^(${monthFullRu.map((String name) => name[0].toUpperCase() + name.substring(1)).join('|')}) \\d{4}\$',
);

Finder _monthTitles() => find.byWidgetPredicate(
  (Widget w) => w is Text && _monthTitlePattern.hasMatch(w.data ?? ''),
);

Widget _host(double width, Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  );
}

void main() {
  testWidgets('fillRow: месяцев ровно по ширине, все в одном ряду', (
    tester,
  ) async {
    const double width = 700;
    await tester.pumpWidget(
      _host(
        width,
        const CalendarGrid(
          mode: CalendarMode.month,
          periodsBack: 0,
          periodsForward: 0,
          fillRow: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final int expected = monthColumnsFit(
      width: width - AppAppearance.calendarNavWidth,
      minBlockWidth: AppAppearance.calendarMonthBlockMinWidth,
      gap: AppAppearance.calendarMonthGap,
    );
    expect(expected, greaterThan(1));

    final Finder titles = _monthTitles();
    expect(titles, findsNWidgets(expected));

    final rows = <double>{
      for (var i = 0; i < expected; i++) tester.getTopLeft(titles.at(i)).dy,
    };
    expect(rows.length, 1); // все месяцы — в одном ряду
  });

  testWidgets('fillRow на узком экране — один месяц', (tester) async {
    await tester.pumpWidget(
      _host(
        120,
        const CalendarGrid(
          mode: CalendarMode.month,
          periodsBack: 0,
          periodsForward: 0,
          fillRow: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(_monthTitles(), findsOneWidget);
  });

  testWidgets('без fillRow — заданные периоды, даже если место есть', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        1200,
        const CalendarGrid(
          mode: CalendarMode.month,
          periodsBack: 0,
          periodsForward: 1,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(_monthTitles(), findsNWidgets(2));
  });
}
