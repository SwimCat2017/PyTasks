// ─────────────────────────────────────────────────────────────────────────
// settings_hotkey_row_test.dart — строка клавиши в «Настройки → Горячие
// клавиши» (шаг 8)
//
// Сквозной путь: строка показывает текущую комбинацию (watch провайдера);
// «Изменить» → capture-диалог → нажатие Ctrl+F7 → set() в настройку
// (строка перерисовалась); «Сбросить» → дефолт Ctrl+5. База in-memory,
// как в state-тестах проекта; персистентность set() покрыта шагом 5.
// ─────────────────────────────────────────────────────────────────────────

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/hotkey/hotkey_binding.dart';
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/ui/common_controls.dart' show SmallIconButton;
import 'package:py_tasks2/ui/settings_screen.dart';

/// Экран настроек после добавления BookSettingsBody стал выше 600 px:
/// секция «Горячие клавиши» ушла за вьюпорт, ListView её не строил —
/// тест «не видел» ни `Ctrl + 5`, ни кнопок. Вьюпорт 800×2200 — с
/// запасом на секции «Внешнее открытие» и «Шрифт» (они выше «Горячих
/// клавиш»); проверки те же.
void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('строка клавиши: дефолт, смена через capture, сброс',
      (tester) async {
    _useTallViewport(tester);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Дефолт виден в строке.
    expect(find.text('Ctrl + 5'), findsOneWidget);

    // «Изменить» — первая иконка (карандаш): capture-диалог; жмём
    // Ctrl+F7 — сохранено, строка перерисовалась (watch).
    // Кнопки ищем внутри строки клавиши: на экране настроек теперь есть
    // SmallIconButton и в других секциях («Обзоры», «Календари» и т. д.),
    // поэтому byType по всему дереву даёт лишние. Строка — предок
    // описания «Добавить список задач» (оно есть только в ней).
    final row = find
        .ancestor(
          of: find.text('Добавить список задач'),
          matching: find.byType(Row),
        )
        .first;
    final buttons =
        find.descendant(of: row, matching: find.byType(SmallIconButton));
    expect(buttons, findsNWidgets(2)); // изменить + сбросить
    await tester.ensureVisible(buttons.first);
    await tester.pumpAndSettle();
    await tester.tap(buttons.first);
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.f7);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.f7);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(
      container.read(batchCreateHotkeyProvider),
      const HotkeyBinding(key: LogicalKeyboardKey.f7, ctrl: true),
    );
    expect(find.text('Ctrl + F7'), findsOneWidget);

    // «Сбросить» — вторая иконка: снова дефолт — и в состоянии, и в строке.
    await tester.ensureVisible(buttons.last);
    await tester.pumpAndSettle();
    await tester.tap(buttons.last);
    await tester.pumpAndSettle();
    expect(
      container.read(batchCreateHotkeyProvider),
      HotkeyBinding.defaultBinding,
    );
    expect(find.text('Ctrl + 5'), findsOneWidget);
  });
}