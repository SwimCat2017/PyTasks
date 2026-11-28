// Проверки окна калькулятора: открывается поверх экрана, считает на
// каждый ввод, ошибка даёт пустой ответ, тап по ответу копирует его в
// буфер обмена без разделителей тысяч и показывает плашку о копировании,
// клавиши набора пишут в выражение («C» — сброс в пусто, «⌫» — стереть
// символ), удержание 2 с на поле ввода включает обзоры.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/calculator_dialog.dart';

/// Открыть окно: рисуется кнопка-«пускач», окно — по тапу.
Future<ProviderContainer> _pumpOpener(WidgetTester tester) async {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final container = ProviderContainer(
    overrides: [appDatabaseProvider.overrideWithValue(db)],
  );
  addTearDown(container.dispose);
  await container.read(appStateProvider.notifier).init();

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showCalculatorDialog(context),
                child: const Text('калькулятор'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return container;
}

Future<void> _openDialog(WidgetTester tester) async {
  await tester.tap(find.text('калькулятор'));
  await tester.pumpAndSettle();
}

String _inputText(WidgetTester tester) {
  return tester.widget<TextField>(find.byType(TextField).first).controller?.text ??
      '';
}

String _answerText(WidgetTester tester) {
  final answer = tester.widget<TextField>(find.byType(TextField).last);
  return answer.controller?.text ?? '';
}

/// Нажать клавишу набора по её подписи.
Future<void> _pressKey(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(ValueKey<String>('calcKey:$label')));
  await tester.pump();
}

void main() {
  testWidgets('окно открывается и считает выражение', (tester) async {
    await _pumpOpener(tester);
    await _openDialog(tester);

    expect(find.byType(CalculatorDialog), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));

    await tester.enterText(find.byType(TextField).first, '1234567+0');
    await tester.pump();
    expect(_answerText(tester), '1 234 567');

    await tester.enterText(find.byType(TextField).first, '2+3*4');
    await tester.pump();
    expect(_answerText(tester), '14');
  });

  testWidgets('ошибка — пустой ответ, окно живо', (tester) async {
    await _pumpOpener(tester);
    await _openDialog(tester);

    await tester.enterText(find.byType(TextField).first, '2+');
    await tester.pump();
    expect(_answerText(tester), '');

    await tester.enterText(find.byType(TextField).first, '1/0');
    await tester.pump();
    expect(_answerText(tester), '');
    expect(find.byType(CalculatorDialog), findsOneWidget);
  });

  testWidgets('тап по ответу копирует и показывает плашку о копировании',
      (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _pumpOpener(tester);
    await _openDialog(tester);

    await tester.enterText(find.byType(TextField).first, '1234567.5+0');
    await tester.pump();
    expect(_answerText(tester), '1 234 567,5');

    await tester.tap(find.byType(TextField).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final copy = calls.where((c) => c.method == 'Clipboard.setData').toList();
    expect(copy, isNotEmpty);
    expect((copy.last.arguments as Map)['text'], '1234567,5');

    // Плашка снизу: сообщение есть, потом гаснет само.
    expect(find.text('Результат скопирован в буфер'), findsOneWidget);
    await tester.pump(AppAppearance.calculatorToastDuration);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Результат скопирован в буфер'), findsNothing);
  });

  testWidgets('клавиши набора пишут выражение, «C» сбрасывает в пусто',
      (tester) async {
    await _pumpOpener(tester);
    await _openDialog(tester);

    await _pressKey(tester, '7');
    await _pressKey(tester, '×');
    await _pressKey(tester, '4');
    expect(_inputText(tester), '7*4');
    expect(_answerText(tester), '28');

    await _pressKey(tester, 'C');
    expect(_inputText(tester), '');
    expect(_answerText(tester), '');
  });

  testWidgets('«⌫» стирает последний символ', (tester) async {
    await _pumpOpener(tester);
    await _openDialog(tester);

    await tester.enterText(find.byType(TextField).first, '12+3');
    await tester.pump();
    await _pressKey(tester, '⌫');
    expect(_inputText(tester), '12+');
    expect(_answerText(tester), ''); // недописанное выражение — пусто
  });

  testWidgets('удержание 2 с на поле ввода включает обзоры', (tester) async {
    final container = await _pumpOpener(tester);
    await _openDialog(tester);

    expect(container.read(appStateProvider).reviewsEnabled, isFalse);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(TextField).first),
    );
    await tester.pump(AppAppearance.calculatorReviewsHold);
    await gesture.up();
    await tester.pumpAndSettle();

    // Обзор включён; кнопки «Обзор» в самом окне нет — она в шапке
    // главного экрана.
    expect(container.read(appStateProvider).reviewsEnabled, isTrue);
    expect(find.byType(CalculatorDialog), findsOneWidget);
    expect(find.text('Обзор'), findsNothing);
  });

  testWidgets('короткое нажатие на поле ввода обзоры не включает',
      (tester) async {
    final container = await _pumpOpener(tester);
    await _openDialog(tester);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(TextField).first),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(container.read(appStateProvider).reviewsEnabled, isFalse);
  });
}
