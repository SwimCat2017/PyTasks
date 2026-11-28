// ─────────────────────────────────────────────────────────────────────────
// home_screen.dart — домашний экран: шапка-ряд, список, FAB'ы
//
// Шапка: свой Row на всю ширину (AppBar давал leading-слот 56px —
//   пять кнопок не влезали). Слева: настройки, отмена-повтор (настройка),
//   правка выделенной, спец-кнопка «Обзор» / «Калькулятор» по режиму
//   (видимость — настройка программы); справа — удаление (только при
//   выделении, подальше от случайных тапов).
// Тело: тап по пустому месту завершает правку и снимает выделение.
//   Список: обычный режим или превью драга (план). Слой-Stack не нужен:
//   индикатор дропа — сама тащимая строка в превью.
// Угол: FAB «+» всегда, FAB «✓» рядом в правке («+» уезжает влево).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/view/visibility_filter.dart' show CompletedVisibility;
import '../state/app_state.dart';
import '../core/debug_trace.dart'; // ВРЕМЕННО: трассировка
import 'appearance.dart';
import 'task_row.dart';

import 'drag_controller.dart';

import 'settings_screen.dart';
import 'editor_screen.dart';
import 'file_props_screen.dart';
import 'batch_create_dialog.dart';
import 'calculator_dialog.dart';
import 'reviews_screen.dart';
import 'screen_chrome.dart';

import 'common_controls.dart';
import 'task_quick_action.dart';
import 'keyboard/editing_shortcuts.dart';
import 'keyboard/list_actions_shortcuts.dart';
import 'keyboard/list_navigation.dart';
import '../core/db/app_database.dart' show FieldCodes;

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final FocusNode _keyboardFocus = FocusNode();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _listKey = GlobalKey(); // бирка Column списка
  // Ключи строк по id задачи — для автопрокрутки к выделенной строке
  // при навигации клавишами. Строки пересобираются при каждом refresh
  // (иногда с новыми id), ключи не чистятся — старые записи просто
  // перестают находиться (currentContext == null), вреда нет.
  final Map<int, GlobalKey> _rowKeys = {};
  late final DragController _drag; // создаётся в initState
  Timer? _hideLateTimer; // «скрывать через время»: будильник дозревания

  /// Ключ строки по id задачи — ОДИН на оба режима списка (обычный и
  /// превью драга). GlobalKey нужен не только автопрокрутке
  /// (Scrollable.ensureVisible требует context), но и жесту: по тому же
  /// ключу Flutter узнаёт элемент строки при пересборке и ПЕРЕИСПОЛЬЗУЕТ
  /// его. Разные ключи в ветках (был ValueKey в превью) — элемент тащимой
  /// строки уничтожается в кадре старта драга вместе с распознавателем
  /// долгого нажатия: превью рисуется, а onLongPressMoveUpdate/End уже не
  /// приходят (Android: палец не тащит, рамка «залипает» до следующего
  /// тапа; на Windows спасал Listener — он получает события мыши, даже
  /// будучи отсоединённым).
  GlobalKey _rowKey(int id) => _rowKeys.putIfAbsent(id, () => GlobalKey());

  @override
  void initState() {
    super.initState();
    _drag = DragController(
      listKey: _listKey,
      scrollController: _scroll,
      viewportRect: _listViewportRect,
      appStateGetter: () => ref.read(appStateProvider.notifier),
    );
    // Первый список уже мог прийти с «дозревающими» задачами —
    // изменений состояния дальше не будет, пока их не спрячем.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scheduleHideLate();
    });
    // «Доступ ко всем файлам» (Android): разовый вопрос после первого
    // кадра — загрузке не мешает. Windows и прочие платформы молчат.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_checkAllFilesAccess());
    });
  }

  @override
  void dispose() {
    _hideLateTimer?.cancel();
    _keyboardFocus.dispose();
    _scroll.dispose();
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Любое изменение состояния (в т.ч. после смены режима или порога
    // в настройках) — перепланировать будильник скрытия.
    ref.listen(appStateProvider, (previous, next) {
      _scheduleHideLate();
    });
    final state = ref.watch(appStateProvider);
    final appState = ref.read(appStateProvider.notifier);
    // ВРЕМЕННО
    final traceT0 = traceNowMs();
    trace(
      'home',
      'build rows=${state.rows.length} editing=${state.editingId} '
          'sel=${state.selectedId}',
    );
    // ВРЕМЕННО: сколько заняли сборка+раскладка+отрисовка этого кадра.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ms = traceNowMs() - traceT0;
      if (ms >= 20) trace('home', 'кадр построен за $msмс');
    });
    final selectedId = state.selectedId;
    // Выделенная задача — для кнопки быстрого действия: её «Действие по
    // умолчанию» (код 36) решает, что кнопка делает и есть ли она.
    UiTask? selectedRow;
    if (selectedId != null) {
      for (final r in state.rows) {
        if (r.note.id == selectedId) {
          selectedRow = r;
          break;
        }
      }
    }

    // Пока правки нет — держим фокус на экране, чтобы жили Ctrl+Z/Ctrl+Y.
    // Во время правки фокус у TextField: клавиши достаются полю
    // (локальная отмена ввода), наши обработчики в это время бездействуют.
    //
    // Только когда маршрут HomeScreen ТЕКУЩИЙ (поверх ничего не открыто):
    // диалог «Добавить список задач», пикер узла, редактор — отдельные
    // маршруты со своим фокусом. Без этой проверки после Ctrl+Enter в
    // диалоге appState меняется (задачи созданы), HomeScreen
    // перерисовывается — и это requestFocus перебивало фокус поля
    // диалога: стрелки начинали листать список за диалогом. Заодно
    // ModalRoute.of регистрирует зависимость: при открытии/закрытии
    // диалога isCurrent меняется, HomeScreen перерисовывается и фокус
    // корректно возвращается себе после закрытия диалога.
    final routeIsCurrent = ModalRoute.of(context)?.isCurrent ?? false;
    if (state.editingId == null && routeIsCurrent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // Перепроверяем в момент кадра: маршрут мог смениться за время
        // до callback (диалог открыли/закрыли) — чужой фокус не берём.
        if (ModalRoute.of(context)?.isCurrent != true) return;
        if (!_keyboardFocus.hasFocus) {
          _keyboardFocus.requestFocus();
        }
      });
    }

    // Автопрокрутка к выделенной строке: selectedId мог смениться и
    // клавиатурой (↓/↑/Home/End), и программно (после createNote и
    // т.п.). Слушаем именно смену id — прокрутка не дёргается зря на
    // прочие изменения состояния. ensureVisible после кадра: строка
    // могла ещё не перестроиться.
    ref.listen<int?>(appStateProvider.select((s) => s.selectedId), (
      previous,
      next,
    ) {
      if (next == null || next == previous) return;
      // Направление движения выделения: сравнили индексы в текущих
      // строках. Вниз → строка «прилипает» к низу (alignment ближе к 1),
      // вверх → к верху (ближе к 0). Программная смена (createNote и
      // т.п.) или первый вызов — по центру.
      final rows = ref.read(appStateProvider).rows;
      final prevIdx = previous == null
          ? -1
          : rows.indexWhere((r) => r.note.id == previous);
      final nextIdx = rows.indexWhere((r) => r.note.id == next);
      final double alignment;
      if (prevIdx < 0 || nextIdx < 0 || prevIdx == nextIdx) {
        alignment = 0.5;
      } else if (nextIdx > prevIdx) {
        alignment = 0.85; // вниз — ближе к нижнему краю
      } else {
        alignment = 0.15; // вверх — ближе к верхнему краю
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final ctx = _rowKeys[next]?.currentContext;
        if (ctx == null) return;
        // Прокручиваем ТОЛЬКО если строка не видна целиком: при
        // движении стрелкой в середине списка соседняя строка и так
        // на экране — дёргать прокрутку незачем. ensureVisible сам
        // этого не умеет: он всегда доводит цель до alignment, даже
        // если она уже видна.
        if (_isRowFullyVisible(ctx)) return;
        Scrollable.ensureVisible(
          ctx,
          alignment: alignment,
          // Без анимации: при автоповторе стрелок каждый шаг
          // прокручивает сразу в своём кадре (с анимацией вызовы
          // накладывались, и прокрутка «догоняла» после отпускания).
          duration: Duration.zero,
        );
      });
    });

    return CallbackShortcuts(
      bindings: {
        // Esc во время перетаскивания = вернуть на исходное место.
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_drag.dragging) _drag.cancel();
        },
        // Insert (без модификаторов) — «добавить задачу снизу» (та же
        // кнопка createNote, что «+» в нижней панели). Не срабатывает
        // во время правки: фокус у TextField, Insert вставляет/режим
        // вставки — этот шорткат в поле не дойдёт (CallbackShortcuts
        // срабатывает только когда фокус на предке; см. ниже — есть
        // проверка editingId).
        const SingleActivator(LogicalKeyboardKey.insert): () {
          if (state.editingId == null) appState.createNote();
        },
        // Alt+Insert — «добавить как ребёнка» от выделенной. Без
        // выделения — не действие (как и кнопка в нижней панели).
        const SingleActivator(LogicalKeyboardKey.insert, alt: true): () {
          if (state.editingId == null && state.selectedId != null) {
            appState.createChildNote();
          }
        },
        // Delete — удалить выделенную задачу: то же действие, что у
        // кнопки «Удалить» в шапке (_confirmAndDelete: диалог при
        // настройке deleteConfirm, иначе сразу). Условие в самом
        // биндинге, а не guard внутри колбэка: Shortcuts съедает
        // клавишу даже если колбэк ничего не делает. В режиме правки
        // Delete — обычная клавиша TextField (удалить символ вперёд):
        // если биндинг стоит всегда, TextField её не получит — правка
        // сломается. Без выделения или с открытой правкой биндинга
        // нет — клавиша уходит дальше (в TextField / в никуда).
        if (state.editingId == null && state.selectedId != null)
          const SingleActivator(LogicalKeyboardKey.delete): () {
            unawaited(_confirmAndDelete(state, appState));
          },
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () =>
            _undoIfIdle(appState, state),
        const SingleActivator(LogicalKeyboardKey.keyY, control: true): () =>
            _redoIfIdle(appState, state),
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
          shift: true,
        ): () =>
            _redoIfIdle(appState, state),
      },
      child: Shortcuts(
        // Слой клавиатурной навигации по списку (Windows). Стоит ВНУТРИ
        // CallbackShortcuts, чтобы Esc/Insert/Ctrl+Z имели приоритет и
        // не спорили с нашими интентами (интенты — только чистые
        // стрелки/Home/End/Enter). При правке/драге Action выключается —
        // клавиши уходят в TextField (см. keyboard/list_navigation.dart).
        // enabled — та же семантика, что у Actions внутри: в правке и
        // драге слой навигации выключен, клавиши идут в TextField.
        shortcuts: listNavigationShortcuts(
          enabled: state.editingId == null && state.dragPlan == null,
        ),
        child: Shortcuts(
          // Enter — только вне правки: в правке клавиша должна дойти
          // до TextField и завершить редактирование (onSubmitted/
          // \n в onChanged). Shortcuts поглощает клавишу при наличии
          // биндинга, поэтому в правке карта пустая.
          shortcuts: listEnterShortcuts(enabled: state.editingId == null),
          child: Shortcuts(
          // Команды над выделенной строкой (F2, Alt+Shift+↑/↓, ←/→).
          // Отдельный слой от навигации — разные клавиши, не конфликтуют.
          // enabled — та же семантика: в правке/драге ←/→ идут в
          // TextField (курсор), остальные (F2, Ctrl+Enter, Alt+Shift+*)
          // в поле не мешают и живут всегда.
          shortcuts: listActionsShortcuts(
            enabled: state.editingId == null && state.dragPlan == null,
          ),
          child: Actions(
            actions: {
              ...listNavigationActions(
                appState: appState,
                // Состояние читаем в момент вызова, а не в build: между
                // кадрами оно могло измениться.
                readState: () => ref.read(appStateProvider),
                // Шаг PgUp/PgDown — по реальной высоте viewport: сколько
                // строк влезает, столько и пропускаем. Строки разной
                // высоты — считаем по среднему (высота viewport / средняя
                // высота строки).
                pageStepResolver: _pageStep,
              ),
              ...listActionsActions(
                appState: appState,
                readState: () => ref.read(appStateProvider),
                // F2: задача → редактор, книга → свойства файла —
                // те же действия, что у кнопки «правка» шапки.
                onOpenEditor: () {
                  final s = ref.read(appStateProvider);
                  if (s.selectedId != null) {
                    _openEditor(s, appState);
                  } else if (s.selectedBook != null) {
                    _openFileProps(s);
                  }
                },
              ),
            },
            child: Shortcuts(
            // Слой режима правки (Esc = отменить). Внутри слоя списка:
            // Esc в правке доходит сюда, Esc вне правки — до
            // CallbackShortcuts драга. Enter не здесь: его ловит
            // TextField в task_row.dart (согласовано).
            shortcuts: editingShortcuts(),
            child: Actions(
              actions: editingActions(
                appState: appState,
                readState: () => ref.read(appStateProvider),
              ),
              child: Focus(
                focusNode: _keyboardFocus,
                child: Scaffold(
              body: SafeArea(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: appState.tapBackground,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ── Шапка: свой ряд на всю ширину ──────────────────────
                      // Фон непрозрачный (background): без него при
                      // прокрутке строки «просвечивали» за кнопками —
                      // шапка пропускала содержимое списка. Устройство
                      // панели общее с экраном «Обзор» (screen_chrome).
                      ScreenHeaderBar(
                        children: [
                          _iconBtn(
                            tooltip: 'Настройки вида',
                            icon: Icons.settings_outlined,
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const SettingsScreen(),
                              ),
                            ),
                          ),
                          if (state.globalOn('undoRedoButtons')) ...[
                            _iconBtn(
                              tooltip: 'Отменить (${state.undoDepth})',
                              icon: Icons.undo,
                              onPressed: state.undoDepth > 0
                                  ? appState.undo
                                  : null,
                            ),
                            _iconBtn(
                              tooltip: 'Повторить (${state.redoDepth})',
                              icon: Icons.redo,
                              onPressed: state.redoDepth > 0
                                  ? appState.redo
                                  : null,
                            ),
                          ],
                          if (selectedId != null)
                            _iconBtn(
                              tooltip: 'Изменить задачу',
                              icon: Icons.edit_outlined,
                              onPressed: () => _openEditor(state, appState),
                            ),
                          // Книга выделена — та же «правка» открывает свойства
                          // файла (шаг 3). Кнопка одна на оба случая:
                          // выделения взаимоисключимы.
                          if (state.selectedBook != null)
                            _iconBtn(
                              tooltip: 'Свойства файла',
                              icon: Icons.edit_outlined,
                              onPressed: () => _openFileProps(state),
                            ),
                          // Калькулятор и обзор — ДВЕ независимые кнопки
                          // рядом: видимость калькулятора — настройка
                          // программы «Кнопка калькулятора», обзор
                          // появляется, когда его включили удержанием в
                          // калькуляторе. Одна другую не выключает.
                          if (state.globalOn('reviewsButton'))
                            _iconBtn(
                              tooltip: 'Калькулятор',
                              icon: Icons.calculate_outlined,
                              onPressed: () => showCalculatorDialog(context),
                            ),
                          if (state.reviewsEnabled)
                            _iconBtn(
                              tooltip: 'Обзор',
                              icon: Icons.insights,
                              onPressed: _openReviews,
                            ),
                          const Spacer(),
                          // Удаление — правый угол: подальше от случайных
                          // тапов; только иконка.
                          if (selectedId != null)
                            _iconBtn(
                              tooltip: 'Удалить задачу',
                              icon: Icons.delete_outline,
                              onPressed: () =>
                                  _confirmAndDelete(state, appState),
                            ),
                        ],
                      ),
                      // Разделитель под шапкой — как снизу перед нижней
                      // панелью: тонкая полоска textSecondary. Симметрия
                      // и чёткая граница «шапка / список».
                      const ScreenDivider(),
                      // ── Список ─────────────────────────────────────────────
                      Expanded(
                        child: state.rows.isEmpty
                            ? const Center(
                                child: Text(
                                  'Заметок нет.\nНажмите «+» внизу.',
                                  textAlign: TextAlign.center,
                                  style: AppAppearance.previewStyle,
                                ),
                              )
                            : Builder(
                                builder: (context) {
                                  final plan = state.dragPlan;

                                  if (plan == null) {
                                    // Обычный режим: строки как есть.
                                    return SingleChildScrollView(
                                      controller: _scroll,
                                      child: Column(
                                        key: _listKey,
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          for (
                                            var i = 0;
                                            i < state.rows.length;
                                            i++
                                          ) ...[
                                            // Шапка дней: над первой привычкой
                                            // в подряд идущей группе привычек.
                                            if (_isHabitGroupStart(
                                              state.rows,
                                              i,
                                            ))
                                              _habitDaysHeader(),
                                            TaskRow(
                                              key: _rowKey(
                                                state.rows[i].note.id,
                                              ),
                                              task: state.rows[i],
                                              isSelected:
                                                  state.rows[i].note.id ==
                                                  selectedId,
                                              isEditing:
                                                  state.rows[i].note.id ==
                                                  state.editingId,
                                              dragController: _drag,
                                            ),
                                            // Виртуальных строк внешней папки
                                            // больше нет: задача-папка сама
                                            // показывается строкой с иконкой
                                            // папки (в task_row.dart). Чтение
                                            // книг (reader_screen и т.п.) не
                                            // удалено — только не вставляется
                                            // поддерево в список.
                                          ],
                                        ],
                                      ),
                                    );
                                  }

                                  // Режим драга: рисуем план — тащимая строка
                                  // уже на своём будущем месте. Ключи строк
                                  // ТЕ ЖЕ, что в обычном режиме (см.
                                  // _rowKey): иначе элемент тащимой строки
                                  // уничтожается при входе в превью вместе с
                                  // распознавателем долгого нажатия — на
                                  // Android драг обрывается сразу после
                                  // старта (превью появилось, движение
                                  // пальца до него уже не доходит).
                                  return SingleChildScrollView(
                                    controller: _scroll,
                                    child: Column(
                                      key: _listKey,
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (
                                          var i = 0;
                                          i < plan.rows.length;
                                          i++
                                        )
                                          TaskRow(
                                            key: _rowKey(
                                              plan.rows[i].note.id,
                                            ),
                                            task: plan.rows[i],
                                            isSelected:
                                                plan.rows[i].note.id ==
                                                selectedId,
                                            isEditing: false,
                                            dragController: _drag,
                                            isDragging:
                                                plan.rows[i].note.id ==
                                                _drag.draggedId,
                                            intoMode:
                                                plan.into &&
                                                plan.rows[i].note.id ==
                                                    _drag.draggedId,
                                            dragChildCount:
                                                plan.rows[i].note.id ==
                                                    _drag.draggedId
                                                ? plan.subtreeRows - 1
                                                : 0,
                                          ),
                                        // Гэп-призрак: невидимая зона прицела
                                        // «в конец» (физически существует —
                                        // см. _buildDropGap).
                                        _buildDropGap(),
                                      ],
                                    ),
                                  );
                                },
                              ),
                      ),
                      // ── Нижняя панель с кнопками (как в редакторе) ─────────
                      // «+» всегда справа. Левее: в режиме правки — галочка
                      // «сохранить»; без правки и при выделении — «добавить
                      // как ребёнка»; без выделения — ничего.
                      const ScreenDivider(),
                      // «+» всегда справа. Левее — контекстная кнопка
                      // (галочка правки или «как ребёнка»), ещё левее —
                      // «Добавить список» (универсальная, видна всегда).
                      // Слева у края — кнопка быстрого действия выделенной
                      // задачи (если у неё выбрано такое действие).
                      // Ряд — общий ScreenBottomBar (как на экране обзоров).
                      ScreenBottomBar(
                        children: [
                          // Быстрое действие выделенной задачи — слева.
                          // «ничего»/нет файлов/таймер выключен — пусто.
                          if (selectedRow != null)
                            TaskQuickActionButton(task: selectedRow),
                          // Пустое место панели: удержание 1 с прячет
                          // обзоры (режим калькулятора).
                          ScreenBottomBarHoldArea(onHold: _hideReviews),
                          ToggleIconButton(
                            tooltip: 'Добавить список задач',
                            icon: Icons.playlist_add,
                            active: false,
                            onPressed: () => showBatchCreateDialog(context),
                          ),
                          const SizedBox(width: 6),
                          if (state.editingId != null) ...[
                            ToggleIconButton(
                              tooltip: 'Сохранить изменения',
                              icon: Icons.check,
                              active: false,
                              onPressed: appState.commitEditing,
                            ),
                            const SizedBox(width: 6),
                          ] else if (selectedId != null) ...[
                            ToggleIconButton(
                              tooltip: 'Добавить как ребёнка',
                              icon: Icons.subdirectory_arrow_right,
                              active: false,
                              onPressed: appState.createChildNote,
                            ),
                            const SizedBox(width: 6),
                          ],
                          ToggleIconButton(
                            tooltip: 'Добавить задачу',
                            icon: Icons.add,
                            active: false,
                            onPressed: appState.createNote,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
            ),
          ),
          ),
          ),
        ),
      ),
    );
  }

  void _undoIfIdle(AppState appState, AppStateData state) {
    if (state.editingId == null && state.undoDepth > 0) appState.undo();
  }

  void _redoIfIdle(AppState appState, AppStateData state) {
    if (state.editingId == null && state.redoDepth > 0) appState.redo();
  }

  // ── «Доступ ко всем файлам» (Android): разовый вопрос при запуске ────

  /// Права нет и для этой версии приложения ещё не спрашивали —
  /// показываем диалог (один раз на версию: маркер в settings; обычный
  /// перезапуск молчит, обновление без права спросит снова). «Выдать
  /// доступ» — системный экран тумблера (своего диалога у права нет);
  /// вернулся — статус перечитывается, закэшленные пустые листинги
  /// сбрасываются, книги появляются без перезапуска. Windows — тишина.
  Future<void> _checkAllFilesAccess() async {
    final access = ref.read(allFilesAccessProvider);
    if (!await access.shouldAskOnStartup()) return;
    if (!mounted) return;
    final grant = await showDialog<bool>(
      context: context,
      barrierDismissible: false, // выбор явный: «выдать» или «позже»
      builder: (ctx) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('Доступ к файлам'),
              const SizedBox(height: 4),
              const Text(
                'Для чтения внешних папок нужен доступ ко всем файлам. '
                'Без него внешние папки будут показываться пустыми.',
                style: TextStyle(
                  fontSize: AppAppearance.previewFontSize,
                  color: AppAppearance.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 6,
                runSpacing: 4,
                children: [
                  DialogButton(
                    label: 'позже',
                    onTap: () => Navigator.pop(ctx, false),
                  ),
                  DialogButton(
                    label: 'выдать доступ',
                    emphasized: true,
                    onTap: () => Navigator.pop(ctx, true),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    // Спросили для этой версии — молчим до обновления (какой бы
    // кнопкой диалог ни закрыли).
    await access.markAsked();
    if (grant != true) return;
    final granted = await access.request();
    if (!granted || !mounted) return;
    // До выдачи права листинги могли прийти пустыми и закэшлиться —
    // нечитанные папки переспросятся при следующем показе.
    ref.read(externalTreeProvider.notifier).invalidateListings();
  }

  // ── «Скрывать через время»: дозревшие задачи прячутся сами ────────

  /// Перепланировать скрытие: ищем ближайший момент, когда видимая
  /// выполненная задача «дозреет» до порога, и ставим ОДИН будильник
  /// на него. Не тикаем вслепую: пока прятать нечего — работы ноль,
  /// а задача исчезает ровно в срок (важно при отладочном пороге 5 с).
  /// Режим не «через время» — будильника нет вовсе.
  void _scheduleHideLate() {
    _hideLateTimer?.cancel();
    _hideLateTimer = null;
    final appState = ref.read(appStateProvider.notifier);
    final vis = appState.visibilitySettings;
    if (vis.completedVisibility != CompletedVisibility.hideLateCompleted) {
      return;
    }
    DateTime? nearest;
    for (final r in ref.read(appStateProvider).rows) {
      final done = r.note.doneAt;
      if (done == null) continue;
      final ripeAt = done.add(vis.hideCompletedAfter);
      if (nearest == null || ripeAt.isBefore(nearest)) nearest = ripeAt;
    }
    if (nearest == null) return; // прятать нечего
    final delay = nearest.difference(DateTime.now());
    if (delay.isNegative) {
      // Уже дозрела — спрятать сейчас; новое состояние снова придёт
      // в ref.listen и перепланирует будильник.
      appState.refresh();
      return;
    }
    _hideLateTimer = Timer(delay, () {
      if (!mounted) return;
      ref.read(appStateProvider.notifier).refresh();
    });
  }

  Future<void> _confirmAndDelete(AppStateData state, AppState appState) async {
    final sel = state.selectedId;
    if (sel == null) return;
    UiTask? row;
    for (final r in state.rows) {
      if (r.note.id == sel) {
        row = r;
        break;
      }
    }
    if (row == null) return;

    // Диалог — только если включена настройка deleteConfirm.
    if (state.globalOn('deleteConfirm')) {
      final title = row.note.title;
      // Пустой заголовок — без имени в диалоге (согласовано):
      // пусто так пусто, заглушек нигде не осталось.
      final contentText = title.isEmpty
          ? 'Задача и всё её содержимое уйдёт в корзину.\n'
                'Отмена вернёт всё на место.'
          : '«$title» и всё её содержимое уйдёт в корзину.\n'
                'Отмена вернёт всё на место.';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Удалить задачу?'),
          content: Text(contentText),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Удалить'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }

    await appState.deleteSelected();
  }

  /// Прямоугольник видимой части списка в координатах экрана —
  /// для автопрокрутки драга и перевода координат.
  Rect _listViewportRect() {
    final ctx = _listKey.currentContext;
    if (ctx == null) return Rect.zero;
    final box = ctx.findRenderObject();
    if (box is! RenderBox || !box.attached) return Rect.zero;
    // берём окно прокрутки (viewport), а не весь контент
    final scrollBox = box.parent;
    if (scrollBox is RenderBox) {
      final pos = scrollBox.localToGlobal(Offset.zero);
      return pos & scrollBox.size;
    }
    return Rect.zero;
  }

  /// Шаг PgUp/PgDown: сколько видимых строк пропустить, чтобы «уехать
  /// на страницу». Считаем по высоте viewport и средней высоте строки
  /// (строки разной высоты — привычки выше, перенос текста тоже).
  /// Пустой список или нет scroll-контекста — фолбэк AppState.pageStep.
  /// Минимум 1: даже если строки гигантские, PgDown сдвигает хоть на
  /// строку (иначе клавиша «не работает»).
  int _pageStep() {
    if (!_scroll.hasClients) return AppState.pageStep;
    final viewport = _scroll.position.viewportDimension;
    if (viewport <= 0) return AppState.pageStep;
    // Средняя высота: суммарная высота контента / число строк.
    final content = _scroll.position.maxScrollExtent + viewport;
    final rows = ref.read(appStateProvider).rows.length;
    if (rows <= 0 || content <= 0) return AppState.pageStep;
    final avgRow = content / rows;
    if (avgRow <= 0) return AppState.pageStep;
    final step = (viewport / avgRow).round();
    return step < 1 ? 1 : step;
  }

  /// Строка целиком в видимой области списка? Если да — прокрутка не
  /// нужна: ensureVisible иначе доводит её до alignment, даже когда
  /// она уже на экране (внизу списка жмём ↑ — соседняя строка видна,
  /// а её тащит к верхнему краю). Сравниваем прямоугольник строки с
  /// прямоугольником viewport в глобальных координатах.
  bool _isRowFullyVisible(BuildContext rowCtx) {
    final rowBox = rowCtx.findRenderObject();
    if (rowBox is! RenderBox || !rowBox.attached) return false;
    final viewport = _listViewportRect();
    if (viewport == Rect.zero) return false;
    final topLeft = rowBox.localToGlobal(Offset.zero);
    final rowRect = topLeft & rowBox.size;
    return rowRect.top >= viewport.top && rowRect.bottom <= viewport.bottom;
  }

  /// Фиктивный гэп внизу списка: невидимый, но ФИЗИЧЕСКИ существующий —
  /// это «прицельная строка №N+1», благодаря ей курсор ниже последней
  /// строки означает «в конец» (растяжимый хвост). Убрать контейнер
  /// нельзя — сломается прицел «ниже всех».
  Widget _buildDropGap() {
    return Container(
      height: AppAppearance.dropGapHeight,
      margin: const EdgeInsets.only(top: 2),
    );
  }

  Future<void> _openEditor(AppStateData state, AppState appState) async {
    final sel = state.selectedId;
    if (sel == null) return;
    await appState.openEditor(sel);
    if (!mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => EditorScreen(noteId: sel)));
  }

  /// Удержание 1 секунда на пустом месте нижней панели: обзоры прячутся.
  /// Калькулятор и его галочка в настройках не трогаются — включить
  /// обзоры обратно можно только удержанием в калькуляторе.
  Future<void> _hideReviews() async {
    await ref.read(appStateProvider.notifier).setReviewsMode(false);
  }

  /// Переход на экран «Обзор». Обратно — своим ходом (кнопка
  /// «Список задач» в шапке обзоров): главный экран остаётся под ним
  /// со своим выделением и прокруткой.
  Future<void> _openReviews() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ReviewsScreen()),
    );
  }

  /// Свойства файла выделенной книги (шаг 3): экран принимает (алиас,
  /// путь внутри алиаса) — путь выделения разрешаем по алиасам здесь
  /// (алиасы локальны для устройства, а экран свойств о них не думает).
  /// Выделение не снимаем и правку не трогаем: экран поверх, список под
  /// ним как был; строки перерисуются версией файлов после сохранения.
  Future<void> _openFileProps(AppStateData state) async {
    final path = state.selectedBook;
    if (path == null) return;
    (String, String)? target;
    try {
      target = await ref.read(folderAliasRepositoryProvider).locate(path);
    } catch (_) {
      target = null;
    }
    final t = target;
    if (!mounted || t == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FilePropsScreen(alias: t.$1, relPath: t.$2),
      ),
    );
  }

  /// Первая в группе подряд идущих привычек (согласовано: шапка дней
  /// рисуется только над первой). Привычка = есть конфиг в атрибутах.
  bool _isHabitGroupStart(List<UiTask> rows, int index) {
    final isHabit = rows[index].attrs.containsKey(FieldCodes.habitConfig);
    if (!isHabit) return false;
    if (index == 0) return true;
    return !rows[index - 1].attrs.containsKey(FieldCodes.habitConfig);
  }

  /// Шапка мини-истории: 4 дня — число месяца и день недели,
  /// выровнены по колонкам ячеек (22 + 2 отступа, как в строке).
  Widget _habitDaysHeader() {
    const wd = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];
    final today = DateTime.now();
    final days = [
      for (var i = 3; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i),
    ];
    return Padding(
      padding: const EdgeInsets.only(left: 0, top: 2, bottom: 1),
      child: Row(
        children: [
          const Spacer(),
          for (final d in days)
            SizedBox(
              width: 24, // 22 ячейка + 2 отступы, как в _habitCell
              child: Column(
                children: [
                  Text(
                    '${d.day}',
                    style: const TextStyle(
                      fontSize: 9,
                      color: AppAppearance.textPrimary,
                    ),
                  ),
                  Text(
                    wd[d.weekday - 1],
                    style: const TextStyle(
                      fontSize: 9,
                      color: AppAppearance.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          // 6 — как правый отступ строки: колонки встают ровно
          // над центрами ячеек мини-истории.
          const SizedBox(width: 6),
        ],
      ),
    );
  }

  /// Кнопка шапки: 30×30 с рамкой — визуал как у кнопок нижней панели
  /// (ToggleIconButton), но одноразового действия (BorderedIconButton).
  /// Все кнопки шапки собраны через этот хелпер — единый размер и
  /// плотность в одном месте. Horizontal padding 3 = 6px зазор между
  /// соседними кнопками (совпадает с зазором нижней панели).
  Widget _iconBtn({
    required String tooltip,
    required IconData icon,
    VoidCallback? onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: BorderedIconButton(
        tooltip: tooltip,
        icon: icon,
        onPressed: onPressed,
      ),
    );
  }
}
