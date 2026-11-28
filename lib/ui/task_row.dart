// ─────────────────────────────────────────────────────────────────────────
// task_row.dart — одна строка списка: показ и инлайн-правка
//
// Режим ПОКАЗ: стрелка (если есть дети) → ползунок? → чекбокс? →
//   заголовок? → текст заметки (N строк)? — всё по RowView из решателя.
// Режим ПРАВКА: на месте заголовка TextField (Enter = «готово»,
//   многострочность — только в полном редакторе, замечание №3),
//   остальное остаётся видимым рядом (решение согласовано).
// TextField в правке показываем ВСЕГДА — иначе при скрытом настройкой
// заголовке его нельзя было бы даже ввести.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart' show FieldCodes;
import '../core/debug_trace.dart'; // ВРЕМЕННО: трассировка
import '../core/media/media_gallery.dart' show hasAnyMedia;
import '../core/media/media_thumb_source.dart' show MediaThumbSpec;
import '../core/view/view_elements.dart' show previewFull, previewHide;
import '../state/app_state.dart'
    show
        UiTask,
        appStateProvider,
        externalGatewayProvider,
        externalTreeProvider;
import '../state/timer_quick_visibility.dart'
    show timerQuickVisibilityProvider;
import '../state/media_providers.dart'
    show aliasPathResolverProvider, mediaCacheProvider;
import 'appearance.dart';
import 'drag_controller.dart';
import '../core/habit/habit_config.dart';
import '../core/habit/habit_score.dart' show habitStrengthToday;
import 'habit_ring.dart';
import 'habit_history.dart' show editHabitMark, habitValueShort;
import 'media/drawing_preview_row.dart';
import 'media/media_preview_row.dart';
import 'calendar/task_calendar_row.dart';
import '../core/timer/task_timer.dart';
import 'timer/task_timer_row.dart';

import 'package:flutter/gestures.dart' show PointerDeviceKind;

class TaskRow extends ConsumerStatefulWidget {
  const TaskRow({
    super.key,
    required this.task,
    required this.isSelected,
    required this.isEditing,
    required this.dragController,
    this.hidden = false,
    this.isDragging = false,
    this.dragChildCount = 0,
    this.intoMode = false,
  });

  final UiTask task;
  final bool isSelected;
  final bool isEditing;

  /// Тащимая строка в превью: слегка «приподнята» тенью.
  final bool isDragging;

  /// Сколько строк едет с папкой (для пометки «+N»).
  final int dragChildCount;

  /// Стрелка «внутрь»: дроп сделает ребёнком (курсор в полоске).
  final bool intoMode;

  /// Дирижёр перетаскивания: холдер строки говорит ему start/update/end.
  final DragController dragController;

  /// Скрыта ли строка: остаётся В ДЕРЕВЕ, но не видна и места не
  /// занимает (Offstage). Включается на время перетаскивания ЭТОЙ
  /// строки — чтобы «ухо» (слушатель жеста холдера) продолжало
  /// получать события мыши до самого отпускания.
  final bool hidden;

  @override
  ConsumerState<TaskRow> createState() => _TaskRowState();
}

class _TaskRowState extends ConsumerState<TaskRow> {
  // Контроллер хранит ТЕКСТ, FocusNode — ФОКУС (у кого курсор).
  // Это два разных объекта: у ручки нет страниц, у блокнота нет чернил.
  TextEditingController? _controller;
  FocusNode? _focusNode;

  // «Фоторамка» строки: RepaintBoundary умеет отдать содержимое
  // готовой КАРТИНКОЙ. При взятии за холдер делаем снимок — и дальше
  // тень рисует снимок, а не «копию строки на скорую руку».
  final GlobalKey _repaintKey = GlobalKey();
  @override
  void initState() {
    super.initState();
    // Если виджет создаётся СРАЗУ в режиме правки (создание задачи
    // через «+» — новый TaskRow с isEditing: true), didUpdateWidget
    // не вызовется: перехода false → true не было. Контроллер и узел
    // фокуса создаём здесь же — иначе TextField остаётся без них,
    // и запрос фокуса ниже тихо пропускается.
    if (widget.isEditing) {
      _controller = TextEditingController(text: widget.task.note.title);
      _focusNode = FocusNode();
    }
    // Медиа: если задача имеет вложения (код 24), путь к файлам
    // собирается из кэша путей алиасов. Кэш ленивый — подгружаем один
    // раз, без await: превью появится, когда пути приедут.
    if (widget.task.attrs[FieldCodes.mediaAttachments] != null ||
        widget.task.attrs[FieldCodes.mediaGallery] == '1') {
      // ignore: discarded_futures
      ref.read(externalTreeProvider.notifier).ensureAliases();
    }
  }

  @override
  void didUpdateWidget(TaskRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isEditing && !oldWidget.isEditing) {
      // Вход в правку: контроллер — со старым заголовком, узел — новый.
      _controller?.dispose();
      _focusNode?.dispose();
      _controller = TextEditingController(text: widget.task.note.title);
      _focusNode = FocusNode();
    } else if (!widget.isEditing && oldWidget.isEditing) {
      // Выход из правки: оба больше не нужны.
      _controller?.dispose();
      _controller = null;
      _focusNode?.dispose();
      _focusNode = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _focusNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final note = task.note;
    final view = task.rowView;
    final appState = ref.read(appStateProvider.notifier);
    final done = note.doneAt != null;
    final collapsed = task.attrs[FieldCodes.collapsed] == '1';

    // Медиа: смотрим провайдеры один раз. hasAnyMedia — быстрая проверка
    // (код 23 или непустой 24); если медиа нет — провайдеры не трогаем
    // вовсе (обычные задачи не платят за медиа-инфраструктуру).
    final bool showMedia = hasAnyMedia(task.attrs);
    // ВРЕМЕННО: строки без медиа не печатаем — иначе лог тонет
    if (showMedia) trace('row', 'build id=${note.id} media=true');
    // AsyncValue.value — nullable в Riverpod 3.x (valueOrNull — старое имя).
    // Оба превью-источника скрыты настройкой вида — кэш не открываем.
    final mediaCache = showMedia && (view.pinned || view.media)
        ? ref.watch(mediaCacheProvider).value
        : null;

    // Закреплённый рисунок (код 28): показываем ПЕРВЫМ — раньше
    // закреплённых файлов и медиа галереи. Незакреплённый рисунок в
    // строке не показывается.
    final drawingScene = task.attrs[FieldCodes.drawing];
    final drawingPinned = task.attrs[FieldCodes.drawingPinned] == '1';

    // Таймер/секундомер задачи (код 30): в строке — только табло и
    // кнопки пуск/пауза/сброс (настройки режима — в редакторе).
    final timerSettings = taskTimerFromJson(task.attrs[FieldCodes.timer]);
    // Кнопка быстрого действия показала скрытый таймер: он виден, пока
    // идёт или стоит на паузе (сброс возвращает скрытость).
    final timerShownByQuickAction = ref.watch(
      timerQuickVisibilityProvider.select((ids) => ids.contains(note.id)),
    );

    // Привычка? Конфиг + сила «сегодня» (новый слой, как в Loop:
    // скользящее окно по вычисленным записям). Отметки — в UiTask.
    final HabitConfig? habit;
    final double strength;
    if (task.attrs.containsKey(FieldCodes.habitConfig)) {
      habit = habitConfigFromJson(task.attrs[FieldCodes.habitConfig]!);
      strength = habit == null
          ? 0
          : habitStrengthToday(
              habit,
              task.note.createdAt,
              task.habitMarks,
            );
    } else {
      habit = null;
      strength = 0;
    }

    // ── Заголовок: правка или показ ─────────────────────────────────────
    Widget? titleWidget; // может быть null: пустой заголовок — пусто
    if (widget.isEditing) {
      titleWidget = TextField(
        controller: _controller,
        focusNode: _focusNode, // «блокнот» и «ручка» — теперь каждый на месте
        // Фокус просим КАДР СПУСТЯ (см. ниже): если просить сразу,
        // клик, открывший правку, успевает сам забрать фокус — и курсора
        // не видно, приходится кликать третий раз (замечание №1).
        style: AppAppearance.titleStyle(),
        // Длинный заголовок ПЕРЕНОСИТСЯ на новую строку, а не скроллится
        // вбок: maxLines: null разрешает расти по высоте, а строка списка
        // подстраивается сама (Row внутри Expanded умеет). При этом Enter
        // по-прежнему = «готово»: на мобильном — через textInputAction.done
        // (кнопка «готово»), на десктопе — через проверку \n в onChanged
        // ниже (физический Enter при maxLines: null вставляет перенос,
        // который мы тут же вырезаем и сохраняем).
        maxLines: null,
        textInputAction: TextInputAction.done,
        // Клавиатура начинает с заглавной буквы. Нативная подсказка
        // платформе (Android/Gboard её соблюдают); жёсткой капитализации
        // через inputFormatters не делаем — пользователь может сознательно
        // стереть заглавную и начать со строчной.
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          isDense: true,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          // Впритык к тексту: IntrinsicHeight фиксирует высоту строки,
          // и «пышные» отступы поля переполняли её на 8px (оверфлоу
          // при правке пустой задачи). 2px сверху/снизу — только курсору.
          contentPadding: EdgeInsets.symmetric(vertical: 2),
          constraints: BoxConstraints(minHeight: 0),
          isCollapsed: false,
        ),
        onChanged: (text) {
          // Enter на физической клавиатуре (десктоп) при maxLines: null
          // приходит как вставка \n. Ловим его здесь, вырезаем и
          // завершаем правку — «Enter = готово» остаётся как раньше.
          // На мобильном Enter приходит как textInputAction.done
          // (см. onSubmitted ниже) — туда \n не попадает.
          if (text.contains('\n') || text.contains('\r')) {
            final clean = text.replaceAll(RegExp(r'[\n\r]'), '');
            _controller!.value = TextEditingValue(
              text: clean,
              selection: TextSelection.collapsed(offset: clean.length),
            );
            appState.updateDraft(clean);
            appState.commitEditing();
            return;
          }
          appState.updateDraft(text);
        },
        onSubmitted: (_) => appState.commitEditing(),
      );
      // «Кадр спустя»: окно правки уже на экране, клик-помеха закончился —
      // теперь фокус в безопасности. Спрашиваем у ФОКУС-узла, не у текста.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final node = _focusNode;
        if (mounted && widget.isEditing && node != null && !node.hasFocus) {
          node.requestFocus();
        }
      });
    } else if (view.title) {
      // Пустой заголовок — НЕ заглушка «(без названия)»: пусто так пусто
      // (согласовано). Место заголовка займёт примечание.
      titleWidget = note.title.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(note.title, style: AppAppearance.titleStyle()),
            );
    } else {
      titleWidget = const SizedBox.shrink();
    }

    // ── Текст заметки ────────────────────────────────────────────────────
    // У привычек мини-история справа — текст в строке сжимаем: без
    // срока (его нет) и с ограничением примечания двумя строками.
    final bool showPreview =
        view.note &&
        view.previewLines != previewHide &&
        note.content.isNotEmpty &&
        habit == null;
    final Widget? previewWidget = showPreview
        ? Text(
            note.content,
            maxLines: view.previewLines == previewFull
                ? null
                : view.previewLines,
            overflow: view.previewLines == previewFull
                ? TextOverflow.clip
                : TextOverflow.ellipsis,
            style: AppAppearance.previewStyle,
          )
        : null;

    // ── Стрелка свернуть/развернуть ──────────────────────────────────────
    // Фиксированная ширина 26 — ВСЕГДА, даже без детей: включение
    // стрелки (у задачи появились дети) не сдвигает заголовок.
    // Так чекбоксы у соседних строк уровня стоят в одну колонку
    // (замечание №5, вариант «а»). Слот ЧЕКБОКСА, в отличие от стрелки,
    // при скрытии настройкой места не держит (см. checkboxWidget ниже):
    // ширина текста важнее единой вертикали флажков.
    // Стрелка — только по РЕАЛЬНЫМ детям. У задачи-папки (код 21)
    // виртуальных детей больше нет — сворачивать нечего.
    final Widget arrowWidget = SizedBox(
      width: 26,
      height: 26,
      child: task.hasChildren
          ? IconButton(
              iconSize: AppAppearance.iconSize,
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => appState.collapseToggle(note.id),
              icon: Icon(collapsed ? Icons.chevron_right : Icons.expand_more),
            )
          : null,
    );

    // ── Чекбокс / кольцо привычки ────────────────────────────────────────
    // У привычки вместо чекбокса — кольцо силы (тап по кольцу ничего
    // не делает, согласовано); отметки — в мини-истории справа.
    //
    // Чекбокс скрыт настройкой — ПУСТОГО МЕСТА НЕ ДЕРЖИМ: заголовок и
    // примечание занимают всю ширину. Цена — строки со скрытым чекбоксом
    // смещаются левее строк с чекбоксом (общая колонка флажков остаётся
    // только среди строк, где чекбокс включён). Сознательный выбор в
    // пользу ширины текста, а не визуальной сетки (согласовано).
    // Задача-папка (код 21/23) отдельной иконкой в списке НЕ помечается:
    // иконка папки убрана по просьбе, строка выглядит как обычная.
    // Приоритет: привычка > чекбокс.
    final Widget checkboxWidget = habit != null
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: HabitRing(strength: strength, size: 22),
          )
        : view.checkbox
            ? SizedBox(
                width: 26,
                height: 26,
                child: Checkbox(
                  value: done,
                  materialTapTargetSize:
                      MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  onChanged: (_) =>
                      appState.toggleDoneWithRecurrence(note.id),
                ),
              )
            : const SizedBox.shrink();

    // RepaintBoundary — «фоторамка»: содержимое строки можно снять
    // в картинку (для тени при перетаскивании).
    // Обёртка Offstage стоит ЗДЕСЬ ВСЕГДА — и когда строка видна.
    // Структура виджета НЕ должна меняться между «видима» и «скрыта»:
    // иначе Flutter пересоздаст всё поддерево, и слушатель жеста
    // холдера умрёт. Переключается только флаг offstage.
    return Offstage(
      offstage: widget.hidden,
      child: Listener(
        // Мышь: «нажал и повёл». ТОЛЬКО события мыши: касания пальцем
        // здесь не трогаем — иначе прокрутка списка пальцем стартовала
        // бы драг. Палец обслуживает GestureDetector ниже (долгое
        // нажатие), мышь — только этот Listener.
        onPointerDown: (e) {
          if (e.kind == PointerDeviceKind.mouse) {
            widget.dragController.pointerDown(e.position, task);
          }
        },
        onPointerMove: (e) {
          if (e.kind == PointerDeviceKind.mouse) {
            widget.dragController.pointerMove(e.position);
          }
        },
        onPointerUp: (e) {
          if (e.kind == PointerDeviceKind.mouse) {
            widget.dragController.pointerUp();
          }
        },
        onPointerCancel: (e) {
          if (e.kind == PointerDeviceKind.mouse) {
            widget.dragController.pointerCancel();
          }
        },
        child: Padding(
          padding: widget.isDragging
              ? const EdgeInsets.fromLTRB(2, 2, 2, 5)
              : EdgeInsets.zero,
          child: DecoratedBox(
            position: DecorationPosition.background,
            decoration: BoxDecoration(
              color: AppAppearance.background,
              boxShadow: widget.isDragging
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 7,
                        spreadRadius: 0,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: RepaintBoundary(
              key: _repaintKey,
              child: Container(
                // Фон + подчёркивание — в одном decoration (Container не берёт
                // color и decoration вместе).
                decoration: widget.isDragging
                    ? BoxDecoration(color: AppAppearance.background)
                    : BoxDecoration(
                        color: widget.isSelected
                            ? AppAppearance.selection
                            : AppAppearance.background,
                        border: const Border(
                          bottom: BorderSide(
                            color: Color(0x22000000), // потолще и чуть темнее
                            width: 1.0,
                          ),
                        ),
                      ),
                padding: EdgeInsets.only(
                  left: 4.0 + task.depth * AppAppearance.indentPerDepth,
                  right: 6,
                  top: AppAppearance.rowVerticalPadding,
                  bottom: AppAppearance.rowVerticalPadding,
                ),
                child: GestureDetector(
                  // Палец: долгое нажатие в любом месте строки = взять её.
                  // supportedDevices: только касания — мышь здесь ни при чём.
                  supportedDevices: const {PointerDeviceKind.touch},
                  onLongPressStart: (d) =>
                      widget.dragController.start(d.globalPosition, task),
                  onLongPressMoveUpdate: (d) =>
                      widget.dragController.update(d.globalPosition),
                  onLongPressEnd: (_) => widget.dragController.end(),
                  onLongPressCancel: () => widget.dragController.cancel(),
                  child: InkWell(
                    onTap: () => appState.tapRow(note.id),
                    child: Row(
                      // start: всё от верхнего края — положение текста рулит ТОЛЬКО
                      // отступом в titleWidget (одна цифра, предсказуемый результат).
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        arrowWidget,
                        checkboxWidget,
                        const SizedBox(width: 4),
                        Expanded(
                          // Раскладка строки (согласована):
                          //   слева — отступ вложенности, стрелка, чекбокс (снаружи);
                          //   центр — заголовок, под ним примечание; переносятся;
                          //   справа — бейдж срока, вертикально по ЦЕНТРУ строки.
                          //
                          // БЕЗ IntrinsicHeight: он «замораживал» высоту строки,
                          // и TextField инлайн-правки (он выше простого Text)
                          // переполнял её — жёлто-чёрная плашка. Row+center сам
                          // центрирует бейдж по текущей высоте центральной колонки:
                          // строка растёт (правка, перенос текста) — бейдж
                          // перецентруется, заморозке взяться неоткуда.
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (view.title && titleWidget != null)
                                      titleWidget,
                                    if (previewWidget != null) ...[
                                      const SizedBox(height: 1),
                                      previewWidget,
                                    ],
                                    // Закреплённый рисунок — до медиа:
                                    // рисунок → закреплённые файлы →
                                    // медиа закреплённой папки. Скрывается
                                    // переключателем «Рисунок» (вид задачи).
                                    if (view.drawing &&
                                        drawingScene != null &&
                                        drawingScene.isNotEmpty &&
                                        drawingPinned)
                                      DrawingPreviewRow(
                                        noteUuid: note.uuid,
                                        scene: drawingScene,
                                      ),
                                    // Медиа-превью (Phase 1B): только
                                    // если у задачи вообще есть медиа
                                    // (код 23 или непустой 24) и кэш
                                    // тумбнейлов уже открыт. Обычные
                                    // задачи — без изменений. Источники
                                    // скрываются раздельно: «Закреплено»
                                    // (код 24) и «Медиа» (код 23).
                                    if (mediaCache != null &&
                                        (view.pinned || view.media))
                                      MediaPreviewRow(
                                        attrs: task.attrs,
                                        gateway: ref.watch(
                                          externalGatewayProvider,
                                        ),
                                        aliasPathResolver: ref.watch(
                                          aliasPathResolverProvider,
                                        ),
                                        cache: mediaCache,
                                        includeAttachments: view.pinned,
                                        includeGallery: view.media,
                                        pathFor: (MediaThumbSpec s) {
                                          final root = ref
                                              .read(
                                                externalTreeProvider
                                                    .notifier,
                                              )
                                              .rootPathOf(s.alias);
                                          if (root == null) return '';
                                          return '$root/${s.relPath}';
                                        },
                                      ),
                                    // Календарь — НИЖЕ остальных свойств
                                    // (рисунок, галерея, примечания). Без
                                    // настроек календаря виджет ничего не
                                    // показывает и провайдер не трогает.
                                    // Скрывается переключателем «Календарь».
                                    if (view.calendar)
                                      TaskCalendarRow(attrs: task.attrs),
                                    // Таймер/секундомер — последним: в
                                    // строке то же табло, что в настройках,
                                    // и только пуск/пауза/сброс. Скрывается
                                    // переключателем «Таймер»; кнопка
                                    // быстрого действия временно показывает
                                    // его, пока отсчёт идёт или на паузе.
                                    if ((view.timer || timerShownByQuickAction) &&
                                        timerSettings != null &&
                                        timerSettings.enabled)
                                      TaskTimerRow(
                                        noteId: note.id,
                                        settings: timerSettings,
                                      ),
                                  ],
                                ),
                              ),
                              // У привычек срока нет (согласовано) —
                              // бейдж не рисуется вовсе.
                              if (habit == null &&
                                  _deadlineLabel(task) != null)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: _deadlineBadge(task),
                                ),
                              // Глаз «дальние»: правило настроено —
                              // быстрые вкл/выкл прямо в списке; настройка
                              // (число дней) — блок «Дальние» в редакторе.
                              if (_farRuleConfigured(task))
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: _farEyeToggle(task),
                                ),
                            ],
                          ),
                        ), // Папка едет с детьми: «+3» — сколько строк переедет.
                        // Стоит ЛЕВЕЕ стрелки «внутрь» (как просили).
                        if (widget.isDragging && widget.dragChildCount > 0)
                          Text(
                            '+${widget.dragChildCount}',
                            style: const TextStyle(
                              fontSize: AppAppearance.previewFontSize,
                              color: AppAppearance.textSecondary,
                            ),
                          ),
                        // Режим «внутрь» (курсор в полоске): стрелка — дроп будет
                        // ребёнком строки под курсором.
                        if (widget.isDragging && widget.intoMode)
                          Icon(
                            Icons.subdirectory_arrow_right,
                            size: AppAppearance.iconSize,
                            color: AppAppearance.textPrimary,
                          ),
                        // Мини-история привычки: 4 дня, сегодня правая.
                        if (habit != null && !widget.isEditing)
                          _habitMiniHistory(habit),
                      ],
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

  // ── Мини-история привычки (4 дня) ──────────────────────────────────────

  /// Ячейка отметки: галочка/пусто/пропуск/число. Тап — цикл (boolean)
  /// или диалог (numeric). Прошлые дни правятся тем же тапом.
  Widget _habitMiniHistory(HabitConfig habit) {
    final today = DateTime.now();
    final days = [
      for (var i = 3; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i),
    ];
    final marksByDay = <DateTime, int>{};
    for (final mk in widget.task.habitMarks) {
      marksByDay[DateTime(mk.date.year, mk.date.month, mk.date.day)] = mk.value;
    }

    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final d in days)
            _habitCell(habit, d, marksByDay[DateTime(d.year, d.month, d.day)]),
        ],
      ),
    );
  }

  Widget _habitCell(HabitConfig habit, DateTime day, int? value) {
    final isToday = DateTime(day.year, day.month, day.day) ==
        DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    final decoded = value == null ? null : decodeValue(habit, value);

    final Widget content;
    if (habit.type == HabitType.numeric) {
      content = Text(
        value == null ? '' : habitValueShort(value),
        style: TextStyle(
          fontSize: 9,
          color: AppAppearance.textPrimary,
        ),
      );
    } else {
      content = Icon(
        decoded != null && decoded.isDone
            ? Icons.check
            : decoded != null && decoded.isSkip
                ? Icons.remove
                : null, // пусто — отметки нет
        size: 14,
        color: AppAppearance.textPrimary,
      );
    }

    return InkWell(
      onTap: () => _habitCellTap(habit, day, value),
      child: Container(
        width: 22,
        height: 22,
        margin: const EdgeInsets.symmetric(horizontal: 1),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(
            color: isToday
                ? AppAppearance.textPrimary
                : AppAppearance.textSecondary,
            width: 0.5,
          ),
          borderRadius: BorderRadius.circular(3),
        ),
        child: content,
      ),
    );
  }

  /// Тап по ячейке мини-истории (в СПИСКЕ — быстро, без диалога для
  /// boolean): цикл нет → «да» → «пропуск» → нет (nextBooleanMark);
  /// числовая — общий диалог значения (editHabitMark). Диалог boolean
  /// остался ленте «История» в редакторе: там клетка показывает число
  /// месяца, состояний не видно, а здесь символы ✓/−/пусто видны
  /// (согласовано 2026-10-25).
  Future<void> _habitCellTap(
    HabitConfig habit,
    DateTime day,
    int? value,
  ) {
    if (habit.type != HabitType.numeric) {
      return ref.read(appStateProvider.notifier).setCompletion(
            widget.task.note.id,
            day,
            nextBooleanMark(value),
          );
    }
    return editHabitMark(
      context,
      habit,
      value,
      (v) => ref
          .read(appStateProvider.notifier)
          .setCompletion(widget.task.note.id, day, v),
    );
  }

  // ── Глаз «дальние» (правило на подзадачи) ─────────────────────────────

  /// Правило «дальние» настроено у задачи? Есть хоть одна строка:
  /// '1' — активно, '0' — выключено глазом, число — дни. Глаз — только
  /// у таких строк, прочие строки не меняются вовсе.
  bool _farRuleConfigured(UiTask task) =>
      task.attrs.containsKey(FieldCodes.hideLaterOn) ||
      task.attrs.containsKey(FieldCodes.hideLaterDays);

  /// Активно ли правило сейчас ('1'; выключенное глазом — '0').
  bool _farRuleOn(UiTask task) =>
      task.attrs[FieldCodes.hideLaterOn] == '1';

  /// Глаз: зачёркнутый — правило активно (дальние подзадачи скрыты),
  /// обычный — выключено. Тап — toggleHideLater: меняет только '1'/'0',
  /// число дней не трогается; список пересобирается сразу; один Ctrl+Z.
  Widget _farEyeToggle(UiTask task) {
    final on = _farRuleOn(task);
    return InkWell(
      onTap: () => ref
          .read(appStateProvider.notifier)
          .toggleHideLater(task.note.id),
      child: Container(
        width: 22,
        height: 26,
        alignment: Alignment.center,
        child: Icon(
          on ? Icons.visibility_off : Icons.visibility,
          size: AppAppearance.farEyeIconSize,
          color: on ? AppAppearance.farEyeActive : AppAppearance.farEyeIdle,
        ),
      ),
    );
  }

  /// Дата срока для строки: «12.03 14:30». null — срока нет ИЛИ
  /// элемент скрыт настройкой (RowView.deadline). Без intl: день/месяц/
  /// часы/минуты с ведущим нулём через padLeft.
  String? _deadlineLabel(UiTask task) {
    if (!task.rowView.deadline) return null;
    final raw = task.attrs[FieldCodes.deadline];
    if (raw == null) return null;
    final d = DateTime.tryParse(raw);
    if (d == null) return null;
    String two(int n) => n.toString().padLeft(2, '0');
    // Формат ДД.ММ.ГГГГ, без времени (согласовано).
    return '${two(d.day)}.${two(d.month)}.${d.year}';
  }

  /// Бейдж срока: иконка + дата (+скобки с днями) в сером скруглённом
  /// прямоугольнике. Иконка слева, вертикально по центру блока.
  ///
  ///   сегодня → чёрный кружок (закрашенный);
  ///   просрочено → восклицательный знак;
  ///   +1..+7 / −1..−7 дней → под датой «(+5, сб)» / «(−4, пн)»;
  ///   дальше 7 дней — без скобок.
  Widget _deadlineBadge(UiTask task) {
    final label = _deadlineLabel(task);
    if (label == null) return const SizedBox.shrink();
    final deadline = DateTime.tryParse(task.attrs[FieldCodes.deadline]!);
    if (deadline == null) return const SizedBox.shrink();

    // Дней до срока: «чистая» разница дат, без времени.
    final today = DateTime.now();
    final d0 = DateTime(today.year, today.month, today.day);
    final dd = DateTime(deadline.year, deadline.month, deadline.day);
    final diffDays = dd.difference(d0).inDays;

    // Иконка по правилам: сегодня — кружок; просрочено — «!»;
    // будущие сроки — иконки нет (скобки сами метка).
    final Widget icon;
    var hasIcon = false;
    if (diffDays == 0) {
      icon = Icon(Icons.circle, size: 8, color: AppAppearance.textSecondary);
      hasIcon = true;
    } else if (diffDays < 0) {
      icon = Icon(
        Icons.priority_high,
        size: 12,
        color: AppAppearance.textSecondary,
      );
      hasIcon = true;
    } else {
      icon = const SizedBox(width: 0);
    }

    // Подпись под датой: только для ±1..7 дней.
    String? sub;
    if (diffDays != 0 && diffDays.abs() <= 7) {
      final sign = diffDays > 0 ? '+' : '−';
      const wd = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];
      // DateTime.weekday: 1=пн..7=вс — индексы совпадают.
      sub = '($sign${diffDays.abs()}, ${wd[dd.weekday - 1]})';
    }

    return Container(
      decoration: BoxDecoration(
        color: const Color(0x15000000),
        borderRadius: BorderRadius.circular(6),
      ),
      // Снизу чуть больше воздуха (согласовано): текст приподнимается,
      // плашка «сидит» плотнее. Сверху 1, снизу 3.
      padding: const EdgeInsets.fromLTRB(5, 1, 5, 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          icon,
          if (hasIcon) const SizedBox(width: 3),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Дата (label) — ТОЛЬКО здесь, один раз.
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  height: 1.1,
                  color: AppAppearance.textSecondary,
                ),
              ),
              // Скобки (sub) — только при ±1..7, только здесь.
              if (sub != null)
                Text(
                  sub,
                  style: const TextStyle(
                    fontSize: 10,
                    height: 1.1,
                    color: AppAppearance.textSecondary,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
