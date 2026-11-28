// ─────────────────────────────────────────────────────────────────────────
// list_navigation.dart — клавиатурная навигация по списку задач (Windows)
//
// Слой Intent/Action поверх Shortcuts: клавиши мапятся на интенты,
// интенты исполняются CallbackAction, которые зовут методы AppState.
// Такой слой масштабируется: когда появится клавиатура в редакторе
// или читалке, рядом заводится свой файл (editor_navigation.dart и
// т.п.), и они не конфликтуют — ближайший к фокусу Shortcuts выигрывает.
//
// Действия:
//   ↓       ListMoveDownIntent        — выделить следующую видимую
//   ↑       ListMoveUpIntent          — выделить предыдущую видимую
//   Home    ListMoveFirstIntent       — выделить первую видимую
//   End     ListMoveLastIntent        — выделить последнюю видимую
//   Enter   ListEditSelectedIntent    — войти в инлайн-правку выделенной
//
// ВАЖНО: в режиме правки (editingId != null) и во время драга
// (dragPlan != null) навигация выключена (isEnabled == false) — стрелки
// уходят в TextField, а Ctrl+Z/Insert остаются в CallbackShortcuts
// home_screen. Home/End в правке тоже уходят в поле.
//
// Книги в state.rows не входят: выделенная книга снимается методом
// AppState.moveSelection (см. app_state.dart). Полноценная навигация
// по книгам — отдельный шаг, когда внешние строки научатся отдавать
// наружу плоский список.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';

// ── Интенты (что сделать) ──────────────────────────────────────────────

/// Выделить следующую видимую строку (↓). Сюда же — «с пустого
/// выделения берём первую».
class ListMoveDownIntent extends Intent {
  const ListMoveDownIntent();
}

/// Выделить предыдущую видимую строку (↑).
class ListMoveUpIntent extends Intent {
  const ListMoveUpIntent();
}

/// Выделить первую видимую строку (Home).
class ListMoveFirstIntent extends Intent {
  const ListMoveFirstIntent();
}

/// Выделить последнюю видимую строку (End).
class ListMoveLastIntent extends Intent {
  const ListMoveLastIntent();
}

/// Войти в инлайн-правку выделенной задачи (Enter). В самой правке
/// интент не активен — TextField ловит Enter сам.
class ListEditSelectedIntent extends Intent {
  const ListEditSelectedIntent();
}

/// Выделить элемент страницей ниже (PgDown).
class ListPageDownIntent extends Intent {
  const ListPageDownIntent();
}

/// Выделить элемент страницей выше (PgUp).
class ListPageUpIntent extends Intent {
  const ListPageUpIntent();
}

// ── Действия (как исполнить) ───────────────────────────────────────────

/// Общая проверка доступности: навигация работает только когда нет
/// инлайн-правки и нет драга. Одна точка — легко покрыть тестом.
bool _navigationEnabled(AppStateData state) =>
    state.editingId == null && state.dragPlan == null;

/// Маппинг клавиш → интенты. Подключается в home_screen через
/// Shortcuts(shortcuts: listNavigationShortcuts()).
Map<ShortcutActivator, Intent> listNavigationShortcuts({
  required bool enabled,
}) {
  // В правке/драге слой навигации выключен ЦЕЛИКОМ (пустая карта), а не
  // «Action возвращает null». Shortcuts поглощает клавишу, даже если
  // Action бездействует, — а в правке ↑↓←→ Home End PgUp PgDn нужны
  // TextField: он двигает курсор/прокручивает. Пустая карта = клавиша
  // проходит мимо слоя и попадает в поле.
  if (!enabled) return const <ShortcutActivator, Intent>{};
  return const <ShortcutActivator, Intent>{
    // Только «чистые» клавиши без модификаторов: Ctrl+↓ / Shift+↓
    // оставляем свободными под будущее (перемещение/множественный
    // выбор). SingleActivator без modifiers = «ни один не нажат».
    SingleActivator(LogicalKeyboardKey.arrowDown): ListMoveDownIntent(),
    SingleActivator(LogicalKeyboardKey.arrowUp): ListMoveUpIntent(),
    SingleActivator(LogicalKeyboardKey.home): ListMoveFirstIntent(),
    SingleActivator(LogicalKeyboardKey.end): ListMoveLastIntent(),
    // Enter/numpadEnter здесь НЕТ: в правке Enter должен доходить до
    // TextField (там onSubmitted/\n в onChanged завершают правку).
    // Shortcuts поглощает клавишу, даже если Action вернул null, —
    // поэтому Enter-биндинг регистрируется в home_screen ОТДЕЛЬНО и
    // только когда editingId == null (см. listEnterShortcuts).
    // PgDown/PgUp — «страница» по видимым строкам. Точный шаг считает
    // home_screen (по высоте viewport) и передаёт через pageStepResolver;
    // без него — AppState.pageStep (5 строк).
    SingleActivator(LogicalKeyboardKey.pageDown): ListPageDownIntent(),
    SingleActivator(LogicalKeyboardKey.pageUp): ListPageUpIntent(),
  };
}

/// Enter-биндинг ОТДЕЛЬНО от остальных клавиш навигации: home_screen
/// подключает его только когда editingId == null. В правке Enter
/// должен уходить в TextField (завершение правки), а Shortcuts
/// поглощает клавишу при наличии биндинга — даже если Action
/// бездействует. Пустая карта = клавиша не перехватывается.
Map<ShortcutActivator, Intent> listEnterShortcuts({required bool enabled}) {
  if (!enabled) return const <ShortcutActivator, Intent>{};
  return const <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter): ListEditSelectedIntent(),
    // Numpad Enter — отдельный код, для пользователя тот же Enter.
    SingleActivator(LogicalKeyboardKey.numpadEnter): ListEditSelectedIntent(),
  };
}

/// Собрать Actions для навигации списка. Возвращает map, который
/// home_screen отдаёт в Actions(actions: listNavigationActions(...)).
/// [appState] — нотифаер; читаем состояние через ref в момент вызова
/// (Action может вызываться, когда состояние уже другое).
///
/// Реализация через CallbackAction<T> с isEnabled по текущему
/// состоянию: если правка/драг идут — интент считается неактивным,
/// и Shortcuts не поглощает клавишу — она уходит в TextField.
Map<Type, Action<Intent>> listNavigationActions({
  required AppState appState,
  required AppStateData Function() readState,
  /// Сколько строк пропустить на PgUp/PgDown. null — AppState.pageStep.
  /// home_screen передаёт реальный шаг по высоте viewport.
  int Function()? pageStepResolver,
}) {
  return <Type, Action<Intent>>{
    ListMoveDownIntent: CallbackAction<ListMoveDownIntent>(
      onInvoke: (intent) {
        if (!_navigationEnabled(readState())) return null;
        appState.moveSelection(1);
        return null;
      },
    ),
    ListMoveUpIntent: CallbackAction<ListMoveUpIntent>(
      onInvoke: (intent) {
        if (!_navigationEnabled(readState())) return null;
        appState.moveSelection(-1);
        return null;
      },
    ),
    ListMoveFirstIntent: CallbackAction<ListMoveFirstIntent>(
      onInvoke: (intent) {
        if (!_navigationEnabled(readState())) return null;
        appState.selectFirstVisible();
        return null;
      },
    ),
    ListMoveLastIntent: CallbackAction<ListMoveLastIntent>(
      onInvoke: (intent) {
        if (!_navigationEnabled(readState())) return null;
        appState.selectLastVisible();
        return null;
      },
    ),
    ListEditSelectedIntent: CallbackAction<ListEditSelectedIntent>(
      onInvoke: (intent) {
        final s = readState();
        if (!_navigationEnabled(s)) return null;
        final id = s.selectedId;
        if (id == null) return null;
        // Enter = «второй тап» по выделенной: tapRow сам решит —
        // выделение это или вход в правку (см. AppState.tapRow).
        appState.tapRow(id);
        return null;
      },
    ),
    ListPageDownIntent: CallbackAction<ListPageDownIntent>(
      onInvoke: (intent) {
        if (!_navigationEnabled(readState())) return null;
        appState.moveSelectionByPage(
          down: true,
          step: pageStepResolver?.call(),
        );
        return null;
      },
    ),
    ListPageUpIntent: CallbackAction<ListPageUpIntent>(
      onInvoke: (intent) {
        if (!_navigationEnabled(readState())) return null;
        appState.moveSelectionByPage(
          down: false,
          step: pageStepResolver?.call(),
        );
        return null;
      },
    ),
  };
}
