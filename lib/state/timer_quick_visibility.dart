// ─────────────────────────────────────────────────────────────────────────
// timer_quick_visibility.dart — принудительно видимые таймеры (сеанс)
//
// «Таймер» задачи может быть скрыт в её блоке «Вид» (код 35 = '0').
// Кнопка быстрого действия «запустить секундомер / таймер» показывает
// таймер в дереве на время, пока он идёт или стоит на паузе; сброс
// возвращает скрытость (ТЗ). Это сеансовое состояние, как и сами отсчёты:
// в базу и в дневник отмены оно не попадает.
//
// Хранится множеством id заметок. Снимают флаг: сброс отсчёта и
// выключение свойства таймера (см. state/task_timers.dart).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Задачи, чей таймер показывается в строке вопреки настройке «Вид».
class TimerQuickVisibility extends Notifier<Set<int>> {
  @override
  Set<int> build() => const <int>{};

  bool visible(int noteId) => state.contains(noteId);

  /// Показать таймер задачи, даже если раздел скрыт в «Вид».
  void show(int noteId) {
    if (state.contains(noteId)) return;
    state = {...state, noteId};
  }

  /// Вернуть скрытость: таймер сброшен или свойство таймера выключено.
  void hide(int noteId) {
    if (!state.contains(noteId)) return;
    state = {...state}..remove(noteId);
  }
}

final timerQuickVisibilityProvider =
    NotifierProvider<TimerQuickVisibility, Set<int>>(TimerQuickVisibility.new);
