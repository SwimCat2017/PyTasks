// ─────────────────────────────────────────────────────────────────────────
// home_screen_dialog_focus_test.dart — регрессия на потерю фокуса в диалоге
//
// Сценарий из жизни: диалог «Добавить список задач» открыт ПОВЕРХ
// HomeScreen. Нажимаем Ctrl+Enter → задачи создаются → appState меняется
// → HomeScreen перерисовывается. Раньше его build безусловно просил фокус
// своему _keyboardFocus, если editingId == null, — и это requestFocus
// перебивало фокус поля диалога (стрелки начинали листать список за
// диалогом). Фикс: фокус просим только когда маршрут HomeScreen текущий.
//
// Тест держит реальный HomeScreen, открывает диалог штатной кнопкой нижней
// панели, жмёт Ctrl+Enter и проверяет, что фокус — в поле диалога.
// ─────────────────────────────────────────────────────────────────────────

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/ui/home_screen.dart';

void main() {
  testWidgets('HomeScreen не отбирает фокус у диалога после Ctrl+Enter',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    // Полный HomeScreen под MaterialApp — как в приложении.
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Открыть диалог штатной кнопкой нижней панели HomeScreen
    // (playlist_add уникальна для «Добавить список задач»).
    await tester.tap(find.byIcon(Icons.playlist_add));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);

    // Ctrl+Enter: задачи создаются, HomeScreen перерисовывается —
    // именно это и провоцировало потерю фокуса.
    await tester.enterText(find.byType(TextField), 'первая');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    // Задача создана — HomeScreen действительно перестроился.
    expect(container.read(appStateProvider).rows.length, 1);

    // Фокус — в поле диалога, а не в списке HomeScreen.
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(
      field.focusNode?.hasFocus,
      isTrue,
      reason: 'после Ctrl+Enter фокус должен остаться в поле диалога',
    );
  });
}