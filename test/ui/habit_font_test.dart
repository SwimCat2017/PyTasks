// Подписи графиков привычек рисуются TextPainter'ом — он не наследует
// шрифт темы. Проверяем, что диаграмма «История» передаёт в painter
// выбранный шрифт программы (по умолчанию — AppAppearance.appFontFamily).

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/habit/habit_config.dart';
import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/habit_bars.dart';

const HabitConfig _habit = HabitConfig(
  type: HabitType.boolean,
  freqNum: 1,
  freqDen: 1,
);

Note _note() {
  final dt = DateTime.utc(2026, 1, 1);
  return Note(
    id: 1,
    uuid: Uint8List(16),
    parentId: null,
    sortKey: 'V',
    title: 'Привычка',
    content: '',
    createdAt: dt,
    updatedAt: dt,
    deletedAt: null,
    doneAt: null,
    version: 1,
  );
}

Future<void> _pumpChart(WidgetTester tester, {String? fontFamily}) async {
  final chart = HabitBarsChart(
    note: _note(),
    habit: _habit,
    marks: const <HabitMark>[],
    fontFamily: fontFamily ?? AppAppearance.appFontFamily,
  );
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: chart)),
  );
}

/// Шрифт из painter'а диаграммы. Класс painter'а приватный, поле
/// читаем динамически.
String? _painterFont(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byKey(const ValueKey('habit_bars_chart')),
      matching: find.byType(CustomPaint),
    ),
  );
  return (paint.painter as dynamic).fontFamily as String?;
}

void main() {
  testWidgets('по умолчанию подписи рисуются шрифтом программы',
      (tester) async {
    await _pumpChart(tester);
    expect(_painterFont(tester), AppAppearance.appFontFamily);
    expect(_painterFont(tester), AppAppearance.tiktokSansFontFamily);
  });

  testWidgets('выбранный шрифт доходит до painter', (tester) async {
    await _pumpChart(tester, fontFamily: AppAppearance.golosTextFontFamily);
    expect(_painterFont(tester), AppAppearance.golosTextFontFamily);
  });
}
