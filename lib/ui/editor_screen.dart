// ─────────────────────────────────────────────────────────────────────────
// editor_screen.dart — полный редактор задачи (v3)
//
// Шапка: [← назад]    [чекбокс] [ЗАГОЛОВОК — растёт как текст].
//   Зазор назад↔чекбокс увеличен: цена перепутать высока (принцип:
//   расстояние обратно пропорционально цене ошибки). Кнопка «назад»
//   при росте заголовка остаётся на месте (start-выравнивание).
//   Чекбокс «выполнено» — мгновенный, через undo-журнал (как в списке).
// Тело: поле ТЕКСТ — одна строка, растёт; тонкая серая рамка.
//   Появляющиеся блоки: Срок, Повтор, Дальние, Привычка, Файлы
//   (менеджер ⇄ галерея), Вид; «Медиа» — сам, пока вложения есть.
// Низ: тонкая серая полоска-разделитель + кнопки-ИКОНКИ [срок] [повтор]
//   [дальние] [привычка] [папка] [рисунок] [вид]: включён ⇔ блок показан;
//   выключение «Срока» при заполненном сроке = срок стирается при
//   сохранении (согласовано). «Папка» пишет код 21 (блок «Файлы»), у
//   «Медиа» и «Галереи» отдельных кнопок больше нет.
// Сохранение — при выходе (одной правкой), через undo. Введённое в поля
// таймера значение сохраняется и без пуска; конфиг привычки не теряется,
// если её блок не построен (ListView ленивый): убрать привычку может
// только явное выключение кнопкой «Привычка».
// Пути панелей, звёздочки и папка задачи пишутся сразу при действии (своя
// группа).
//
// РЕФАКТОРИНГ БЕЗ ИЗМЕНЕНИЯ ВИДА: блок «Повтор» переехал в
// recurrence_block.dart, общие мелкие элементы (сегменты, чипы,
// выпадающие списки, трёхпозиция, рамки, кнопки-иконки) — в
// common_controls.dart.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:typed_data' show Uint8List;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart' show FieldCodes;
import '../core/debug_trace.dart'; // ВРЕМЕННО: трассировка
import '../core/media/media_attachments.dart'
    show MediaAttachment, parseAttachments;
import '../core/recurrence/rule.dart'
    show RecurrenceRule, nextAfterAll, rulesToJson;
import '../core/view/view_elements.dart';
import '../core/view/task_default_action.dart';
import '../state/app_state.dart';
import 'appearance.dart';
import 'common_controls.dart';
import 'drawing_screen.dart';
import 'files/files_block.dart';
import 'media/drawing_preview_row.dart' show regenerateDrawingPreviewPng;
import 'media/media_attachments_block.dart';
import 'recurrence_block.dart';
import '../core/habit/habit_config.dart';
import '../core/calendar/task_calendar.dart';
import '../core/timer/task_timer.dart';
import '../state/task_timers.dart' show taskTimersProvider;
import 'habit_block.dart';
import 'habit_bars.dart';
import 'habit_frequency.dart';
import 'habit_history.dart';
import 'habit_overview.dart';
import 'habit_score.dart';
import 'habit_streaks.dart';
import 'habit_target.dart';
import 'calendar/task_calendar_block.dart';
import 'timer/task_timer_block.dart';

class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key, required this.noteId});

  final int noteId;

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  late TextEditingController _title;
  late TextEditingController _content;
  DateTime? _deadline;

  bool _showDeadline = false;
  bool _showView = false;
  bool _showRecurrence = false;
  bool _showFolder = false; // блок «Папка» — внешняя папка (код 21)
  bool _showHabit = false;
  bool _showFar = false; // блок «Дальние» — правило для ПОДЗАДАЧ
  bool _showCalendar = false; // блок «Календарь» — свойство задачи (код 29)
  bool _showTimer = false; // блок «Таймер» — свойство задачи (код 30)
  /// Привычку выключили в этом сеансе: только тогда конфиг удаляется при
  /// выходе. Непостроенный блок привычки (ListView ленивый) — НЕ повод
  /// стирать конфиг.
  bool _habitOffRequested = false;
  /// Черновик значения из полей таймера: сохраняем при выходе, даже если
  /// отсчёт не запускали (блок к этому моменту может быть не построен).
  int? _timerTargetDraft;
  bool _farOn = false; // чекбокс «скрывать подзадачи»
  int _farDays = 7; // N дней; 0 — числа нет (правило не пишем)
  HabitConfig? _habitInitial; // конфиг на момент открытия редактора
  HabitConfig? _habitLive; // живой буфер блока — лента истории им живёт
  final GlobalKey<HabitBlockState> _habitBlockKey = GlobalKey();

  final Map<int, bool?> _viewOverrides = {};
  // «Действие по умолчанию» (код 36) — выбор в блоке «Вид»: что делает
  // кнопка быстрого действия на главном экране. По умолчанию «ничего».
  TaskDefaultAction _defaultAction = TaskDefaultAction.none;
  bool _inited = false;
  bool _leaving = false; // выход уже идёт: сохранение и pop не двоятся
  int _leaveTraceStart = 0; // ВРЕМЕННО: когда нажали «назад»

  /// Повторы: список на момент открытия (его получает блок «Повтор»)
  /// и актуальный список от блока (его сохраняем при выходе).
  List<RecurrenceRule> _recInitialRules = const [];
  List<RecurrenceRule> _recRules = const [];

  /// Внешняя папка (код 21): кнопка «Папка» ⇔ блок «Файлы» показан.
  /// Само значение живёт в AppState: блок «Файлы» пишет его сразу при
  /// действии (как звёздочки и пути панелей).

  /// Рисунок (код 22): сцена на момент открытия. null — рисунка нет:
  /// в нижнем ряду кнопка «Рисунок» (после «Папки», перед «Видом»),
  /// тап открывает холст. Редактор сам сцену НЕ правит: холст —
  /// на полном экране (drawing_screen.dart), здесь только превьюшка,
  /// скрепка в правом верхнем углу (код 28 — показывать рисунок в
  /// списке первым) и крестик удаления в правом нижнем. Сцена
  /// сохраняется при выходе с холста (своя группа Ctrl+Z); выход
  /// редактора рисунок не трогает.
  String? _drawingInitial;

  /// Рисунок закреплён скрепкой (код 28): в списке он идёт первым.
  bool _drawingPinned = false;

  /// Превьюшка (PNG) из кэша drawing_previews: грузится фоном при
  /// открытии и после возврата с холста. null — превьюшки нет (стёрли
  /// отменой удаления или экспорт не удался) — показываем заглушку.
  Uint8List? _drawingPreview;

  @override
  void dispose() {
    // ВРЕМЕННО: страница реально ушла (её виджеты и галерея уничтожены).
    // Итог «сколько занял выход» — от нажатия «назад» до dispose.
    final exitMs = _leaveTraceStart == 0
        ? -1
        : traceNowMs() - _leaveTraceStart;
    final exitLabel = exitMs < 0 ? '?' : '${exitMs}мс';
    trace(
      'exit',
      'editor dispose note=${widget.noteId} от нажатия=$exitLabel',
    );
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  void _initFromState() {
    if (_inited) return;
    _inited = true;
    final state = ref.read(appStateProvider);
    UiTask? row;
    for (final r in state.rows) {
      if (r.note.id == widget.noteId) {
        row = r;
        break;
      }
    }
    if (row == null) return;
    _title = TextEditingController(text: row.note.title);
    _content = TextEditingController(text: row.note.content);

    final dl = row.attrs[FieldCodes.deadline];
    _deadline = dl == null ? null : DateTime.tryParse(dl);
    _showDeadline = _deadline != null; // кнопка ⇔ срок есть
    // «Повтор» — включён ⇔ у задачи есть правила (как «Срок» ⇔ дата).
    _showRecurrence = row.attrs[FieldCodes.recurrenceRule] != null;
    // «Дальние» — включён ⇔ правило настроено (есть хоть одна строка:
    // '1' — активно, '0' — выключено глазом, число — дни). Мусорное
    // или неположительное число — стартуем с дефолта 7.
    final farOnRaw = row.attrs[FieldCodes.hideLaterOn];
    final farDaysRaw = row.attrs[FieldCodes.hideLaterDays];
    _showFar = farOnRaw != null || farDaysRaw != null;
    _farOn = farOnRaw == '1';
    final farDaysParsed =
        farDaysRaw == null ? null : int.tryParse(farDaysRaw);
    _farDays = (farDaysParsed != null && farDaysParsed > 0)
        ? farDaysParsed
        : 7;
    // «Привычка» — включён ⇔ есть конфиг. Несовместима со сроком
    // и повтором (согласовано): их кнопки гасим.
    final rawHabit = row.attrs[FieldCodes.habitConfig];
    _showHabit = rawHabit != null;
    _habitInitial = rawHabit == null ? null : habitConfigFromJson(rawHabit);
    if (_showHabit) {
      _showDeadline = false;
      _showRecurrence = false;
    }
    // «Папка» — включён ⇔ задача-папка: ссылка (код 21) или тип
    // «галерея» (код 23). Пути панелей (26/27) сюда НЕ входят: они
    // переживают выключение блока, и раньше из-за них признак «Папка»
    // включался обратно при повторном входе в задачу.
    _showFolder = row.attrs[FieldCodes.externalFolder] != null ||
        row.attrs[FieldCodes.mediaGallery] == '1';

    // «Календарь» — включён ⇔ в параметрах задачи (код 29) стоит on=true.
    // Сами настройки (режим, периоды, слои) правятся в блоке ниже.
    _showCalendar =
        ref.read(appStateProvider.notifier).taskCalendarOf(widget.noteId)
            ?.enabled ??
        false;

    // «Таймер» — включён ⇔ в параметрах задачи (код 30) стоит on=true.
    // Режим и целевое значение правятся в блоке ниже, отсчёт — сеансовый.
    final timerSettings = ref
        .read(appStateProvider.notifier)
        .taskTimerOf(widget.noteId);
    _showTimer = timerSettings?.enabled ?? false;

    // Рисунок: без сцены — кнопка «Рисунок» в нижнем ряду; с ней —
    // превьюшка под текстом (кнопки внизу уже нет).
    _drawingInitial = row.attrs[FieldCodes.drawing];
    _drawingPinned = row.attrs[FieldCodes.drawingPinned] == '1';
    if (_drawingInitial != null) {
      _loadDrawingPreview(row.note.uuid);
    }

    // «Вид» — всегда по умолчанию выключен (согласовано).

    for (final e in ViewRegistry.rowOverrides) {
      final v = row.attrs[e.fieldCode];
      _viewOverrides[e.fieldCode] = v == null
          ? null
          : (v == viewOn ? true : false);
    }

    // «Действие по умолчанию» — последнее в блоке «Вид».
    _defaultAction = taskDefaultActionFromValue(
      row.attrs[FieldCodes.defaultAction],
    );

    // Повторы: сохранённый список — старт для блока «Повтор»;
    // дальнейшие изменения блок присылает через onChanged.
    _recInitialRules = ref
        .read(appStateProvider.notifier)
        .recurrencesOf(widget.noteId);
    _recRules = List.of(_recInitialRules);
  }

  /// Кнопка «Календарь» в нижнем ряду: показывает/прячет блок и
  /// переключает признак «показывать календарь» в параметрах задачи
  /// (код 29). Сами настройки (режим, периоды, слои) при выключении не
  /// теряются — меняется только признак.
  void _toggleCalendar() {
    final next = !_showCalendar;
    setState(() => _showCalendar = next);
    final notifier = ref.read(appStateProvider.notifier);
    final current =
        notifier.taskCalendarOf(widget.noteId) ??
        const TaskCalendarSettings(enabled: true);
    // ignore: discarded_futures
    notifier.setTaskCalendar(widget.noteId, current.copyWith(enabled: next));
  }

  /// Кнопка «Таймер» в нижнем ряду: показывает/прячет блок и переключает
  /// признак включения в параметрах задачи (код 30). Выключение сразу
  /// останавливает отсчёт и забывает его (настройки режима и значения
  /// сохраняются — как у календаря).
  void _toggleTimer() {
    final next = !_showTimer;
    setState(() => _showTimer = next);
    final notifier = ref.read(appStateProvider.notifier);
    final current = notifier.taskTimerOf(widget.noteId) ??
        const TaskTimerSettings(enabled: true);
    // Выключение: набранное в полях значение не теряем — фиксируем его
    // вместе с признаком (настройки режима и значения сохраняются).
    // ignore: discarded_futures
    notifier.setTaskTimer(
      widget.noteId,
      current.copyWith(enabled: next, targetSeconds: _timerTargetDraft),
    );
    if (!next) {
      _timerTargetDraft = null;
      ref.read(taskTimersProvider.notifier).forget(widget.noteId);
    }
  }

  Future<void> _saveAndClose() async {
    // Повторный вызов (двойной клик по «назад», «назад» + системный
    // назад) игнорируем: сохранение и закрытие — по одному разу (как
    // в FilePropsScreen._exit). Иначе два сохранения идут параллельно,
    // а второй pop уходит вперёд по стеку маршрутов.
    if (_leaving) return;
    _leaving = true;
    final t0 = traceNowMs(); // ВРЕМЕННО
    _leaveTraceStart = t0; // ВРЕМЕННО
    trace('exit', 'start note=${widget.noteId}'); // ВРЕМЕННО
    try {
      await _save();
    } finally {
      // ВРЕМЕННО
      trace('exit', '_save done ${traceNowMs() - t0}ms');
      // Ошибка сохранения не должна запирать экран без выхода.
      if (mounted) Navigator.of(context).pop();
      trace('exit', 'pop вызван'); // ВРЕМЕННО
    }
  }

  /// Тело выхода: черновик — в базу, редактор — закрыт в состоянии.
  /// Сам экран закрывает [_saveAndClose] (после, при любом исходе).
  Future<void> _save() async {
    final t0 = traceNowMs(); // ВРЕМЕННО
    // ВРЕМЕННО: отметка шага выхода (сколько прошло от старта).
    void step(String name) => trace('exit', 'step $name ${traceNowMs() - t0}ms');
    final appState = ref.read(appStateProvider.notifier);
    final state = ref.read(appStateProvider);
    UiTask? row;
    for (final r in state.rows) {
      if (r.note.id == widget.noteId) {
        row = r;
        break;
      }
    }
    if (row != null) {
      step('title');
      final newTitle = _title.text.trim();
      final newContent = _content.text;
      if (newTitle != row.note.title || newContent != row.note.content) {
        await appState.updateNoteFull(
          row.note.id,
          title: newTitle,
          content: newContent,
        );
      }

      // Срок: блок скрыт при заполненном сроке — стереть (согласовано).
      step('deadline');
      final effectiveDeadline = _showDeadline ? _deadline : null;
      final dl = row.attrs[FieldCodes.deadline];
      final oldDl = dl == null ? null : DateTime.tryParse(dl);
      final sameDl =
          (effectiveDeadline == null && oldDl == null) ||
          (effectiveDeadline != null &&
              oldDl != null &&
              effectiveDeadline.year == oldDl.year &&
              effectiveDeadline.month == oldDl.month &&
              effectiveDeadline.day == oldDl.day);
      if (!sameDl) {
        await appState.setDeadline(row.note.id, effectiveDeadline);
      }

      // Таймер (код 30): набранное в полях значение сохраняем при выходе,
      // даже если отсчёт не запускали. Блок к этому моменту может быть не
      // построен (ListView ленивый) — черновик поэтому живёт в редакторе.
      step('timer');
      final timerTarget = _timerTargetDraft;
      if (timerTarget != null) {
        final timer = appState.taskTimerOf(row.note.id);
        if (timer != null &&
            timer.enabled &&
            timer.targetSeconds != timerTarget) {
          await appState.setTaskTimer(
            row.note.id,
            timer.copyWith(targetSeconds: timerTarget),
          );
        }
      }

      // Привычка: включена — сохранить конфиг; выключена ЯВНО — убрать.
      // Конфиг берём из построенного блока, а если он вне вьюпорта — из
      // живого буфера/исходного: ленивый ListView не повод терять
      // привычку. Новая привычка без конфига получает дефолт — как когда
      // блок построен.
      // Взаимоисключимость соблюдает AppState.setHabit (стирает срок
      // и повторы); здесь — обратное: включаем срок/повтор, привычка
      // уходит. Блок «Срок» при включённой привычке скрыт — effective
      // deadline уже null, конфиг привычки приоритетен.
      if (_showHabit) {
        step('habit');
        final cfg = _habitBlockKey.currentState?.currentConfig() ??
            _habitLive ??
            _habitInitial ??
            const HabitConfig(
              type: HabitType.boolean,
              freqNum: 1,
              freqDen: 1,
            );
        await appState.setHabit(row.note.id, cfg);
      } else if (_habitOffRequested &&
          row.attrs[FieldCodes.habitConfig] != null) {
        await appState.setHabit(row.note.id, null);
      }

      // Повторение: блок включён — сохранить список правил; выключен —
      // убрать (как «Срок»: скрыт ⇒ нет значения).
      if (_showRecurrence) {
        step('recurrence');
        final rules = _recRules;
        final newJson = rules.isEmpty ? null : rulesToJson(rules);
        if (row.attrs[FieldCodes.recurrenceRule] != newJson) {
          await appState.setRecurrences(row.note.id, rules);
        }

        // Повтор без срока не оставляем (согласовано): календарные
        // правила + пустой срок = берём первое наступление среди всех.
        if (_deadline == null && rules.isNotEmpty) {
          final first = nextAfterAll(
            rules.where((r) => r.isCalendar),
            DateTime.now(),
          );
          if (first != null) {
            await appState.setDeadline(row.note.id, first);
          }
        }
      } else if (row.attrs[FieldCodes.recurrenceRule] != null) {
        await appState.setRecurrences(row.note.id, const []);
      }

      // «Дальние»: блок показан — правило по чекбоксу и числу; чекбокс
      // снят или числа нет — правило записано ВЫКЛЮЧЕННЫМ (число не
      // теряем: глаз в списке включит обратно). Блок скрыт при
      // настроенном правиле — правило стирается (как «Срок»).
      {
        step('far');
        final oldOn = row.attrs[FieldCodes.hideLaterOn];
        final oldDaysRaw = row.attrs[FieldCodes.hideLaterDays];
        final hadRule = oldOn != null || oldDaysRaw != null;
        if (_showFar) {
          if (_farOn && _farDays > 0) {
            final oldDays =
                oldDaysRaw == null ? null : int.tryParse(oldDaysRaw);
            if (oldOn != '1' || oldDays != _farDays) {
              await appState.setFarHide(
                row.note.id,
                on: true,
                days: _farDays,
              );
            }
          } else if (hadRule) {
            final oldDays =
                oldDaysRaw == null ? null : int.tryParse(oldDaysRaw);
            final newDays = _farDays > 0 ? _farDays : (oldDays ?? 7);
            if (oldOn != '0' || oldDays != newDays) {
              await appState.setFarHide(
                row.note.id,
                on: false,
                days: newDays,
              );
            }
          }
        } else if (hadRule) {
          await appState.setFarHide(row.note.id, on: null, days: null);
        }
      }

      // «Папка»/«Медиа»/«Галерея» здесь не сохраняются: блок «Файлы» и
      // звёздочки в панелях пишут в AppState сразу при действии (своя
      // группа Ctrl+Z на каждое). Выключение блока «Папка» стирает код
      // 21/23 сразу в обработчике кнопки.

      if (_showView) {
        step('view');
        for (final e in ViewRegistry.rowOverrides) {
          final current = row.attrs[e.fieldCode];
          final want = _viewOverrides[e.fieldCode];
          final wantStr = want == null ? null : (want ? viewOn : viewOff);
          if (current != wantStr) {
            await appState.setViewOverride(row.note.id, e.fieldCode, want);
          }
        }
        // «Действие по умолчанию» — та же группа настроек блока «Вид»:
        // пишется отдельным параметром (одно действие — один Ctrl+Z).
        if (taskDefaultActionFromValue(
              row.attrs[FieldCodes.defaultAction],
            ) !=
            _defaultAction) {
          step('defaultAction');
          await appState.setDefaultAction(row.note.id, _defaultAction);
        }
      }
    }
    step('closeEditor');
    appState.closeEditor();
  }

  // ── Рисунок (код 22) ───────────────────────────────────────────────────

  /// Превьюшку — из кэша (drawing_previews), фоном: редактор не ждёт
  /// базу. Приехала — setState; нет (null) — попытаться перегенерировать
  /// из сцены (B2): отмена/повтор рисунка стирают кэш (B1), а сцена
  /// на месте — рисуем превьюшку заново, без экрана. Не вышло —
  /// заглушка (открытие холста и выход пересоздадут превьюшку).
  Future<void> _loadDrawingPreview(Uint8List noteUuid) async {
    final store = ref.read(drawingPreviewStoreProvider);
    var png = await store.previewOf(noteUuid);
    final scene = _drawingInitial;
    if (png == null && scene != null && scene.isNotEmpty) {
      png = await regenerateDrawingPreviewPng(scene);
      if (png != null) {
        // Перегенерированное — тоже производное: в кэш, без журнала
        // (следующее сохранение рисунка перепишет при нужде).
        await store.savePreview(noteUuid, png);
      }
    }
    if (!mounted) return;
    setState(() => _drawingPreview = png);
  }

  /// Открыть полный экран холста: рисуют там, редактирование сцены —
  /// не здесь. Вернулись — перечитываем сцену и превьюшку: с холста
  /// могли сохранить новую (или, выйдя без штрихов, — пустую).
  Future<void> _openDrawingScreen() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DrawingScreen(
          noteId: widget.noteId,
          initialContent: _drawingInitial,
        ),
      ),
    );
    if (!mounted) return;
    final state = ref.read(appStateProvider);
    UiTask? row;
    for (final r in state.rows) {
      if (r.note.id == widget.noteId) {
        row = r;
        break;
      }
    }
    final scene = row?.attrs[FieldCodes.drawing];
    final pinned = row?.attrs[FieldCodes.drawingPinned] == '1';
    setState(() {
      _drawingInitial = scene;
      _drawingPinned = pinned;
      if (scene == null) _drawingPreview = null;
    });
    if (scene != null && row != null) {
      _loadDrawingPreview(row.note.uuid);
    }
  }

  /// Удалить рисунок (крестик у превьюшки): сцена — через undo,
  /// Ctrl+Z вернёт; превьюшка — кэш, её пересоздаст следующее
  /// сохранение холста. Скрепка (код 28) снимается вместе со сценой.
  Future<void> _deleteDrawing() async {
    await ref
        .read(appStateProvider.notifier)
        .setDrawing(widget.noteId, null, null);
    if (!mounted) return;
    setState(() {
      _drawingInitial = null;
      _drawingPinned = false;
      _drawingPreview = null;
    });
  }

  /// Скрепка рисунка: закрепить/открепить (код 28). Одно действие —
  /// один Ctrl+Z; в списке рисунок сразу встаёт первым (или уходит).
  Future<void> _toggleDrawingPinned() async {
    final next = !_drawingPinned;
    setState(() => _drawingPinned = next);
    await ref
        .read(appStateProvider.notifier)
        .setDrawingPinned(widget.noteId, next);
  }

  /// Превьюшка рисунка (сцена есть): тап — полный экран холста;
  /// скрепка «закрепить» — в правом верхнем углу (как в файловом
  /// менеджере: серая вертикальная / чёрная под 45°), крестик
  /// удаления — в правом нижнем. Подписи «Рисунок» над превьюшкой
  /// нет: секция одна, лишних слов не надо.
  Widget _buildDrawingPreview() {
    final png = _drawingPreview;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        height: AppAppearance.drawingPreviewHeight,
        width: double.infinity,
        child: Stack(
          children: [
            Positioned.fill(
              child: InkWell(
                onTap: _openDrawingScreen,
                child: png == null
                    ? _buildDrawingPlaceholder()
                    : Image.memory(png, fit: BoxFit.contain),
              ),
            ),
            // Скрепка: состояние и угол — как у скрепок файлов.
            Positioned(
              top: 0,
              right: 0,
              child: SizedBox(
                width: 26,
                height: 26,
                child: IconButton(
                  iconSize: AppAppearance.iconSize,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: _drawingPinned
                      ? 'Открепить рисунок'
                      : 'Закрепить рисунок',
                  onPressed: _toggleDrawingPinned,
                  icon: Transform.rotate(
                    angle:
                        _drawingPinned ? AppAppearance.pinPinnedAngle : 0,
                    child: Icon(
                      Icons.attach_file,
                      color: _drawingPinned
                          ? AppAppearance.accent
                          : AppAppearance.pinIdle,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: SmallIconButton(
                tooltip: 'удалить рисунок',
                icon: Icons.delete_outline,
                onPressed: _deleteDrawing,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Заглушка превьюшки: PNG нет (стёрли отменой или экспорт не удался).
  /// Зона кликабельна: открытый холст пересоздаст превьюшку при выходе.
  Widget _buildDrawingPlaceholder() {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: AppAppearance.textSecondary),
      ),
      child: const Center(
        child: Text(
          'открыть рисунок',
          style: TextStyle(
            fontSize: AppAppearance.previewFontSize,
            color: AppAppearance.textSecondary,
          ),
        ),
      ),
    );
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _deadline ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null) return;
    setState(() {
      _deadline = DateTime(date.year, date.month, date.day);
    });
  }

  @override
  Widget build(BuildContext context) {
    _initFromState();
    final state = ref.watch(appStateProvider);
    final appState = ref.read(appStateProvider.notifier);

    // Чекбокс и «Медиа» читают ЖИВОЕ состояние: тапнул (звёздочку в
    // менеджере, чекбокс) — мгновенно записалось, блоки перерисовались.
    bool done = false;
    var liveMedia = const <MediaAttachment>[];
    TaskTimerSettings? timerSettings;
    for (final r in state.rows) {
      if (r.note.id == widget.noteId) {
        done = r.note.doneAt != null;
        liveMedia = parseAttachments(r.attrs[FieldCodes.mediaAttachments]);
        timerSettings = taskTimerFromJson(r.attrs[FieldCodes.timer]);
        break;
      }
    }

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (!didPop) _saveAndClose();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              // ── Шапка: назад + чекбокс + заголовок ─────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 8, 0),
                child: Row(
                  // start: кнопки прижаты кверху и НЕ уезжают, когда
                  // заголовок растёт вниз.
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: SmallIconButton(
                        tooltip: 'Назад (сохранить)',
                        icon: Icons.arrow_back,
                        onPressed: _saveAndClose,
                      ),
                    ),
                    // Критичный зазор: «назад» ≠ «чекбокс» — цена путаницы
                    // высока, потому 16px (принцип: расстояние ∝ цене
                    // ошибки; в остальных местах — минимум).
                    const SizedBox(width: 16),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: SizedBox(
                        width: 26,
                        height: 26,
                        child: Checkbox(
                          value: done,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          onChanged: (_) =>
                              appState.toggleDoneWithRecurrence(widget.noteId),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Заголовок: растёт вниз при переносах, но не больше
                    // 4 строк — дальше включается внутренняя прокрутка
                    // поля (гибрид: длинный заголовок виден, но шапка
                    // не съедает пол-экрана на 10+ строк).
                    Expanded(
                      child: TextField(
                        controller: _title,
                        minLines: 1,
                        maxLines: 4,
                        style: const TextStyle(
                          fontSize: 17,
                          color: AppAppearance.textPrimary,
                        ),
                        // Заголовок без рамки (согласовано): это заголовок
                        // окна, а не поле-анкета. Рамка осталась у текста.
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // ── Тело: текст + блоки-заказники ──────────────────────────
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                  children: [
                    TextField(
                      controller: _content,
                      minLines: 1,
                      maxLines: null,
                      style: const TextStyle(
                        fontSize: AppAppearance.titleFontSize,
                        color: AppAppearance.textPrimary,
                        height: 1.3,
                      ),
                      decoration: thinFieldDecoration(),
                    ),
                    // Рисунок — сразу под текстом («комментариями»),
                    // над «Сроком»; со всеми типами заметок совместим.
                    // Сцены нет — секции нет: рисунок заводят кнопкой
                    // «Рисунок» в нижнем ряду.
                    if (_drawingInitial != null) _buildDrawingPreview(),
                    // «Закреплено» — сразу после рисунка, до срока.
                    // Вложения (код 24) и рисунок (код 22) совместимы: оба —
                    // визуальный контент «под текстом». Кнопки в нижнем ряду
                    // больше нет: блок виден, пока список не пуст, а
                    // пополняется скрепкой в блоке «Файлы» (файлы любых
                    // алиасов). Крестик на ячейке снимает закрепление.
                    if (liveMedia.isNotEmpty)
                      MediaAttachmentsBlock(
                        initialItems: liveMedia,
                        onChanged: (items) => appState.setMediaAttachments(
                          widget.noteId,
                          items,
                        ),
                      ),
                    if (_showDeadline) _buildDeadlineBlock(),
                    // Повтор: список правил правится в своём файле —
                    // изменения приходят через onChanged.
                    if (_showRecurrence)
                      RecurrenceBlock(
                        initialRules: _recInitialRules,
                        onChanged: (rules) => _recRules = rules,
                      ),
                    // Дальние: правило про ПОДЗАДАЧИ — независимо от
                    // срока/повтора/привычки (те — про саму задачу).
                    if (_showFar) _buildFarHideBlock(),
                    if (_showHabit) ...[
                      HabitBlock(
                        key: _habitBlockKey,
                        // Живой буфер: блок мог пересоздаться после
                        // прокрутки — правки из диалога не откатываем.
                        initialConfig: _habitLive ?? _habitInitial,
                        onChanged: (c) => setState(() => _habitLive = c),
                      ),
                      // Цель (числовая) или Обзор (булева), Результат
                      // (линия силы), История (столбики), Календарь
                      // (лента), Лучшие серии и Частота (дни недели):
                      // только у уже существующей привычки —
                      // новой править нечего (согласовано). Конфиг —
                      // живой буфер блока: линия, столбики, заливка,
                      // полосы серий и кружки частоты перестраиваются
                      // сразу при смене параметров, до сохранения;
                      // отметки пишутся сразу, как и раньше.
                      if (_habitInitial != null) ...[
                        // Цель или Обзор — по типу привычки: числовой
                        // «Цель», булевой «Обзор» (как targetCard /
                        // overviewCard в Loop). Перед «Результатом».
                        if ((_habitLive ?? _habitInitial!).type ==
                            HabitType.numeric)
                          HabitTargetSection(
                            noteId: widget.noteId,
                            config: _habitLive ?? _habitInitial!,
                          )
                        else
                          HabitOverviewSection(
                            noteId: widget.noteId,
                            config: _habitLive ?? _habitInitial!,
                          ),
                        HabitScoreSection(
                          noteId: widget.noteId,
                          config: _habitLive ?? _habitInitial!,
                        ),
                        HabitBarsSection(
                          noteId: widget.noteId,
                          config: _habitLive ?? _habitInitial!,
                        ),
                        HabitHistorySection(
                          noteId: widget.noteId,
                          config: _habitLive ?? _habitInitial!,
                        ),
                        HabitStreaksSection(
                          noteId: widget.noteId,
                          config: _habitLive ?? _habitInitial!,
                        ),
                        HabitFrequencySection(
                          noteId: widget.noteId,
                          config: _habitLive ?? _habitInitial!,
                        ),
                      ],
                    ],
                    // Календарь задачи (код 29): режим, периоды, слои.
                    // Все правки блок пишет сразу (одним параметром —
                    // один Ctrl+Z); под блоком — превью в полном виде.
                    if (_showCalendar)
                      TaskCalendarBlock(noteId: widget.noteId),
                    // Таймер/секундомер (код 30): режим и целевое значение
                    // пишутся сразу, отсчёт — сеансовый. В строке списка —
                    // то же табло и кнопки, но без настроек.
                    if (_showTimer)
                      TaskTimerBlock(
                        noteId: widget.noteId,
                        settings: timerSettings ??
                            const TaskTimerSettings(enabled: true),
                        onTargetChanged: (seconds) =>
                            _timerTargetDraft = seconds,
                      ),
                    // Файлы (код 21): живой менеджер или галерея той же
                    // папки — переключатель внутри блока. Записи в базу
                    // (26/27, 24, 21, 23) блок делает сам, сразу.
                    if (_showFolder) FilesBlock(noteId: widget.noteId),
                    if (_showView) _buildViewBlock(),
                  ],
                ),
              ),
              // ── Низ: полоска + кнопки-иконки ───────────────────────────
              Container(height: 0.5, color: AppAppearance.textSecondary),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                child: Row(
                  children: [
                    ToggleIconButton(
                      tooltip: 'Срок',
                      icon: Icons.event,
                      active: _showDeadline,
                      onPressed: () => setState(() {
                        _showDeadline = !_showDeadline;
                      }),
                    ),
                    const SizedBox(width: 6),
                    ToggleIconButton(
                      tooltip: 'Повтор',
                      icon: Icons.repeat,
                      active: _showRecurrence,
                      onPressed: () => setState(() {
                        _showRecurrence = !_showRecurrence;
                        // Повтор без срока — странно (согласовано):
                        // включаем и блок срока.
                        if (_showRecurrence) _showDeadline = true;
                        // Привычка несовместима со сроком/повтором.
                        if (_showRecurrence || _showDeadline) {
                          if (_showHabit) _habitOffRequested = true;
                          _showHabit = false;
                        }
                      }),
                    ),
                    const SizedBox(width: 6),
                    ToggleIconButton(
                      tooltip: 'Дальние',
                      icon: Icons.schedule,
                      active: _showFar,
                      onPressed: () => setState(() => _showFar = !_showFar),
                    ),
                    const SizedBox(width: 6),
                    ToggleIconButton(
                      tooltip: 'Привычка',
                      icon: Icons.track_changes,
                      active: _showHabit,
                      onPressed: () => setState(() {
                        _showHabit = !_showHabit;
                        _habitOffRequested = !_showHabit;
                        if (_showHabit) {
                          // Привычка вместо срока и повторов.
                          _showDeadline = false;
                          _showRecurrence = false;
                        } else {
                          // Блок размонтируется: живой буфер устареет —
                          // новый блок стартует с initialConfig.
                          _habitLive = null;
                        }
                      }),
                    ),
                    const SizedBox(width: 6),
                    // Календарь — свойство задачи: включён ⇔ параметр
                    // «показывать» (код 29). Сам блок — выше, в теле.
                    ToggleIconButton(
                      tooltip: 'Календарь',
                      icon: Icons.calendar_month,
                      active: _showCalendar,
                      onPressed: _toggleCalendar,
                    ),
                    const SizedBox(width: 6),
                    // Таймер/секундомер — свойство задачи: включён ⇔ в
                    // параметрах (код 30) стоит «показывать». Блок — в теле.
                    ToggleIconButton(
                      tooltip: 'Таймер',
                      icon: Icons.timer,
                      active: _showTimer,
                      onPressed: _toggleTimer,
                    ),
                    const SizedBox(width: 6),
                    // «Папка»: включён ⇔ блок «Файлы» показан. Сама по
                    // себе задача-папка — код 21: пока кнопка нажата,
                    // блок пишет его (при включении — первое место).
                    // «Галерея» задачи ставится якорем в блоке (код 23).
                    // Выключили — секция скрыта, коды 21/23 стираются
                    // сразу (одно действие, один Ctrl+Z).
                    ToggleIconButton(
                      tooltip: 'Папка',
                      icon: Icons.folder_open,
                      active: _showFolder,
                      onPressed: () {
                        final next = !_showFolder;
                        setState(() => _showFolder = next);
                        if (!next) {
                          ref
                              .read(appStateProvider.notifier)
                              .clearFiles(widget.noteId);
                        }
                      },
                    ),
                    const SizedBox(width: 6),
                    // Рисунок: кнопка, пока сцены нет (с ней — вместо
                    // кнопки превьюшка под текстом). Не тумблер: тап
                    // сразу открывает полный экран холста; «активной»
                    // быть не может — блок не заказывается, а рисуется.
                    if (_drawingInitial == null) ...[
                      ToggleIconButton(
                        tooltip: 'Рисунок',
                        icon: Icons.brush,
                        active: false,
                        onPressed: _openDrawingScreen,
                      ),
                      const SizedBox(width: 6),
                    ],
                    ToggleIconButton(
                      tooltip: 'Вид',
                      icon: Icons.visibility_outlined,
                      active: _showView,
                      onPressed: () => setState(() => _showView = !_showView),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Блоки-заказники ─────────────────────────────────────────────────────

  Widget _buildDeadlineBlock() {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: _pickDeadline,
            icon: const Icon(Icons.event, size: AppAppearance.iconSize),
            label: Text(
              _deadline == null
                  ? 'выбрать дату'
                  : '${_deadline!.day.toString().padLeft(2, '0')}.'
                        '${_deadline!.month.toString().padLeft(2, '0')}.'
                        '${_deadline!.year}',
              style: const TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
          ),
          if (_deadline != null)
            SmallIconButton(
              tooltip: 'Очистить дату',
              icon: Icons.close,
              onPressed: () => setState(() => _deadline = null),
            ),
        ],
      ),
    );
  }

  /// Блок «Дальние»: лист-подзадача со сроком дальше «сегодня + N»
  /// не виден (граница — ещё видна). Чекбокс — вкл/выкл, число — дни.
  /// У листа правило «спит» до появления детей.
  Widget _buildFarHideBlock() {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Дальние'),
          Row(
            children: [
              SizedBox(
                width: 26,
                height: 26,
                child: Checkbox(
                  value: _farOn,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  onChanged: (v) => setState(() => _farOn = v ?? false),
                ),
              ),
              const SizedBox(width: 4),
              const Text(
                'скрывать подзадачи дальше',
                style: TextStyle(fontSize: AppAppearance.titleFontSize),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: AppAppearance.farDaysFieldWidth,
                child: TextFormField(
                  initialValue: _farDays.toString(),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: const TextStyle(
                    fontSize: AppAppearance.titleFontSize,
                  ),
                  decoration: thinFieldDecoration(),
                  // Пустое/нулевое — «числа нет»: правило не пишется
                  // (сохранение смотрит на _farDays > 0).
                  onChanged: (v) {
                    final n = int.tryParse(v);
                    setState(() => _farDays = (n != null && n > 0) ? n : 0);
                  },
                ),
              ),
              const SizedBox(width: 4),
              const Text(
                'дн.',
                style: TextStyle(fontSize: AppAppearance.titleFontSize),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildViewBlock() {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Вид'),
          for (final e in ViewRegistry.rowOverrides)
            TriRow(
              label: e.name,
              value: _viewOverrides[e.fieldCode],
              onChanged: (v) => setState(() {
                _viewOverrides[e.fieldCode] = v;
              }),
            ),
          // Действие по умолчанию — под переключателями видимости:
          // одно из трёх, ничего не выбрав — кнопки на главном экране нет.
          const SizedBox(height: 8),
          const SectionLabel('Действие по умолчанию'),
          _buildActionRow('ничего', TaskDefaultAction.none),
          _buildActionRow(
            'открыть первый закрепленный',
            TaskDefaultAction.openPinned,
          ),
          _buildActionRow(
            'запустить секундомер / таймер',
            TaskDefaultAction.timer,
          ),
        ],
      ),
    );
  }

  /// Радиострока выбора действия по умолчанию (выбрать можно одно).
  Widget _buildActionRow(String label, TaskDefaultAction action) {
    final checked = _defaultAction == action;
    return InkWell(
      onTap: () => setState(() => _defaultAction = action),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Icon(
              checked ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 14,
              color: AppAppearance.textPrimary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: const TextStyle(fontSize: AppAppearance.titleFontSize),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
