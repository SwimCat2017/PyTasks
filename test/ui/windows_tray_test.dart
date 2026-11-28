// ─────────────────────────────────────────────────────────────────────────
// windows_tray_test.dart — чистая логика меню трея (без плагинов).
//
// Плагины window_manager/tray_manager в тестах не поднимаются: у них
// нет платформенных каналов вне Windows. Поэтому тестируется только
// маппинг «ключ меню → действие» (handleTrayMenuKey): именно он
// определяет, что произойдёт по клику в трее. Поведение плагинов
// (hide/show/focus/close) — тонкая обёртка над этими действиями,
// проверяется вручную при запуске на Windows.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/ui/windows_tray.dart';

void main() {
  group('handleTrayMenuKey', () {
    test('ключ «show» → показать окно', () {
      expect(handleTrayMenuKey(TrayMenuKeys.show), TrayMenuAction.show);
    });

    test('ключ «exit» → выйти из приложения', () {
      expect(handleTrayMenuKey(TrayMenuKeys.exit), TrayMenuAction.exit);
    });

    test('неизвестный ключ — ArgumentError', () {
      expect(
        () => handleTrayMenuKey('какая-то ерунда'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('пустой ключ — ArgumentError', () {
      expect(() => handleTrayMenuKey(''), throwsA(isA<ArgumentError>()));
    });
  });

  test('TrayMenuKeys — фиксированные константы (не менять случайно)', () {
    // Сторож: ключи меню попадают в Menu(MenuItem(key: ...)) и в
    // onTrayMenuItemClick. Если кто-то переименует — тест это заметит.
    expect(TrayMenuKeys.show, 'show');
    expect(TrayMenuKeys.exit, 'exit');
  });

  group('handleTrayIconClick — левый клик по иконке', () {
    test('левый клик активирует окно (show)', () {
      // Согласовано 2026-11-18: левая кнопка активирует окно.
      // Выход только через меню (правый клик → «Выход»).
      expect(handleTrayIconClick(), TrayMenuAction.show);
    });
  });
}