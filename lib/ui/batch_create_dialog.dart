// ─────────────────────────────────────────────────────────────────────────
// batch_create_dialog.dart — «Добавить список задач»
//
// Многострочное поле: каждая непустая строка = новая задача. Задачи
// создаются в один шаг (один Ctrl+Z), в порядке текста (первая строка =
// первая задача). Диалог НЕ закрывается после добавления — можно
// продолжать вводить (поле очищается, «Куда» сохраняется).
//
// Сеансовое состояние — в state/batch_create_state.dart: черновик поля
// переживает закрытие диалога (внутри сессии), а флаг открытости
// подсказывает глобальному Ctrl+5, что делать — открыть или закрыть.
//
// Куда добавлять — кнопка «Куда: …» открывает переиспользуемый
// диалог выбора узла (node_picker_dialog.dart); по умолчанию — в корень.
// Меню выбора узла одно и то же, что будет при перемещении задач через
// меню.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/app_state.dart';
import '../state/batch_create_state.dart';
import 'appearance.dart';
import 'common_controls.dart';
import 'create_location.dart';
import 'node_picker_dialog.dart';

/// Показать диалог добавления списка задач.
///
/// Флаг открытости (Ctrl+5: «открыт → закрыть, закрыт → открыть»)
/// ставится ЗДЕСЬ, а не в initState диалога: Riverpod запрещает менять
/// провайдеры в жизненном цикле виджета («Tried to modify a provider
/// while the widget tree was building»). Снимаем по завершении Future
/// от showDialog — любая дорога закрытия («Закрыть», Esc, тап мимо,
/// Ctrl+5) завершает его, отдельного «снимателя» не нужно.
Future<void> showBatchCreateDialog(BuildContext context) async {
  // Контейнер из дерева: функция — не виджет, своего ref нет.
  final container = ProviderScope.containerOf(context, listen: false);
  container.read(batchCreateDialogOpenProvider.notifier).setOpen(true);
  try {
    await showDialog<void>(
      context: context,
      builder: (_) => const _BatchCreateDialog(),
    );
  } finally {
    // try/finally: даже если showDialog бросит, флаг обязан упасть —
    // иначе Ctrl+5 навсегда останется «закрывать пустоту».
    container.read(batchCreateDialogOpenProvider.notifier).setOpen(false);
  }
}

/// Виджет диалога «Добавить список задач» — для глобальной горячей
/// клавиши (main.dart). Контроллер клавиши сам зовёт showDialog
/// (контекст — корневой навигатор), поэтому ему нужен сам виджет,
/// а не обёртка showDialog поверх showDialog.
Widget batchCreateDialogBuilder(BuildContext context) =>
    const _BatchCreateDialog();

class _BatchCreateDialog extends ConsumerStatefulWidget {
  const _BatchCreateDialog();

  @override
  ConsumerState<_BatchCreateDialog> createState() => _BatchCreateDialogState();
}

class _BatchCreateDialogState extends ConsumerState<_BatchCreateDialog> {
  final TextEditingController _text = TextEditingController();
  // Постоянный узел фокуса поля. Созданный на месте FocusNode() в
  // _add() забирал фокус у поля и ввод терялся — держим свой узел,
  // чтобы просить фокус именно у TextField.
  final FocusNode _focusNode = FocusNode();
  CreateLocation _location = CreateLocation.root;

  @override
  void initState() {
    super.initState();
    // Черновик переживает закрытие диалога (та же сессия): при открытии
    // поле заполняется тем, что было в прошлый раз. Пишем в провайдер
    // через СЛУШАТЕЛЯ контроллера, а не onChanged поля: тот не видит
    // программных изменений (clear() после «Добавить» — как раз такое).
    _text.addListener(_syncDraft);
    _text.text = ref.read(batchCreateDraftProvider);
    // Флаг открытости здесь НЕ ставим: Riverpod запрещает менять
    // провайдеры в жизненном цикле виджета (initState/dispose бросают
    // «Tried to modify a provider while the widget tree was building»).
    // Флаг ставит и снимает тот, кто ПОКАЗЫВАЕТ диалог, — по краям
    // Future от showDialog (showBatchCreateDialog и toggle контроллера):
    // любая дорога закрытия завершает этот Future.
    // Загружаем сохранённый выбор «куда» из settings (прошлая сессия).
    // Делаем после первого кадра: read — не в build.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final loc = await ref.read(appStateProvider.notifier)
          .loadBatchCreateLocation();
      if (!mounted || loc == null) return;
      setState(() => _location = loc);
    });
  }

  /// Текст поля → черновик-провайдер (память сессии, не settings).
  void _syncDraft() {
    ref.read(batchCreateDraftProvider.notifier).setText(_text.text);
  }

  @override
  void dispose() {
    // Флаг открытости НЕ трогаем (в dispose тоже нельзя — та же защита
    // Riverpod): его снимет завершение Future showDialog, закрывшего
    // этот диалог. Черновик тоже не трогаем — переживает закрытие.
    _text.removeListener(_syncDraft);
    _text.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  // Разобрать многострочный ввод в список заголовков: по строкам,
  // trim, отбросить пустые. Порядок сохраняется.
  List<String> _parseTitles() {
    return _text.text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  Future<void> _add() async {
    final titles = _parseTitles();
    if (titles.isEmpty) return;

    final appState = ref.read(appStateProvider.notifier);

    // «Ниже задачи» передаём как afterTaskId — repository сам считает
    // позицию по фактическим братьям в базе. Не считаем position
    // в диалоге: state.rows видит только видимые строки, а скрытые
    // (например, выполненные) могли бы сдвинуть место — задача
    // встала бы выше якоря, а не ниже.
    int? parentId;
    int? afterTaskId;

    switch (_location.mode) {
      case CreateMode.root:
        parentId = null;
        afterTaskId = null;
      case CreateMode.asChild:
        parentId = _location.anchorTaskId;
        afterTaskId = null;
      case CreateMode.below:
        parentId = null; // переопределится в repository по afterTaskId
        afterTaskId = _location.anchorTaskId;
        if (afterTaskId == null) return;
    }

    await appState.createNoteBatch(
      titles: titles,
      parentId: parentId,
      afterTaskId: afterTaskId,
    );

    // Поле очищаем (слушатель контроллера унесёт и черновик-провайдер);
    // место сохраняем — можно продолжать вводить.
    _text.clear();
    if (!mounted) return;
    // Возврат фокуса — ПОСЛЕ кадра, не синхронно. Синхронный
    // requestFocus внутри обработки Ctrl+Enter на Windows оставлял
    // поле без нативного ввода: Flutter-фокус (FocusNode.hasFocus)
    // ставился, а TextInput connection терялся — клавиатура не
    // писала, пока не кликнешь мышью. В post-frame обработка клавиши
    // завершена, connection пересоздаётся штатно. Просим именно
    // постоянный _focusNode (не FocusNode()): «болванка» забирала
    // фокус у поля.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusNode.requestFocus();
    });
  }

  Future<void> _pickLocation() async {
    final state = ref.read(appStateProvider);
    final result = await showNodePickerDialog(
      context,
      rows: state.rows,
      initialTaskId: _location.anchorTaskId,
    );
    if (result == null) return; // отмена
    setState(() => _location = result);
    // Сохранить в settings — выбор переживает перезапуск.
    await ref.read(appStateProvider.notifier).saveBatchCreateLocation(result);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(12),
        // Ctrl+Enter = кнопка «Добавить» (согласовано): поле
        // многострочное, Enter один — перенос строки, с Ctrl —
        // «применить». Оболочка над всем содержимым: фокус может стоять
        // и на кнопках — комбинация работает при любом фокусе внутри
        // диалога. Вложенный выбор узла («Куда») — маршрут ПОВЕРХ:
        // его фокус этих сокращений не видит.
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.enter, control: true):
                _add,
          },
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionLabel('Добавить задачи'),
            const SizedBox(height: 6),

            // ── Куда добавить ─────────────────────────────────────────
            Row(
              children: [
                const Text(
                  'Куда:',
                  style: TextStyle(fontSize: AppAppearance.titleFontSize),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: InkWell(
                    onTap: _pickLocation,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: AppAppearance.textSecondary,
                          width: 0.5,
                        ),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _location.label,
                              style: const TextStyle(
                                fontSize: AppAppearance.titleFontSize,
                                color: AppAppearance.textPrimary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(
                            Icons.arrow_drop_down,
                            size: 16,
                            color: AppAppearance.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 6),

            // ── Многострочное поле ввода ─────────────────────────────
            Container(
              constraints: const BoxConstraints(minHeight: 120),
              child: TextField(
                controller: _text,
                focusNode: _focusNode,
                autofocus: true,
                minLines: 6,
                maxLines: null,
                textCapitalization: TextCapitalization.sentences,
                decoration: thinFieldDecoration(
                  contentPadding: const EdgeInsets.all(8),
                ),
                style: const TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: AppAppearance.textPrimary,
                ),
              ),
            ),

            const SizedBox(height: 10),

            // ── Кнопки ────────────────────────────────────────────────
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 6,
              runSpacing: 4,
              children: [
                DialogButton(
                  label: 'Закрыть',
                  onTap: () => Navigator.of(context).pop(),
                ),
                DialogButton(
                  label: 'Добавить',
                  emphasized: true,
                  onTap: _add,
                ),
              ],
            ),
          ],
          ),
        ),
      ),
    );
  }
}