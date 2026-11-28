// habit_block_test.dart — блок «Привычка»: восстановление режима из
// (fn, fd), независимость чисел пресета и кастома, диалог настроек
// (строка-описание → диалог, «Сохранить»/«Отмена»), живой onChanged.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/habit/habit_config.dart';
import 'package:py_tasks2/ui/common_controls.dart';
import 'package:py_tasks2/ui/habit_block.dart';

HabitConfig boolCfg(int fn, int fd) => HabitConfig(
      type: HabitType.boolean,
      freqNum: fn,
      freqDen: fd,
      targetValue: 0,
      unit: '',
    );

HabitConfig numCfg(int fd) => HabitConfig(
      type: HabitType.numeric,
      freqNum: 1,
      freqDen: fd,
      targetValue: 8,
      unit: 'л',
    );

Future<HabitBlockState> pumpBlock(
  WidgetTester tester,
  HabitConfig? initial, {
  void Function(HabitConfig)? onChanged,
}) async {
  final key = GlobalKey<HabitBlockState>();
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: HabitBlock(key: key, initialConfig: initial, onChanged: onChanged),
    ),
  ));
  return key.currentState!;
}

void main() {
  group('восстановление из конфига', () {
    testWidgets('3 раза в 5 дней — тот же конфиг', (tester) async {
      final s = await pumpBlock(tester, boolCfg(3, 5));
      expect(s.currentConfig().freqNum, 3);
      expect(s.currentConfig().freqDen, 5);
    });

    testWidgets('1 раз в 5 дней — тот же конфиг (не 3/5)', (tester) async {
      final s = await pumpBlock(tester, boolCfg(1, 5));
      expect(s.currentConfig().freqNum, 1);
      expect(s.currentConfig().freqDen, 5);
    });

    testWidgets('каждый день — 1/1', (tester) async {
      final s = await pumpBlock(tester, boolCfg(1, 1));
      expect(s.currentConfig().freqNum, 1);
      expect(s.currentConfig().freqDen, 1);
    });

    testWidgets('раз в неделю — 1/7', (tester) async {
      final s = await pumpBlock(tester, boolCfg(1, 7));
      expect(s.currentConfig().freqNum, 1);
      expect(s.currentConfig().freqDen, 7);
    });

    testWidgets('3 раза в неделю — 3/7', (tester) async {
      final s = await pumpBlock(tester, boolCfg(3, 7));
      expect(s.currentConfig().freqNum, 3);
      expect(s.currentConfig().freqDen, 7);
    });

    testWidgets('раз в месяц — 1/30', (tester) async {
      final s = await pumpBlock(tester, boolCfg(1, 30));
      expect(s.currentConfig().freqNum, 1);
      expect(s.currentConfig().freqDen, 30);
    });

    testWidgets('5 раз в месяц — 5/30', (tester) async {
      final s = await pumpBlock(tester, boolCfg(5, 30));
      expect(s.currentConfig().freqNum, 5);
      expect(s.currentConfig().freqDen, 30);
    });

    testWidgets('измеримая каждые 5 дней — цель и единица на месте',
        (tester) async {
      final s = await pumpBlock(tester, numCfg(5));
      final c = s.currentConfig();
      expect(c.type, HabitType.numeric);
      expect(c.freqNum, 1);
      expect(c.freqDen, 5);
      expect(c.targetValue, 8);
      expect(c.unit, 'л');
    });

    testWidgets('измеримая раз в неделю — 1/7', (tester) async {
      final s = await pumpBlock(tester, numCfg(7));
      expect(s.currentConfig().freqNum, 1);
      expect(s.currentConfig().freqDen, 7);
    });

    testWidgets('без конфига — boolean, каждый день', (tester) async {
      final s = await pumpBlock(tester, null);
      final c = s.currentConfig();
      expect(c.type, HabitType.boolean);
      expect(c.freqNum, 1);
      expect(c.freqDen, 1);
    });
  });

  group('независимость пресета и кастома', () {
    testWidgets('утечка: 3/5 → пресет «неделю» = 1/7 (не 3/7)',
        (tester) async {
      final s = await pumpBlock(tester, boolCfg(3, 5));
      // Настройки — в диалоге: открыть строкой-описанием.
      await tester.tap(find.byKey(const ValueKey('habit_summary_row')));
      await tester.pumpAndSettle();
      // Радио «Каждый …» — последняя из непроверенных точек (первая —
      // тип «Измеримая»).
      await tester.tap(find.byIcon(Icons.radio_button_off).last);
      await tester.pump();
      // Период «неделю» в выпадающем списке.
      await tester.tap(find.byType(CompactDropdown<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('неделю').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      final c = s.currentConfig();
      expect(c.freqNum, 1);
      expect(c.freqDen, 7);
    });

    testWidgets('пресет «день» из кастома: 3/5 → 1/1', (tester) async {
      final s = await pumpBlock(tester, boolCfg(3, 5));
      await tester.tap(find.byKey(const ValueKey('habit_summary_row')));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.radio_button_off).last);
      await tester.pump();
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      final c = s.currentConfig();
      expect(c.freqNum, 1);
      expect(c.freqDen, 1);
    });

    testWidgets('обратно в кастом — свои числа (3/5)', (tester) async {
      final s = await pumpBlock(tester, boolCfg(3, 5));
      await tester.tap(find.byKey(const ValueKey('habit_summary_row')));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.radio_button_off).last);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.radio_button_off).last);
      await tester.pump();
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      final c = s.currentConfig();
      expect(c.freqNum, 3);
      expect(c.freqDen, 5);
    });

    testWidgets('onChanged: смена типа сообщает конфиг', (tester) async {
      final got = <HabitConfig>[];
      await pumpBlock(tester, null, onChanged: got.add);
      expect(got, isEmpty);
      await tester.tap(find.byKey(const ValueKey('habit_summary_row')));
      await tester.pumpAndSettle();
      // Радио «Измеримая» — первая непроверенная точка.
      await tester.tap(find.byIcon(Icons.radio_button_off).first);
      await tester.pump();
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      expect(got, isNotEmpty);
      expect(got.last.type, HabitType.numeric);
    });

    testWidgets('onChanged: переключение режима частоты', (tester) async {
      final got = <HabitConfig>[];
      await pumpBlock(tester, boolCfg(3, 5), onChanged: got.add);
      await tester.tap(find.byKey(const ValueKey('habit_summary_row')));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.radio_button_off).last);
      await tester.pump();
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      expect(got.last.freqNum, 1);
      expect(got.last.freqDen, 1);
    });
  });

  group('диалог настроек', () {
    testWidgets('строка-описание вместо панели: текст и шеврон',
        (tester) async {
      await pumpBlock(tester, boolCfg(3, 7));
      expect(find.text('Да/Нет · 3 раза в неделю'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      // Панель параметров свёрнута в диалог — контролов на экране нет.
      expect(find.byType(CompactDropdown<String>), findsNothing);
      expect(find.byIcon(Icons.radio_button_off), findsNothing);
    });

    testWidgets('Отмена — конфиг не меняется, onChanged молчит',
        (tester) async {
      final got = <HabitConfig>[];
      final s = await pumpBlock(tester, boolCfg(3, 5), onChanged: got.add);
      await tester.tap(find.byKey(const ValueKey('habit_summary_row')));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.radio_button_off).last);
      await tester.pump();
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      expect(got, isEmpty);
      expect(s.currentConfig().freqNum, 3);
      expect(s.currentConfig().freqDen, 5);
    });

    testWidgets('Сохранить: цель и единица измеримой приезжают целиком',
        (tester) async {
      final s = await pumpBlock(tester, numCfg(5));
      await tester.tap(find.byKey(const ValueKey('habit_summary_row')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      final c = s.currentConfig();
      expect(c.type, HabitType.numeric);
      expect(c.targetValue, 8);
      expect(c.unit, 'л');
    });
  });
}