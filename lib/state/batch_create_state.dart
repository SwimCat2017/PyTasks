// ─────────────────────────────────────────────────────────────────────────
// batch_create_state.dart — сеансовое состояние диалога «Добавить список»
//
// Два провайдера:
//   • batchCreateDraftProvider — текст черновика многострочного поля;
//   • batchCreateDialogOpenProvider — открыт ли диалог (для глобального
//     переключателя Ctrl+5).
//
// Область жизни — контейнер Riverpod. Он один на запуск приложения
// (main.dart → UncontrolledProviderScope), поэтому:
//   • внутри сессии текст переживает закрытие/открытие диалога;
//   • при перезапуске контейнер новый — черновик пуст (согласовано).
//
// В БД/settings НЕ пишем: это не настройка, а несохранённый черновик.
// Хранение намеренно in-memory — стереть при выходе бесплатно.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Черновик многострочного поля диалога «Добавить список задач».
///
/// Диалог читает значение в initState (заполняет TextEditingController)
/// и слушает изменения — каждый updateDraft пишется сюда. Закрыли
/// крестиком / Esc / кнопкой «Закрыть» — значение осталось; открыли
/// снова — контроллер заполнится тем же текстом.
class BatchCreateDraft extends Notifier<String> {
  @override
  String build() => '';

  void setText(String text) {
    if (state == text) return;
    state = text;
  }

  /// Очистить — после «Добавить» (как сейчас поле очищается в диалоге).
  void clear() => setText('');
}

final batchCreateDraftProvider =
    NotifierProvider<BatchCreateDraft, String>(BatchCreateDraft.new);

/// Открыт ли диалог «Добавить список задач».
///
/// Нужен глобальному Ctrl+5: одно действие — «переключить». Флаг
/// ставят сам диалог (initState → true, dispose → false) и никто
/// больше: закрыли любым способом — dispose снимет флаг, и следующее
/// нажатие Ctrl+5 снова откроет диалог.
///
/// Не путать с «реально открытым маршрутом»: между initState и dispose
/// они совпадают по построению (диалог создаётся только через
/// showDialog, живёт до Navigator.pop).
class BatchCreateOpen extends Notifier<bool> {
  @override
  bool build() => false;

  void setOpen(bool open) {
    if (state == open) return;
    state = open;
  }
}

final batchCreateDialogOpenProvider =
    NotifierProvider<BatchCreateOpen, bool>(BatchCreateOpen.new);