// ─────────────────────────────────────────────────────────────────────────
// hotkey_capture_dialog_test.dart — capture-диалог назначения хоткея
//
// Клавиши подаются как в приложении: sendKeyDownEvent (модификатор,
// потом основная) — HardwareKeyboard обновляется, диалог видит то же,
// что и живой пользователь. Проверяются все ветки ядра captureHotkey
// (валидная → результат; без модификатора / сам модификатор / Alt+F4 →
// русская подсказка, диалог жив) и «Отмена» → null.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/hotkey/hotkey_binding.dart';
import 'package:py_tasks2/ui/hotkey_capture_dialog.dart';

/// Стенд: кнопка открывает диалог, результат пишется в [result].
Widget _harness(void Function(HotkeyBinding?) onResult) {
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () async {
              onResult(await showHotkeyCaptureDialog(context));
            },
            child: const Text('открыть'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('валидная комбинация закрывает диалог с результатом',
      (tester) async {
    HotkeyBinding? result;
    await tester.pumpWidget(_harness((b) => result = b));
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();

    // Ctrl (удержан) + F7: в момент F7 модификатор уже нажат.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.f7);
    await tester.pump(); // распознано → pop с результатом
    // Отпускаем — порядок не важен, диалог уже закрыт.
    await tester.sendKeyUpEvent(LogicalKeyboardKey.f7);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(
      result,
      const HotkeyBinding(key: LogicalKeyboardKey.f7, ctrl: true),
    );
    expect(find.byType(Dialog), findsNothing); // диалог закрыт
  });

  testWidgets('клавиша без модификатора — подсказка, диалог жив',
      (tester) async {
    await tester.pumpWidget(_harness((_) {}));
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.f7);
    await tester.pump();

    expect(
      find.text('Добавьте модификатор: Ctrl, Alt, Shift или Win'),
      findsOneWidget,
    );
    expect(find.byType(Dialog), findsOneWidget); // ждёт дальше
    await tester.sendKeyUpEvent(LogicalKeyboardKey.f7);
  });

  testWidgets('сам модификатор — подсказка, диалог жив', (tester) async {
    await tester.pumpWidget(_harness((_) {}));
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    expect(
      find.text('Это модификатор — нажмите основную клавишу вместе с ним'),
      findsOneWidget,
    );
    expect(find.byType(Dialog), findsOneWidget);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  });

  testWidgets('Alt+F4 — зарезервировано системой, диалог жив',
      (tester) async {
    await tester.pumpWidget(_harness((_) {}));
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.f4);
    await tester.pump();

    expect(find.text('Alt+F4 зарезервирован системой'), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.f4);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
  });

  testWidgets('«Отмена» закрывает с null', (tester) async {
    HotkeyBinding? result = HotkeyBinding.defaultBinding;
    await tester.pumpWidget(_harness((b) => result = b));
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();

    expect(result, isNull);
    expect(find.byType(Dialog), findsNothing);
  });
}