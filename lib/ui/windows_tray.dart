// ─────────────────────────────────────────────────────────────────────────
// windows_tray.dart — сворачивание в трей и «жизнь из трея» (Windows)
//
// Согласовано 2026-11-18 (Windows):
//   • Кнопка «—»         — обычное сворачивание Windows (поведение ОС,
//                          код не вмешивается).
//   • Кнопка «×»         — НЕ выход, а скрытие в трей: окно прячется,
//                          процесс живёт, иконка в трее видна.
//   • «Выход»            — только из меню трея, без диалога
//                          подтверждения (согласовано 2026-11-18).
//   • Иконка в трее      — видна ВСЕГДА: показывается в main() до
//                          первого показа окна и живёт до выхода.
//
// Плагины:
//   • window_manager — перехват закрытия (setPreventClose(true)),
//     hide/show/focus/close, setPreventClose(false) перед выходом.
//   • tray_manager   — иконка, контекстное меню, клики.
//
// Legacy API (tray_manager ^0.5.1): trayManager.setIcon/setContextMenu,
// Menu(MenuItem(key, label)), TrayListener. Класс собирает оба листенера
// и пробрасывает их наружу — кто-то должен их ПОДПИСАТЬ (make в main()).
// Плагины в тестах не поднимаются (нет платформенных каналов),
// поэтому тестируется только «что делать по ключу меню» — чистая
// функция handleTrayMenuKey.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io' show Platform;

import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

/// Что делать по клику в меню трея. Чистая логика: маппинг «ключ меню
/// → действие». Отдельно от плагинов, чтобы тестировать без Windows.
enum TrayMenuAction { show, exit }

/// Идентификаторы пунктов меню. Не менять — по ним маппинг в
/// handleTrayMenuKey и подписи при построении Menu.
class TrayMenuKeys {
  static const String show = 'show';
  static const String exit = 'exit';
}

/// Ключ меню → действие. Неизвестный ключ — ArgumentError: лучше упасть
/// громко при разработке, чем молча не сработать у пользователя
/// (тот же принцип, что у ViewRegistry.global).
TrayMenuAction handleTrayMenuKey(String key) {
  switch (key) {
    case TrayMenuKeys.show:
      return TrayMenuAction.show;
    case TrayMenuKeys.exit:
      return TrayMenuAction.exit;
    default:
      throw ArgumentError('Неизвестный ключ меню трея: "$key"');
  }
}

/// Левый клик по иконке в трее. Согласовано 2026-11-18: левая кнопка
/// активирует окно (show + focus), выход — только через правый клик →
/// «Выход» в меню. Отдельная функция — чтобы действие «левый клик»
/// было явным и тестируемым (по сути то же show, но семантика своя:
/// завтра захотим toggle — правка в одном месте).
TrayMenuAction handleTrayIconClick() => TrayMenuAction.show;

/// Обвязка «свернуть в трей вместо выхода» + меню трея. Создаётся ОДИН
/// раз в main() (Windows) и живёт всё приложение. Идемпотентна на
/// повторный ensure: повторный вызов возвращает тот же экземпляр.
class WindowsTray with WindowListener, TrayListener {
  WindowsTray._();

  static WindowsTray? _instance;

  /// Единственный экземпляр (main зовёт один раз; тест — тоже через него,
  /// но там плагины не дёргаются: ensure() не поднимает плагины, если
  /// платформа не Windows — см. _isActive).
  static WindowsTray instance() {
    return _instance ??= WindowsTray._();
  }

  bool _inited = false;

  /// Платформа поддерживает трей? Только Windows (согласовано): на
  /// Linux/macOS/Android поведение Windows не воспроизводим — не
  /// вмешиваемся в закрытие вовсе, иконки трея нет.
  static bool get _isActive => Platform.isWindows;

  /// Инициализация: перехват закрытия + иконка + меню. Один раз.
  /// Окно уже создано (windowManager.ensureInitialized прошёл раньше).
  ///
  /// Путь к иконке — от корня проекта: windows/runner/resources/
  /// app_icon.ico (стандартный ресурс раннера). tray_manager legacy
  /// принимает путь к файлу; asset-иконка тут не нужна — сама
  /// иконка windows-приложения и так встроена в exe.
  ///
  /// Иконка создаётся ДО первого показа окна (main зовёт ensure до
  /// show): пользователь не увидит момент «окно есть, а трея нет».
  Future<void> ensure() async {
    if (!_isActive || _inited) return;
    _inited = true;

    // Перехват закрытия: «×» прячет окно вместо выхода.
    await windowManager.setPreventClose(true);
    windowManager.addListener(this);

    // Иконка и меню трея. Пункты: «Показать», «Выход» (без диалога
    // подтверждения — согласовано 2026-11-18).
    // Иконка трея — из assets (см. pubspec.yaml). tray_manager ^0.5.1
    // на Windows принимает путь к файлу; путь asset'а резолвится от
    // текущей рабочей директории — при flutter run это корень проекта,
    // в собранном exe — папка data/flutter_assets рядом с exe.
    await trayManager.setIcon('assets/icons/tray_icon.ico');
    // ВНИМАНИЕ: tray_manager ^0.5.1 на Windows передаёт tooltip через
    // ANSI, а не UTF-16 — кириллица превращается в «козябрики».
    // Поэтому hint задаём латиницей. Когда обновим tray_manager до 0.6+
    // (там nativeapi и корректная кодировка), можно будет вернуть русский.
    await trayManager.setToolTip('PYTasks');
    await trayManager.setContextMenu(
      Menu(items: [
        MenuItem(key: TrayMenuKeys.show, label: 'Показать'),
        MenuItem.separator(),
        MenuItem(key: TrayMenuKeys.exit, label: 'Выход'),
      ]),
    );
    trayManager.addListener(this);
  }

  // ── WindowListener ────────────────────────────────────────────────────

  /// «×» на окне. Перехвачено setPreventClose(true) — вместо выхода
  /// прячем окно. Процесс и иконка трея остаются.
  @override
  Future<void> onWindowClose() async {
    if (!_isActive) return;
    await windowManager.hide();
  }

  // ── TrayListener ──────────────────────────────────────────────────────

  /// Левый клик по иконке в трее. Согласовано 2026-11-18: активирует
  /// окно (show + focus). Выход — только через меню (правый клик).
  @override
  Future<void> onTrayIconMouseDown() async {
    if (!_isActive) return;
    await _applyTrayAction(handleTrayIconClick());
  }

  /// Правый клик по иконке. В tray_manager ^0.5.1 меню НЕ открывается
  /// автоматически — нужно явно вызвать popUpContextMenu(). Без этого
  /// правый клик ничего не делает, и «Выход» из меню недоступен.
  @override
  Future<void> onTrayIconRightMouseDown() async {
    if (!_isActive) return;
    await trayManager.popUpContextMenu();
  }

  /// Клик по пункту меню трея. Ключ → действие через чистую
  /// handleTrayMenuKey (тестируется без плагинов). Меню открывается
  /// правым кликом средствами tray_manager — нам это настраивать
  /// не нужно, только установить контекстное меню (ensure()).
  @override
  Future<void> onTrayMenuItemClick(MenuItem menuItem) async {
    if (!_isActive) return;
    final key = menuItem.key;
    if (key == null) return;
    await _applyTrayAction(handleTrayMenuKey(key));
  }

  /// Применить действие к окну/трею. Один switch — чтобы «показать» и
  /// «выход» вели себя одинаково независимо от источника (левый клик,
  /// пункт меню). Вынесено отдельным методом: два листенера, одно
  /// поведение.
  Future<void> _applyTrayAction(TrayMenuAction action) async {
    switch (action) {
      case TrayMenuAction.show:
        await windowManager.show();
        await windowManager.focus();
      case TrayMenuAction.exit:
        // Выход только по пункту меню. Снимаем перехват закрытия,
        // убираем трей, закрываем окно — процесс завершится сам.
        await windowManager.setPreventClose(false);
        await trayManager.destroy();
        await windowManager.close();
    }
  }
}