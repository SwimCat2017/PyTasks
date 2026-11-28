// ─────────────────────────────────────────────────────────────────────────
// list_actions_shortcuts.dart — команды над выделенной строкой (Windows)
//
// Отдельный слой от list_navigation.dart: там — движение выделения,
// здесь — действия над ним. Так масштабируемо: когда появятся команды
// редактора/читалки, у них будут свои файлы рядом.
//
// Действия:
//   F2                  — начать инлайн-правку выделенной задачи (как Enter).
//                         Только задача: книга не правится инлайн.
//   Ctrl+Enter          — открыть редактор задачи; если выделена книга —
//                         свойства файла (как кнопка «правка» шапки).
//   Alt+Shift+↑         — переместить задачу на шаг вверх среди братьев
//   Alt+Shift+↓         — переместить задачу на шаг вниз среди братьев
//   Alt+Shift+→         — повысить уровень: последним ребёнком брата сверху
//                         (свёрнутый брат разворачивается).
//   Alt+Shift+←         — понизить уровень: следующим братом родителя.
//   ←                   — свернуть задачу (если есть дети/внешняя папка)
//   →                   — развернуть задачу (то же условие)
//
// Всё выключено при editingId != null и dragPlan != null — как у
// навигации: в правке стрелки/Enter — у TextField, во время драга
// ничего не двигаем.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';

// ── Интенты ────────────────────────────────────────────────────────────

/// Ctrl+Enter: открыть редактор задачи (или свойства выделенной книги).
class ListOpenEditorIntent extends Intent {
  const ListOpenEditorIntent();
}

/// F2: начать инлайн-правку выделенной задачи (как Enter).
class ListStartEditingIntent extends Intent {
  const ListStartEditingIntent();
}

/// Alt+Shift+→: повысить уровень вложенности (последним ребёнком
/// брата сверху).
class ListIndentIntent extends Intent {
  const ListIndentIntent();
}

/// Alt+Shift+←: понизить уровень вложенности (следующим братом
/// родителя).
class ListOutdentIntent extends Intent {
  const ListOutdentIntent();
}

/// Alt+Shift+↑: переместить выделенную задачу вверх среди братьев.
class ListMoveSiblingUpIntent extends Intent {
  const ListMoveSiblingUpIntent();
}

/// Alt+Shift+↓: переместить выделенную задачу вниз среди братьев.
class ListMoveSiblingDownIntent extends Intent {
  const ListMoveSiblingDownIntent();
}

/// ←: свернуть выделенную задачу.
class ListCollapseIntent extends Intent {
  const ListCollapseIntent();
}

/// →: развернуть выделенную задачу.
class ListExpandIntent extends Intent {
  const ListExpandIntent();
}

/// Пробел: «нажать на галочку» у выделенной задачи — как тап по
/// чекбоксу. Что значит «галочка», решает AppState.toggleSelectedDone
/// (привычка/скрытый чекбокс — бездействие).
class ListToggleDoneIntent extends Intent {
  const ListToggleDoneIntent();
}

// ── Shortcuts / Actions ────────────────────────────────────────────────

bool _actionsEnabled(AppStateData s) =>
    s.editingId == null && s.dragPlan == null;

Map<ShortcutActivator, Intent> listActionsShortcuts({
  required bool enabled,
}) {
  // В правке/драге ← и → без модификаторов отдаём TextField: это
  // движение курсора. Остальные (F2, Ctrl+Enter, Alt+Shift+*) в
  // поле не используются — их держим всегда, чтобы Action сам решал
  // (через _actionsEnabled) и чтобы клавиши не «проваливались» в
  // какие-то другие слои ниже. Shortcuts поглощает клавишу при
  // наличии биндинга, поэтому ←/→ добавляем ТОЛЬКО когда слой активен.
  final map = <ShortcutActivator, Intent>{
    // F2 — войти в инлайн-правку (как Enter).
    SingleActivator(LogicalKeyboardKey.f2): ListStartEditingIntent(),
    // Ctrl+Enter — открыть редактор (задача) / свойства (книга).
    SingleActivator(
      LogicalKeyboardKey.enter,
      control: true,
    ): ListOpenEditorIntent(),
    // Alt+Shift+↑/↓ — переместить среди братьев (как в VS Code).
    SingleActivator(
      LogicalKeyboardKey.arrowUp,
      alt: true,
      shift: true,
    ): ListMoveSiblingUpIntent(),
    SingleActivator(
      LogicalKeyboardKey.arrowDown,
      alt: true,
      shift: true,
    ): ListMoveSiblingDownIntent(),
    // Alt+Shift+→/← — уровень вложенности.
    SingleActivator(
      LogicalKeyboardKey.arrowRight,
      alt: true,
      shift: true,
    ): ListIndentIntent(),
    SingleActivator(
      LogicalKeyboardKey.arrowLeft,
      alt: true,
      shift: true,
    ): ListOutdentIntent(),
  };
  // ←/→ и пробел без модификаторов — только вне правки/драга: в
  // правке это движение курсора и ввод пробела в TextField, иначе
  // Shortcuts съел бы клавишу и поле не получило бы символ.
  if (enabled) {
    map[SingleActivator(LogicalKeyboardKey.arrowLeft)] = ListCollapseIntent();
    map[SingleActivator(LogicalKeyboardKey.arrowRight)] = ListExpandIntent();
    // Пробел — «нажать на галочку» выделенной задачи.
    map[SingleActivator(LogicalKeyboardKey.space)] = ListToggleDoneIntent();
  }
  return map;
}

/// [onOpenEditor] — открыть редактор/свойства для текущего выделения.
/// Логика «задача → редактор, книга → свойства» живёт в home_screen
/// (там уже есть _openEditor и _openFileProps). Сюда передаётся
/// готовое замыкание, чтобы слой клавиш не знал про навигацию.
Map<Type, Action<Intent>> listActionsActions({
  required AppState appState,
  required AppStateData Function() readState,
  required VoidCallback onOpenEditor,
}) {
  return <Type, Action<Intent>>{
    ListOpenEditorIntent: CallbackAction<ListOpenEditorIntent>(
      onInvoke: (intent) {
        if (!_actionsEnabled(readState())) return null;
        onOpenEditor();
        return null;
      },
    ),
    ListStartEditingIntent: CallbackAction<ListStartEditingIntent>(
      onInvoke: (intent) {
        final s = readState();
        if (!_actionsEnabled(s)) return null;
        final id = s.selectedId;
        if (id == null) return null;
        // F2 = «второй тап» по выделенной: tapRow сам решит — выделение
        // это или вход в правку. Книга выделена — selectedId null,
        // F2 бездействует (только для задач, согласовано).
        appState.tapRow(id);
        return null;
      },
    ),
    ListIndentIntent: CallbackAction<ListIndentIntent>(
      onInvoke: (intent) {
        if (!_actionsEnabled(readState())) return null;
        appState.indentSelected();
        return null;
      },
    ),
    ListOutdentIntent: CallbackAction<ListOutdentIntent>(
      onInvoke: (intent) {
        if (!_actionsEnabled(readState())) return null;
        appState.outdentSelected();
        return null;
      },
    ),
    ListMoveSiblingUpIntent: CallbackAction<ListMoveSiblingUpIntent>(      onInvoke: (intent) {
        if (!_actionsEnabled(readState())) return null;
        appState.moveSelectedSibling(-1);
        return null;
      },
    ),
    ListMoveSiblingDownIntent: CallbackAction<ListMoveSiblingDownIntent>(
      onInvoke: (intent) {
        if (!_actionsEnabled(readState())) return null;
        appState.moveSelectedSibling(1);
        return null;
      },
    ),
    ListCollapseIntent: CallbackAction<ListCollapseIntent>(
      onInvoke: (intent) {
        if (!_actionsEnabled(readState())) return null;
        appState.setCollapsedSelected(true);
        return null;
      },
    ),
    ListExpandIntent: CallbackAction<ListExpandIntent>(
      onInvoke: (intent) {
        if (!_actionsEnabled(readState())) return null;
        appState.setCollapsedSelected(false);
        return null;
      },
    ),
    ListToggleDoneIntent: CallbackAction<ListToggleDoneIntent>(
      onInvoke: (intent) {
        if (!_actionsEnabled(readState())) return null;
        // Что такое «галочка» — решает AppState (привычка/скрытый
        // чекбокс/отсутствие выделения → бездействие). Слой клавиш
        // не знает про attrs и RowView.
        appState.toggleSelectedDone();
        return null;
      },
    ),
  };
}