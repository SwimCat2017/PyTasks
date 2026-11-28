// ─────────────────────────────────────────────────────────────────────────
// editing_shortcuts.dart — клавиши режима инлайн-правки (Windows)
//
// Отдельный слой от list_navigation.dart: правка — другой режим, у неё
// свои клавиши. Сейчас здесь одна: Esc = отменить правку (заголовок
// остаётся прежним, черновик выбрасывается). Enter в правке НЕ здесь:
// его ловит сам TextField (onSubmitted / \n в onChanged), см.
// task_row.dart — так согласовано, дублировать не надо.
//
// Почему отдельный файл, а не в list_navigation: когда появится
// клавиатура в редакторе задачи / читалке, у них будут свои слои
// (editor_navigation.dart, reader_navigation.dart) — так масштабируемо.
// Слой стоит ВНУТРИ Shortcuts навигации списка: Esc в правке доходит
// до этого слоя, Esc вне правки — до CallbackShortcuts (отмена драга).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';

// ── Интенты ────────────────────────────────────────────────────────────

/// Отменить инлайн-правку, не сохраняя черновик (Esc).
class CancelEditingIntent extends Intent {
  const CancelEditingIntent();
}

// ── Shortcuts / Actions ───────────────────────────────────────────────

/// Маппинг клавиш режима правки. Только Esc — Enter живёт в TextField.
Map<ShortcutActivator, Intent> editingShortcuts() {
  return const <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.escape): CancelEditingIntent(),
  };
}

/// Actions для слоя правки. Выключены, если правки нет: Esc вне правки
/// должен уйти дальше — в CallbackShortcuts (отмена драга, см.
/// home_screen.dart).
Map<Type, Action<Intent>> editingActions({
  required AppState appState,
  required AppStateData Function() readState,
}) {
  return <Type, Action<Intent>>{
    CancelEditingIntent: CallbackAction<CancelEditingIntent>(
      onInvoke: (intent) {
        if (readState().editingId == null) return null;
        appState.cancelEditing();
        return null;
      },
    ),
  };
}