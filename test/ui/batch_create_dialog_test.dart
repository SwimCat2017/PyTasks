// ─────────────────────────────────────────────────────────────────────────
// batch_create_dialog_test.dart — диалог «Добавить список задач»:
// черновик-провайдер и флаг открытости (шаг 7 глобальной горячей клавиши)
//
// Проверяется новая логика диалога:
//  • каждое изменение поля (ввод, очистка после «Добавить») пишется
//    в batchCreateDraftProvider;
//  • черновик переживает закрытие/открытие диалога (та же сессия);
//  • флаг batchCreateDialogOpenProvider: true, пока диалог открыт,
//    false после закрытия — по нему Ctrl+5 решает «открыть или закрыть»;
//  • «Добавить» создаёт задачи (полный стек на in-memory базе, как в
//    state-тестах проекта), очищает поле и черновик, диалог не закрывая.
// ─────────────────────────────────────────────────────────────────────────

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/state/batch_create_state.dart';
import 'package:py_tasks2/ui/batch_create_dialog.dart';

/// Домашний стенд: кнопка открывает диалог — как в приложении
/// (showBatchCreateDialog поверх MaterialApp без локализаций —
/// тапаем только по своим кнопкам).
Widget _harness() {
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => showBatchCreateDialog(context),
            child: const Text('открыть'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('черновик переживает закрытие; флаг открытости идёт за диалогом',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: _harness()),
    );

    // Открыли: флаг встал.
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();
    expect(container.read(batchCreateDialogOpenProvider), isTrue);

    // Печатаем: черновик синхронизируется.
    await tester.enterText(find.byType(TextField), 'первый список');
    expect(container.read(batchCreateDraftProvider), 'первый список');

    // Закрыли: флаг снят, черновик остался.
    await tester.tap(find.text('Закрыть'));
    await tester.pumpAndSettle();
    expect(container.read(batchCreateDialogOpenProvider), isFalse);
    expect(container.read(batchCreateDraftProvider), 'первый список');

    // Открыли снова: поле заполнено прошлым черновиком.
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();
    expect(container.read(batchCreateDialogOpenProvider), isTrue);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'первый список');
  });

  testWidgets('«Добавить»: задачи созданы, поле и черновик очищены, диалог открыт',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: _harness()),
    );

    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();

    // Каждая непустая строка — задача; пустые/пробельные отброшены.
    await tester.enterText(find.byType(TextField), 'а\n \nб');
    await tester.tap(find.text('Добавить'));
    await tester.pumpAndSettle();

    // Задачи в корне, в порядке текста (первая строка — первая задача).
    final rows = container.read(appStateProvider).rows;
    expect(rows.map((r) => r.note.title).toList(), ['а', 'б']);

    // Поле и черновик очищены; диалог НЕ закрылся — можно продолжать.
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, '');
    expect(container.read(batchCreateDraftProvider), '');
    expect(container.read(batchCreateDialogOpenProvider), isTrue);

    // Закрыли — флаг снят.
    await tester.tap(find.text('Закрыть'));
    await tester.pumpAndSettle();
    expect(container.read(batchCreateDialogOpenProvider), isFalse);
  });

  testWidgets('Ctrl+Enter — то же, что кнопка «Добавить»', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: _harness()),
    );

    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();

    // Фокус в поле (enterText); Ctrl держим, Enter — «применить».
    await tester.enterText(find.byType(TextField), 'первая\nвторая');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    // Задачи созданы — как по кнопке «Добавить»; поле очищено,
    // диалог остался открыт (можно вводить дальше).
    final rows = container.read(appStateProvider).rows;
    expect(rows.map((r) => r.note.title).toList(), ['первая', 'вторая']);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, '');
    expect(container.read(batchCreateDialogOpenProvider), isTrue);
  });

  // Регрессия на потерю фокуса: раньше в _add() стоял FocusNode(),
  // созданный на месте, — он забирал фокус у поля, и ввод после
  // Ctrl+Enter (или после «Добавить») уходил в никуда. Теперь в
  // TextField передаётся постоянный _focusNode, и _add() просит
  // фокус именно у него. Проверяем оба пути запуска «Добавить».
  testWidgets('фокус остаётся в поле после Ctrl+Enter и после «Добавить»',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: _harness()),
    );

    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();

    // ── Путь 1: Ctrl+Enter ──────────────────────────────────────────
    await tester.enterText(find.byType(TextField), 'первая');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    // Поле очищено (добавление сработало), фокус — в поле.
    var field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, '');
    expect(
      field.focusNode?.hasFocus,
      isTrue,
      reason: 'после Ctrl+Enter фокус должен остаться в поле',
    );

    // ── Путь 2: кнопка «Добавить» ───────────────────────────────────
    // Тап по кнопке снимает фокус с поля (кнопка focusable) —
    // _add() обязан вернуть его обратно через _focusNode.requestFocus().
    await tester.enterText(find.byType(TextField), 'третья');
    await tester.tap(find.text('Добавить'));
    await tester.pumpAndSettle();

    field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, '');
    expect(
      field.focusNode?.hasFocus,
      isTrue,
      reason: 'после «Добавить» фокус должен вернуться в поле',
    );

    // Порядок и состав задач — оба пути дали по одной.
    final rows = container.read(appStateProvider).rows;
    expect(rows.map((r) => r.note.title).toList(), ['первая', 'третья']);
  });
}