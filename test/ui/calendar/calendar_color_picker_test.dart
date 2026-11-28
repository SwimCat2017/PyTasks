// Проверки выбора цвета слоя: у ФОНА и у ТЕКСТА свои палитры, слева
// всегда есть свотч «без цвета», и он снимает цвет.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/calendar/calendar_color_picker.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  test('палитры фона и текста: по пять цветов и подписей, наборы разные', () {
    expect(AppAppearance.calendarBackgroundColorPresets.length, 5);
    expect(AppAppearance.calendarTextColorPresets.length, 5);
    expect(AppAppearance.calendarBackgroundColorNames.length, 5);
    expect(AppAppearance.calendarTextColorNames.length, 5);

    final all = <String>[
      ...AppAppearance.calendarBackgroundColorPresets,
      ...AppAppearance.calendarTextColorPresets,
    ];
    for (final hex in all) {
      expect(RegExp(r'^#[0-9A-F]{6}$').hasMatch(hex), isTrue, reason: hex);
      expect(AppAppearance.calendarColorOf(hex), isNotNull, reason: hex);
    }

    // Ни один цвет не повторяется в двух палитрах.
    expect(
      AppAppearance.calendarBackgroundColorPresets
          .toSet()
          .intersection(AppAppearance.calendarTextColorPresets.toSet()),
      isEmpty,
    );
  });

  testWidgets('роль text — палитра текста, роль background — палитра фона',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        CalendarColorPicker(
          selected: null,
          role: CalendarColorRole.text,
          onChanged: (_) {},
        ),
      ),
    );
    expect(find.byTooltip('тёмно-коралловый'), findsOneWidget);
    expect(find.byTooltip('нежно-розовый'), findsNothing);

    await tester.pumpWidget(
      _wrap(
        CalendarColorPicker(
          selected: null,
          role: CalendarColorRole.background,
          onChanged: (_) {},
        ),
      ),
    );
    expect(find.byTooltip('нежно-розовый'), findsOneWidget);
    expect(find.byTooltip('тёмно-коралловый'), findsNothing);
  });

  testWidgets('свотч «без цвета» снимает цвет (onChanged(null))', (tester) async {
    String? picked = 'не вызывалось';
    await tester.pumpWidget(
      _wrap(
        CalendarColorPicker(
          selected: AppAppearance.calendarTextColorPresets.first,
          role: CalendarColorRole.text,
          onChanged: (String? v) => picked = v,
        ),
      ),
    );

    await tester.tap(find.byTooltip(AppAppearance.calendarColorNoneName));
    expect(picked, isNull);
  });
}
