// ─────────────────────────────────────────────────────────────────────────
// review_editor_screen.dart — полный редактор обзора
//
// Шапка: [← назад = сохранить]; через пустое место шириной с кнопку —
// [↶ отменить] [↷ повторить] (СВОЯ история, только этого экрана), затем
// «Добавить заголовок» (выбор из списка заголовков + «Настроить
// заголовки»), «Добавить текст», «Добавить оценку», «Добавить прогноз» и
// «Саммари» — сбор выделенных блоков из других обзоров по диапазону дат и
// типам. Нижняя
// панель справа — [× отмена (не сохранять)]: выход назад без записи в базу.
// Тело: дата без времени (обязательна) и тип обзора (обязателен), затем
// структурные блоки — текст, оценка 0–5, «Прогноз» и заголовок раздела,
// сколько угодно, в любом порядке и без рамок.
//
// Блок «Прогноз» — две части с тонкой серой линией: сверху текст и
// «Срок» (обязателен), снизу текст и «Сделано, N %» (0–100, можно пусто).
// В правке все его поля доступны сразу; вне правки — простой текст.
//
// Блоки ведут себя как строки задач: первый тап — выделение, второй тап
// по выделенному тексту — правка на месте (текст ⇄ поле). Звёзды меняют
// значение сразу по тапу, выделять строку не нужно. Тап по заголовку
// открывает выбор другого заголовка (занятые в обзоре не предлагаются).
// Порядок — перетаскивание долгим нажатием (штатный
// SliverReorderableList, поднятый блок отбрасывает тень) и Alt+Shift+↑/↓.
//
// Слева от текстовых блоков, оценок и «Прогноза» — маленький кружок
// «Выделен / Не выделен»: залитый — признак стоит, контурный — нет (по
// умолчанию).
// Зона нажатия кружка крупнее самого кружка. Переключение — кликом по
// кружку или пробелом у выделенного блока. Признак сохраняется.
// У блока-заголовка признака нет: кружка слева тоже нет, пробел на нём
// ничего не переключает.
//
// Клавиатура (как в списке задач: в правке блока биндинги навигации
// снимаются, чтобы клавиши дошли до TextField):
//   ↑/↓            — выделить предыдущий / следующий блок
//   Пробел         — «Выделен / Не выделен» у выделенного блока
//                    (у заголовка признака нет — ничего не делает)
//   F2 / Enter     — править выделенный блок (текст или «Прогноз»)
//   Ctrl+Enter     — сохранить правку блока
//   Esc            — отменить правку блока / снять выделение
//   Ctrl+Z, Ctrl+Y, Ctrl+Shift+Z — отмена и повтор правок черновика
//                                  (в правке блока Ctrl+Z — у TextField)
//   Ctrl+Delete    — удалить выделенный блок
//   1–5 / 0        — звёзды выделенного блока-оценки / без звёзд
//
// Повтор пары «тип + дата» запрещён: при выборе занятой комбинации снизу
// сразу появляется подсказка, а сохранение не проходит — экран остаётся
// открытым, пока комбинацию не поменяют (или новый обзор не отменят).
//
// Сохранение — ОДНО действие для общего журнала: репозиторий пишет один
// шаг дневника на всё сохранение (сколько бы блоков ни поменялось).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:typed_data' show Uint8List;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/calendar/date_key.dart'
    show dateKeyOf, dateOfKey, dateTextRu;
import '../core/db/app_database.dart' show ReviewHeading, ReviewType;
import '../core/db/review_repository.dart'
    show
        DuplicateReviewException,
        ReviewBlockInput,
        ReviewBlockKinds,
        ReviewState;
import '../core/id/id_codec.dart' show bytesToUuid, uuidToBytes;
import '../core/review/review_forecast.dart' show ReviewForecast;
import '../state/app_state.dart';
import 'appearance.dart';
import 'common_controls.dart';
import 'review_editor_history.dart';
import 'review_forecast_block.dart';
import 'review_headings_screen.dart';
import 'review_summary.dart';
import 'review_summary_dialog.dart';
import 'screen_chrome.dart';

/// Куда переедет элемент с индексом [index] при перемещении блока
/// [from] → [to] (индексы — до перемещения). Выделение и правка едут
/// вместе со своим блоком.
int? remapIndexAfterMove(int? index, int from, int to) {
  if (index == null) return null;
  if (from == to) return index;
  if (index == from) return to;
  if (from < index && index <= to) return index - 1;
  if (to <= index && index < from) return index + 1;
  return index;
}

class ReviewEditorScreen extends ConsumerStatefulWidget {
  const ReviewEditorScreen({super.key, this.reviewUuid});

  /// null — новый обзор (создаётся при сохранении).
  final Uint8List? reviewUuid;

  @override
  ConsumerState<ReviewEditorScreen> createState() =>
      _ReviewEditorScreenState();
}

/// Черновик блока в редакторе: значение правится на месте, в базу
/// попадает только при сохранении. У «Прогноза» полей несколько — оба
/// текста, срок и процент; в истории они хранятся одним значением (JSON).
class _BlockDraft {
  _BlockDraft({
    required this.kind,
    this.uuid,
    String value = '',
    int rating = 0,
    this.selected = false,
    String extraText = '',
    int? percent,
    this.due,
  }) : controller = TextEditingController(
         text: kind == ReviewBlockKinds.rating ? '' : value,
       ),
       rating = rating {
    if (kind == ReviewBlockKinds.forecast) {
      extraController = TextEditingController(text: extraText);
      percentController = TextEditingController(
        text: percent?.toString() ?? '',
      );
    }
  }

  /// Черновик из значения блока (база, снимок истории, «Саммари»).
  factory _BlockDraft.fromValue({
    required String kind,
    String? uuid,
    String value = '',
    int? rating,
    bool selected = false,
  }) {
    if (kind == ReviewBlockKinds.forecast) {
      final forecast = ReviewForecast.fromValue(value);
      return _BlockDraft(
        kind: kind,
        uuid: uuid,
        value: forecast.topText,
        extraText: forecast.bottomText,
        percent: forecast.percent,
        due: forecast.due,
        selected: selected,
      );
    }
    if (kind == ReviewBlockKinds.rating) {
      return _BlockDraft(
        kind: kind,
        uuid: uuid,
        rating: rating ?? int.tryParse(value.trim()) ?? 0,
        selected: selected,
      );
    }
    return _BlockDraft(
      kind: kind,
      uuid: uuid,
      value: value,
      selected: selected,
    );
  }

  final String kind;
  String? uuid; // uuid существующего блока (после сохранения обновится)
  final TextEditingController controller;
  int rating;

  /// Признак «Выделен / Не выделен» — сохраняется вместе с блоком.
  bool selected;

  /// Срок блока «Прогноз»; null — ещё не указан.
  DateTime? due;

  /// Нижний текст «Прогноза» (у остальных типов — null).
  TextEditingController? extraController;

  /// Процент «Сделано» (у остальных типов — null).
  TextEditingController? percentController;

  /// Текущее значение «Прогноза» из полей.
  ReviewForecast get forecastValue => ReviewForecast(
    topText: controller.text,
    dueKey: due == null ? '' : dateKeyOf(due!),
    bottomText: extraController?.text ?? '',
    percent: int.tryParse(percentController?.text.trim() ?? ''),
  );

  /// Значение блока для базы и снимка истории: у «Прогноза» — JSON,
  /// у оценки — число, у остальных — текст контроллера.
  String get persistedValue {
    if (kind == ReviewBlockKinds.rating) return rating.toString();
    if (kind == ReviewBlockKinds.forecast) return forecastValue.toValue();
    return controller.text;
  }

  /// Узел фокуса поля ввода. Свой у каждого блока: «кадр спустя» просим
  /// фокус у него, а не у экрана (иначе поле остаётся без курсора).
  final FocusNode focusNode = FocusNode();

  /// Фокус нижнего текста и процента «Прогноза».
  final FocusNode extraFocusNode = FocusNode();
  final FocusNode percentFocusNode = FocusNode();

  void dispose() {
    controller.dispose();
    extraController?.dispose();
    percentController?.dispose();
    focusNode.dispose();
    extraFocusNode.dispose();
    percentFocusNode.dispose();
  }
}

class _ReviewEditorScreenState extends ConsumerState<ReviewEditorScreen> {
  final List<_BlockDraft> _blocks = [];

  /// Фокус экрана: держит горячие клавиши (навигация, правка, отмена,
  /// цифры-оценки) и возвращает себе фокус после правки блока.
  final FocusNode _keyboardFocus = FocusNode();

  /// Якорь меню «Добавить заголовок» в шапке (меню открывается под кнопкой).
  final GlobalKey _addHeadingButtonKey = GlobalKey();

  List<ReviewType> _types = const [];
  Uint8List? _typeUuid;
  DateTime _date = DateTime.now();

  /// Живые заголовки в порядке настройки — список для добавления блока.
  List<ReviewHeading> _headings = const [];

  /// Названия заголовков по uuid. Сюда же попадают мягко удалённые:
  /// старый обзор должен показывать название, даже если заголовок убрали.
  final Map<String, String> _headingNames = {};

  /// Выделенный блок (индекс). Первый тап — выделение, второй —
  /// редактирование текста на месте.
  int? _selectedBlock;

  /// Блок, который сейчас правится как поле ввода.
  int? _editingBlock;

  /// Снимок на входе в правку блока: Esc возвращает из него текст, а
  /// Ctrl+Enter записывает из него шаг истории (правка текста — один
  /// шаг, а не по символу).
  ReviewEditorSnapshot? _editBase;

  /// Своя история отмены/повтора. Живёт только пока открыт этот экран —
  /// общий UndoManager и op_journal не участвуют.
  final ReviewEditorHistory _history = ReviewEditorHistory();

  bool _loading = true;
  bool _saving = false;
  String? _savedUuid;
  int _hintToken = 0;

  bool get _isNew => widget.reviewUuid == null;

  @override
  void initState() {
    super.initState();
    // ignore: discarded_futures
    _load();
  }

  @override
  void dispose() {
    for (final b in _blocks) {
      b.dispose();
    }
    _keyboardFocus.dispose();
    super.dispose();
  }

  // ── Загрузка ───────────────────────────────────────────────────────────

  Future<void> _load() async {
    final repo = ref.read(reviewRepositoryProvider);
    var types = <ReviewType>[];
    var headings = <ReviewHeading>[];
    ReviewState? loadedState;
    try {
      types = await repo.reviewTypes();
      headings = await repo.reviewHeadings();
      final id = widget.reviewUuid;
      if (id != null) {
        loadedState = await repo.stateOf(id);
        // Обзор типа, который мягко удалили: показываем его имя в списке,
        // чтобы старый обзор можно было открыть и поправить.
        final own = loadedState;
        if (own != null) {
          final ownType = await repo.reviewTypeByUuid(
            uuidToBytes(own.typeUuid),
          );
          if (ownType != null &&
              !types.any((t) => bytesToUuid(t.uuid) == own.typeUuid)) {
            types = [...types, ownType];
          }
        }
      }
    } catch (_) {
      types = const [];
      headings = const [];
    }

    // Старые обзоры могли ссылаться на мягко удалённый заголовок —
    // догружаем его имя, чтобы блок не остался безымянным.
    final headingNames = <String, String>{
      for (final h in headings) bytesToUuid(h.uuid): h.name,
    };
    final state = loadedState;
    if (state != null) {
      for (final b in state.blocks) {
        if (b.kind != ReviewBlockKinds.heading) continue;
        if (headingNames.containsKey(b.value)) continue;
        try {
          final heading = await repo.reviewHeadingByUuid(
            uuidToBytes(b.value),
          );
          if (heading != null) headingNames[b.value] = heading.name;
        } catch (_) {
          // Битую ссылку оставляем без имени — обзор всё равно откроется.
        }
      }
    }
    if (!mounted) return;

    final now = DateTime.now();
    setState(() {
      _types = types;
      _headings = headings;
      _headingNames
        ..clear()
        ..addAll(headingNames);
      if (state != null) {
        _date = dateOfKey(state.date) ??
            DateTime(now.year, now.month, now.day);
        _typeUuid = uuidToBytes(state.typeUuid);
        for (final b in state.blocks) {
          _blocks.add(
            _BlockDraft.fromValue(
              kind: b.kind,
              uuid: b.uuid,
              value: b.value,
              // У заголовка признака «выделен» нет (ТЗ): старый true не
              // показываем и не тащим дальше.
              selected: b.kind == ReviewBlockKinds.heading ? false : b.selected,
            ),
          );
        }
      } else {
        _date = DateTime(now.year, now.month, now.day);
        _typeUuid = _defaultType(types)?.uuid;
      }
      _loading = false;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        // ignore: discarded_futures
        _checkDateHint();
      }
    });
  }

  /// Тип по умолчанию для нового обзора — «День»; нет его — первый.
  ReviewType? _defaultType(List<ReviewType> types) {
    for (final t in types) {
      if (t.name == 'День') return t;
    }
    return types.isEmpty ? null : types.first;
  }

  ReviewType? get _selectedType {
    final id = _typeUuid;
    if (id == null) return null;
    final key = bytesToUuid(id);
    for (final t in _types) {
      if (bytesToUuid(t.uuid) == key) return t;
    }
    return _types.isEmpty ? null : _types.first;
  }

  // ── Тип, дата ──────────────────────────────────────────────────────────

  void _onTypeChanged(ReviewType type) {
    final before = _snapshot();
    setState(() {
      _typeUuid = type.uuid;
      _remember(before);
    });
    // ignore: discarded_futures
    _checkDateHint();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    final before = _snapshot();
    setState(() {
      _date = DateTime(picked.year, picked.month, picked.day);
      _remember(before);
    });
    // ignore: discarded_futures
    _checkDateHint();
  }

  /// Срок блока «Прогноз»: календарь, затем дата пишется в черновик без
  /// времени. Правка остаётся открытой — снимок истории уже взят при
  /// входе в правку блока, дата входит в тот же шаг.
  Future<void> _pickForecastDue(int index) async {
    if (index < 0 || index >= _blocks.length) return;
    final draft = _blocks[index];
    if (draft.kind != ReviewBlockKinds.forecast) return;
    final picked = await showDatePicker(
      context: context,
      initialDate: draft.due ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      draft.due = DateTime(picked.year, picked.month, picked.day);
    });
  }

  /// Подсказка «такой обзор уже есть» — сразу при выборе типа/даты,
  /// не дожидаясь сохранения. Свободная комбинация снимает подсказку.
  Future<void> _checkDateHint() async {
    final typeUuid = _typeUuid;
    if (typeUuid == null) return;
    final token = ++_hintToken;
    final taken = await ref
        .read(reviewRepositoryProvider)
        .isReviewDateTaken(
          typeUuid: typeUuid,
          date: _date,
          exceptUuid: widget.reviewUuid,
        );
    if (!mounted || token != _hintToken) return;
    final messenger = ScaffoldMessenger.of(context);
    if (!taken) {
      messenger.hideCurrentSnackBar();
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Такой обзор уже есть: этот тип на эту дату'),
        ),
      );
  }

  void _showHint(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  // ── Блоки ──────────────────────────────────────────────────────────────

  void _addBlock(String kind, {String value = ''}) {
    final before = _snapshot();
    final draft = _BlockDraft.fromValue(kind: kind, value: value);
    setState(() {
      _blocks.add(draft);
      final index = _blocks.length - 1;
      _selectedBlock = index;
      // Новый текст и «Прогноз» сразу готовы к вводу; звёзды и заголовок
      // правятся тапом (заголовок — выбор из списка).
      _editingBlock = kind == ReviewBlockKinds.text ||
              kind == ReviewBlockKinds.forecast
          ? index
          : null;
      _editBase = _editingBlock == null ? null : _snapshot();
      _remember(before);
    });
  }

  // ── Саммари ────────────────────────────────────────────────────────────

  /// Блоки черновика для «Саммари»: у оценки значение — число строкой,
  /// у «Прогноза» — JSON с обоими текстами (при возврате из диалога блок
  /// не должен потерять срок и процент), у текста — сам текст.
  List<ReviewSummaryBlock> _summaryBlocks() => [
    for (final b in _blocks)
      ReviewSummaryBlock(
        uuid: b.uuid,
        kind: b.kind,
        value: b.persistedValue,
        selected: b.selected,
      ),
  ];

  /// «Саммари»: диалог с диапазоном дат и типами, затем вставка
  /// выбранных блоков чужих обзоров в черновик. Одно действие — один шаг
  /// своей истории отмены.
  Future<void> _openSummary() async {
    // Пока обзор грузится, собирать некуда: список блоков ещё пуст.
    if (_loading) return;
    final repo = ref.read(reviewRepositoryProvider);
    final before = _snapshot();
    final result = await showReviewSummaryDialog(
      context: context,
      types: [
        for (final t in _types)
          ReviewSummaryTypeOption(uuid: bytesToUuid(t.uuid), name: t.name),
      ],
      currentBlocks: _summaryBlocks(),
      typeOrder: [for (final t in _types) bytesToUuid(t.uuid)],
      headingOrder: [for (final h in _headings) bytesToUuid(h.uuid)],
      loadSources: (from, to, typeUuids) async {
        final entries = await repo.reviewsForSummary(
          dateFrom: dateKeyOf(from),
          dateTo: dateKeyOf(to),
          typeUuids: [for (final id in typeUuids) uuidToBytes(id)],
          exceptUuid: widget.reviewUuid,
        );
        return [
          for (final entry in entries)
            ReviewSummarySource(
              dateKey: entry.review.date,
              typeUuid: bytesToUuid(entry.review.typeUuid),
              sortId: entry.review.id,
              blocks: [
                for (final b in entry.blocks)
                  ReviewSummaryBlock(
                    kind: b.kind,
                    value: b.value,
                    selected: b.selected,
                  ),
              ],
            ),
        ];
      },
    );
    if (!mounted) return;
    // Диалог закрылся — клавиши снова на экране.
    _returnKeyboardFocus();
    if (result == null) return;

    setState(() {
      for (final b in _blocks) {
        b.dispose();
      }
      _blocks
        ..clear()
        ..addAll([
          for (final b in result.blocks)
            _BlockDraft.fromValue(
              kind: b.kind,
              uuid: b.uuid,
              value: b.value,
              selected: b.selected,
            ),
        ]);
      _selectedBlock = null;
      _editingBlock = null;
      _editBase = null;
      _remember(before);
    });
    // Заголовки из чужих обзоров могли быть удалены из настроек —
    // догружаем их названия, иначе блок покажется «Без названия».
    await _reloadHeadings();
  }

  // ── Заголовки разделов ─────────────────────────────────────────────────

  /// Пункт меню «Настроить заголовки» — отдельный от uuid заголовков.
  static const String _headingSettingsItem = '__settings__';

  String _headingName(String uuid) => _headingNames[uuid] ?? 'Без названия';

  /// Меню выбора заголовка: живые заголовки в порядке настройки и внизу
  /// «Настроить заголовки». Уже занятые в обзоре заголовки не предлагаем.
  Future<String?> _showHeadingMenu(
    BuildContext anchor, {
    required Set<String> usedByOthers,
    String? currentUuid,
  }) async {
    final box = anchor.findRenderObject();
    if (box is! RenderBox || !box.attached) return null;
    final pos = box.localToGlobal(Offset.zero);
    final available = _headings.where((h) {
      final id = bytesToUuid(h.uuid);
      return !usedByOthers.contains(id) || id == currentUuid;
    }).toList();

    const itemStyle = TextStyle(
      fontSize: AppAppearance.titleFontSize,
      color: AppAppearance.textPrimary,
    );

    final picked = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        pos.dx,
        pos.dy + box.size.height,
        pos.dx + 280,
        double.infinity,
      ),
      constraints: const BoxConstraints(minWidth: 160, maxWidth: 280),
      items: [
        if (available.isEmpty)
          const PopupMenuItem<String>(
            enabled: false,
            height: 26,
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Нет доступных заголовков',
              style: TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: AppAppearance.textSecondary,
              ),
            ),
          ),
        for (final h in available)
          PopupMenuItem<String>(
            value: bytesToUuid(h.uuid),
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              h.name,
              style: itemStyle,
            ),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: _headingSettingsItem,
          height: 26,
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Text('Настроить заголовки', style: itemStyle),
        ),
      ],
    );
    if (picked == null || !mounted) return null;
    if (picked == _headingSettingsItem) {
      await _openHeadingSettings();
      return null;
    }
    return picked;
  }

  /// «Добавить заголовок»: выбор из списка и вставка нового блока.
  Future<void> _addHeadingBlock() async {
    final anchor = _addHeadingButtonKey.currentContext;
    if (anchor == null) return;
    final used = <String>{
      for (final b in _blocks)
        if (b.kind == ReviewBlockKinds.heading) b.controller.text,
    };
    final picked = await _showHeadingMenu(anchor, usedByOthers: used);
    if (!mounted) return;
    // Меню закрылось (выбор или отмена) — клавиши снова на экране.
    _returnKeyboardFocus();
    if (picked == null) return;
    _addBlock(ReviewBlockKinds.heading, value: picked);
  }

  /// Замена заголовка у существующего блока: тап по блоку открывает то же
  /// меню, только без заголовков, занятых другими блоками.
  Future<void> _changeHeading(int index, BuildContext anchor) async {
    if (index < 0 || index >= _blocks.length) return;
    final draft = _blocks[index];
    if (draft.kind != ReviewBlockKinds.heading) return;
    final usedByOthers = <String>{
      for (var i = 0; i < _blocks.length; i++)
        if (i != index && _blocks[i].kind == ReviewBlockKinds.heading)
          _blocks[i].controller.text,
    };
    final current = draft.controller.text;
    final picked = await _showHeadingMenu(
      anchor,
      usedByOthers: usedByOthers,
      currentUuid: current,
    );
    if (!mounted) return;
    // Меню закрылось (выбор или отмена) — клавиши снова на экране.
    _returnKeyboardFocus();
    if (picked == null || picked == current) return;
    final before = _snapshot();
    setState(() {
      draft.controller.text = picked;
      _remember(before);
    });
  }

  Future<void> _openHeadingSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ReviewHeadingsScreen()),
    );
    if (!mounted) return;
    await _reloadHeadings();
    _returnKeyboardFocus();
  }

  /// Перечитать заголовки после окна настроек: переименование сразу
  /// меняет названия блоков в этом обзоре, новые заголовки появляются в
  /// меню добавления.
  Future<void> _reloadHeadings() async {
    final repo = ref.read(reviewRepositoryProvider);
    var headings = <ReviewHeading>[];
    try {
      headings = await repo.reviewHeadings();
    } catch (_) {
      headings = const [];
    }
    final names = <String, String>{
      for (final h in headings) bytesToUuid(h.uuid): h.name,
    };
    final missing = <String>{
      for (final b in _blocks)
        if (b.kind == ReviewBlockKinds.heading &&
            !names.containsKey(b.controller.text))
          b.controller.text,
    };
    for (final id in missing) {
      try {
        final heading = await repo.reviewHeadingByUuid(uuidToBytes(id));
        if (heading != null) names[id] = heading.name;
      } catch (_) {
        // Битую ссылку оставляем без имени.
      }
    }
    if (!mounted) return;
    setState(() {
      _headings = headings;
      _headingNames
        ..clear()
        ..addAll(names);
    });
  }

  void _deleteSelectedBlock() {
    final index = _selectedBlock;
    if (index == null) return;
    final before = _snapshot();
    setState(() {
      _selectedBlock = null;
      _editingBlock = null;
      _editBase = null;
      _blocks.removeAt(index).dispose();
      _remember(before);
    });
    _returnKeyboardFocus();
  }

  /// Тап по блоку: чужой — выделяем, выделенный текст — правим на месте.
  /// Тап по заголовку сразу открывает выбор другого заголовка.
  void _tapBlock(int index, BuildContext anchor) {
    if (_editingBlock == index) return; // тап попал в само поле ввода
    // Правка предыдущего блока принимается одним шагом истории (у
    // «Прогноза» поля ввода не закрываются тапом «мимо», поэтому шаг
    // записываем здесь).
    if (_editingBlock != null) _stopEditing();
    if (_blocks[index].kind == ReviewBlockKinds.heading) {
      setState(() {
        _selectedBlock = index;
        _editingBlock = null;
        _editBase = null;
      });
      // ignore: discarded_futures
      _changeHeading(index, anchor);
      return;
    }
    if (_selectedBlock == index) {
      _startEditing(index); // блок со звёздами внутри сам отсеет
      return;
    }
    setState(() {
      _selectedBlock = index;
      _editingBlock = null;
      _editBase = null;
    });
    // Поле правки ушло из дерева — горячие клавиши снова на экране.
    _returnKeyboardFocus();
  }

  /// Войти в правку блока на месте. Оценка и заголовок текстом не
  /// редактируются: оценка ставится тапом/цифрами, заголовок — выбором
  /// из списка. У «Прогноза» открываются сразу все поля.
  void _startEditing(int index) {
    if (index < 0 || index >= _blocks.length) return;
    final kind = _blocks[index].kind;
    if (kind == ReviewBlockKinds.rating) return;
    if (kind == ReviewBlockKinds.heading) return;
    if (_editingBlock == index) return;
    final base = _snapshot();
    setState(() {
      _selectedBlock = index;
      _editingBlock = index;
      _editBase = base;
    });
  }

  /// Переключить признак «Выделен / Не выделен» у блока.
  /// У блока-заголовка признака нет: пробел и клик по колонке слева для
  /// него ничего не делают.
  void _toggleBlockSelected(int index) {
    if (index < 0 || index >= _blocks.length) return;
    if (_blocks[index].kind == ReviewBlockKinds.heading) return;
    final before = _snapshot();
    setState(() {
      // Клик по кружку делает блок текущим: пробел дальше работает по нему.
      _selectedBlock = index;
      _blocks[index].selected = !_blocks[index].selected;
      _remember(before);
    });
    _returnKeyboardFocus();
  }

  /// Пробел вне правки — переключить признак у выделенного блока.
  void _toggleSelectedBlockMark() {
    final index = _selectedBlock;
    if (index == null) return;
    _toggleBlockSelected(index);
  }

  /// Войти в правку выделенного блока (Enter / F2).
  void _editSelectedBlock() {
    final index = _selectedBlock;
    if (index == null) return;
    _startEditing(index);
  }

  /// Оценка меняется сразу, без выделения строки.
  void _setRating(int index, int stars) {
    final before = _snapshot();
    setState(() {
      _blocks[index].rating = stars;
      _remember(before);
    });
  }

  /// Цифры 1–5 и 0 — звёзды ТОЛЬКО у выделенного блока-оценки.
  void _setSelectedRating(int stars) {
    final index = _selectedBlock;
    if (index == null) return;
    if (_blocks[index].kind != ReviewBlockKinds.rating) return;
    _setRating(index, stars);
  }

  /// Выйти из правки, сохранив текст блока (Ctrl+Enter / тап мимо).
  /// Правка текста — ОДИН шаг истории: снимок взят на входе в правку.
  void _stopEditing() {
    if (_editingBlock == null) return;
    final base = _editBase;
    _editBase = null;
    setState(() {
      _editingBlock = null;
      if (base != null) _remember(base);
    });
    _returnKeyboardFocus();
  }

  /// Выйти из правки, вернув блок к состоянию на входе (Esc). Для
  /// «Прогноза» возвращаются все поля разом — черновик пересоздаётся из
  /// снимка (значение блока в нём — закодированный JSON).
  void _cancelEditing() {
    final index = _editingBlock;
    if (index == null) return;
    final base = _editBase;
    _editBase = null;
    setState(() {
      _editingBlock = null;
      if (base != null && index < base.blocks.length) {
        final snapshot = base.blocks[index];
        _blocks[index].dispose();
        _blocks[index] = _BlockDraft.fromValue(
          kind: snapshot.kind,
          uuid: snapshot.uuid,
          value: snapshot.value,
          rating: snapshot.rating,
          selected: snapshot.selected,
        );
      }
    });
    _returnKeyboardFocus();
  }

  void _returnKeyboardFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _keyboardFocus.requestFocus();
    });
  }

  void _onEscape() {
    if (_editingBlock != null) {
      _cancelEditing();
      return;
    }
    if (_selectedBlock != null) setState(() => _selectedBlock = null);
  }

  /// ↑/↓ — выделение предыдущего/следующего блока; с пустого выделения
  /// берём первый (вниз) или последний (вверх), как в списке задач.
  void _moveSelection(int delta) {
    if (_blocks.isEmpty) return;
    final current = _selectedBlock;
    final next = current == null
        ? (delta > 0 ? 0 : _blocks.length - 1)
        : (current + delta).clamp(0, _blocks.length - 1).toInt();
    if (next == current) return;
    setState(() => _selectedBlock = next);
  }

  /// Alt+Shift+↑/↓ — сдвиг выделенного блока.
  void _moveSelectedBlock(int delta) {
    final index = _selectedBlock;
    if (index == null) return;
    _moveBlockTo(index, index + delta);
  }

  /// Перестановка блоков: блок едет вместе со своим выделением и правкой.
  void _moveBlockTo(int from, int to) {
    if (from == to) return;
    if (from < 0 || from >= _blocks.length) return;
    if (to < 0 || to >= _blocks.length) return;
    final before = _snapshot();
    setState(() {
      final block = _blocks.removeAt(from);
      _blocks.insert(to, block);
      _selectedBlock = remapIndexAfterMove(_selectedBlock, from, to);
      _editingBlock = remapIndexAfterMove(_editingBlock, from, to);
      _remember(before);
    });
  }

  List<ReviewBlockInput> _blockInputs() => [
    for (final b in _blocks)
      ReviewBlockInput(
        uuid: b.uuid,
        kind: b.kind,
        value: b.persistedValue,
        // У заголовка признака «выделен» нет: в базу он не пишется.
        selected: b.kind == ReviewBlockKinds.heading ? false : b.selected,
      ),
  ];

  // ── Своя история отмены/повтора ────────────────────────────────────────

  /// Снимок черновика. Текст берём из контроллеров: незакрытая правка
  /// тоже попадает в снимок как есть. У «Прогноза» значение — JSON со
  /// всеми полями (тексты, срок, процент): отмена вернёт блок целиком.
  ReviewEditorSnapshot _snapshot() {
    final typeUuid = _typeUuid;
    return ReviewEditorSnapshot(
      date: _date,
      typeUuid: typeUuid == null ? null : bytesToUuid(typeUuid),
      selectedBlock: _selectedBlock,
      blocks: [
        for (final b in _blocks)
          ReviewEditorBlockSnapshot(
            kind: b.kind,
            uuid: b.uuid,
            value: b.kind == ReviewBlockKinds.forecast
                ? b.persistedValue
                : b.controller.text,
            rating: b.rating,
            selected: b.selected,
          ),
      ],
    );
  }

  /// Запомнить шаг, если черновик действительно изменился. Вызывается
  /// внутри setState: кнопки шапки читают глубину истории в build.
  void _remember(ReviewEditorSnapshot before) {
    _history.pushIfChanged(before, _snapshot());
  }

  void _undo() {
    final target = _history.undo(_snapshot());
    if (target == null) return;
    _restore(target);
  }

  void _redo() {
    final target = _history.redo(_snapshot());
    if (target == null) return;
    _restore(target);
  }

  /// Вернуть черновик к снимку: блоки создаются заново (контроллеры
  /// старых освобождаются), правка блока закрывается.
  void _restore(ReviewEditorSnapshot snapshot) {
    setState(() {
      for (final b in _blocks) {
        b.dispose();
      }
      _blocks
        ..clear()
        ..addAll([
          for (final b in snapshot.blocks)
            _BlockDraft.fromValue(
              kind: b.kind,
              uuid: b.uuid,
              value: b.value,
              rating: b.rating,
              selected: b.selected,
            ),
        ]);
      _date = snapshot.date;
      final typeUuid = snapshot.typeUuid;
      if (typeUuid != null) _typeUuid = uuidToBytes(typeUuid);
      _editingBlock = null;
      _editBase = null;
      final selected = snapshot.selectedBlock;
      _selectedBlock =
          selected != null && selected >= 0 && selected < _blocks.length
          ? selected
          : null;
    });
    _returnKeyboardFocus();
    // Дата/тип могли вернуться — подсказка о занятой паре обновляется.
    // ignore: discarded_futures
    _checkDateHint();
  }

  // ── Клавиатура ─────────────────────────────────────────────────────────

  /// Клавиши экрана. В режиме правки блока карта НАМЕРЕННО почти пустая
  /// (как в home_screen): Shortcuts поглощает клавишу при наличии
  /// биндинга, даже если действие бездействует, — поэтому стрелки, Enter,
  /// F2 и цифры обязаны доходить до TextField, а не до наших методов.
  Map<ShortcutActivator, VoidCallback> _shortcutBindings() {
    final bindings = <ShortcutActivator, VoidCallback>{
      // Esc в правке — отменить правку блока, вне правки — снять выделение.
      const SingleActivator(LogicalKeyboardKey.escape): _onEscape,
    };

    if (_editingBlock != null) {
      // В поле Enter — перевод строки (текстовые шорткаты ниже экрана),
      // поэтому сохраняет правку только Ctrl+Enter.
      bindings[const SingleActivator(
        LogicalKeyboardKey.enter,
        control: true,
      )] = _stopEditing;
      bindings[const SingleActivator(
        LogicalKeyboardKey.numpadEnter,
        control: true,
      )] = _stopEditing;
      return bindings;
    }

    bindings.addAll(<ShortcutActivator, VoidCallback>{
      // Движение выделения по блокам.
      const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
          _moveSelection(-1),
      const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
          _moveSelection(1),
      // Пробел — признак «Выделен / Не выделен» у выделенного блока.
      const SingleActivator(LogicalKeyboardKey.space):
          _toggleSelectedBlockMark,
      // Правка выделенного блока (F2 и Enter — как в списке задач).
      const SingleActivator(LogicalKeyboardKey.enter): _editSelectedBlock,
      const SingleActivator(LogicalKeyboardKey.numpadEnter): _editSelectedBlock,
      const SingleActivator(LogicalKeyboardKey.f2): _editSelectedBlock,
      // Удаление выделенного блока (кнопка шапки делает то же самое).
      const SingleActivator(
        LogicalKeyboardKey.delete,
        control: true,
      ): _deleteSelectedBlock,
      // Перенос блока — как в списке задач.
      const SingleActivator(
        LogicalKeyboardKey.arrowUp,
        alt: true,
        shift: true,
      ): () => _moveSelectedBlock(-1),
      const SingleActivator(
        LogicalKeyboardKey.arrowDown,
        alt: true,
        shift: true,
      ): () => _moveSelectedBlock(1),
      // Своя отмена/повтор черновика (общий журнал не участвует).
      const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _undo,
      const SingleActivator(LogicalKeyboardKey.keyY, control: true): _redo,
      const SingleActivator(
        LogicalKeyboardKey.keyZ,
        control: true,
        shift: true,
      ): _redo,
    });

    // Цифры — звёзды выделенного блока-оценки: 1–5 ставят, 0 убирает.
    // Карта НЕ const: у LogicalKeyboardKey свои ==/hashCode, а const-map
    // запрещает ключи с переопределённым равенством.
    final digits = <LogicalKeyboardKey, int>{
      LogicalKeyboardKey.digit0: 0,
      LogicalKeyboardKey.digit1: 1,
      LogicalKeyboardKey.digit2: 2,
      LogicalKeyboardKey.digit3: 3,
      LogicalKeyboardKey.digit4: 4,
      LogicalKeyboardKey.digit5: 5,
      LogicalKeyboardKey.numpad0: 0,
      LogicalKeyboardKey.numpad1: 1,
      LogicalKeyboardKey.numpad2: 2,
      LogicalKeyboardKey.numpad3: 3,
      LogicalKeyboardKey.numpad4: 4,
      LogicalKeyboardKey.numpad5: 5,
    };
    for (final entry in digits.entries) {
      bindings[SingleActivator(entry.key)] = () =>
          _setSelectedRating(entry.value);
    }

    return bindings;
  }

  // ── Сохранение ─────────────────────────────────────────────────────────

  Future<bool> _save() async {
    final typeUuid = _typeUuid;
    if (typeUuid == null) {
      if (mounted) _showHint('Нет доступных типов обзоров');
      return false;
    }
    // Срок блока «Прогноз» обязателен: проверяем до похода в базу, чтобы
    // подсказка была понятной, а правка не терялась.
    final forecastWithoutDue = _blocks.any(
      (b) => b.kind == ReviewBlockKinds.forecast && b.due == null,
    );
    if (forecastWithoutDue) {
      if (mounted) _showHint('Укажите срок в блоке «Прогноз»');
      return false;
    }
    final repo = ref.read(reviewRepositoryProvider);
    final undo = ref.read(undoManagerProvider);
    try {
      if (_isNew) {
        final created = await undo.run(
          () => repo.createReview(
            typeUuid: typeUuid,
            date: _date,
            blocks: _blockInputs(),
          ),
        );
        _savedUuid = bytesToUuid(created.uuid);
      } else {
        final id = widget.reviewUuid!;
        await undo.run(
          () => repo.saveReview(
            id,
            typeUuid: typeUuid,
            date: _date,
            blocks: _blockInputs(),
          ),
        );
        _savedUuid = bytesToUuid(id);
      }
      if (!mounted) return false;
      // Стрелки отмены в состоянии задач узнают о новом шаге.
      await ref.read(appStateProvider.notifier).refresh();
      return true;
    } on DuplicateReviewException {
      if (mounted) _showHint('Такой обзор уже есть: этот тип на эту дату');
      return false;
    } catch (_) {
      if (mounted) _showHint('Не удалось сохранить обзор');
      return false;
    }
  }

  Future<void> _saveAndClose() async {
    if (_saving) return;
    _saving = true;
    try {
      final ok = await _save();
      if (!mounted || !ok) return;
      Navigator.of(context).pop(_savedUuid);
    } finally {
      _saving = false;
    }
  }

  /// Выход назад без сохранения: черновик выбрасывается, в базу ничего
  /// не пишется (у существующего обзора правки тоже не сохраняются).
  void _cancelAndClose() {
    Navigator.of(context).pop();
  }

  /// Удержание 1 секунда на пустом месте нижней панели: изменения
  /// сохраняются (как кнопкой «назад»), обзоры прячутся, программа уходит
  /// к списку задач. Сохранить не удалось (нет типа, пара «тип + дата»
  /// занята) — остаёмся в редакторе: подсказка уже показана, черновик цел.
  Future<void> _holdHideReviews() async {
    if (_saving) return;
    _saving = true;
    try {
      final ok = await _save();
      if (!mounted || !ok) return;
      await ref.read(appStateProvider.notifier).setReviewsMode(false);
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } finally {
      _saving = false;
    }
  }

  // ── Рисование ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (!didPop) {
          // ignore: discarded_futures
          _saveAndClose();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: CallbackShortcuts(
            // Набор клавиш зависит от режима: в правке блока навигация
            // снимается, чтобы стрелки/Enter/цифры дошли до TextField.
            bindings: _shortcutBindings(),
            child: Focus(
              focusNode: _keyboardFocus,
              autofocus: true,
              child: Column(
                children: [
                  ScreenHeaderBar(
                    children: [
                      SmallIconButton(
                        tooltip: 'Назад (сохранить)',
                        icon: Icons.arrow_back,
                        onPressed: _saveAndClose,
                      ),
                      // Пустое место ровно на ширину кнопки: «назад»
                      // и отмена правок — разные группы действий.
                      const SizedBox(width: AppAppearance.iconButtonSize),
                      // Своя отмена/повтор черновика — перед добавлением.
                      BorderedIconButton(
                        tooltip: 'Отменить (${_history.undoDepth})',
                        icon: Icons.undo,
                        onPressed: _history.canUndo ? _undo : null,
                      ),
                      const SizedBox(width: 6),
                      BorderedIconButton(
                        tooltip: 'Повторить (${_history.redoDepth})',
                        icon: Icons.redo,
                        onPressed: _history.canRedo ? _redo : null,
                      ),
                      const SizedBox(width: 10),
                      // На месте прежнего слова «Обзор» — добавление блоков:
                      // сперва заголовок, затем текст, оценка, прогноз и
                      // «Саммари» (ТЗ).
                      ToggleIconButton(
                        key: _addHeadingButtonKey,
                        tooltip: 'Добавить заголовок',
                        icon: Icons.title,
                        active: false,
                        onPressed: _addHeadingBlock,
                      ),
                      const SizedBox(width: 6),
                      ToggleIconButton(
                        tooltip: 'Добавить текст',
                        icon: Icons.notes,
                        active: false,
                        onPressed: () => _addBlock(ReviewBlockKinds.text),
                      ),
                      const SizedBox(width: 6),
                      ToggleIconButton(
                        tooltip: 'Добавить оценку',
                        icon: Icons.star_border,
                        active: false,
                        onPressed: () => _addBlock(ReviewBlockKinds.rating),
                      ),
                      const SizedBox(width: 6),
                      // «Прогноз» — две части: текст + срок, текст +
                      // процент «Сделано» (ТЗ).
                      ToggleIconButton(
                        tooltip: 'Добавить прогноз',
                        icon: Icons.trending_up,
                        active: false,
                        onPressed: () => _addBlock(ReviewBlockKinds.forecast),
                      ),
                      const SizedBox(width: 6),
                      // «Саммари» — сбор выделенных блоков из других
                      // обзоров по диапазону дат и типам (ТЗ).
                      ToggleIconButton(
                        tooltip: 'Саммари',
                        icon: Icons.summarize_outlined,
                        active: false,
                        onPressed: _openSummary,
                      ),
                      const Spacer(),
                      // Удаление блока — правый угол, только при выделении.
                      if (_selectedBlock != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: BorderedIconButton(
                            tooltip: 'Удалить блок',
                            icon: Icons.delete_outline,
                            onPressed: _deleteSelectedBlock,
                          ),
                        ),
                    ],
                  ),
                  const ScreenDivider(),
                  Expanded(
                    child: _loading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppAppearance.textSecondary,
                            ),
                          )
                        : _buildBody(),
                  ),
                  const ScreenDivider(),
                  // Справа внизу — выход назад БЕЗ сохранения (и для
                  // нового обзора, и для существующего). Пустое место —
                  // удержание 1 с: сохранить, спрятать обзоры, к задачам.
                  ScreenBottomBar(
                    children: [
                      ScreenBottomBarHoldArea(onHold: _holdHideReviews),
                      BorderedIconButton(
                        tooltip: 'Отмена (не сохранять)',
                        icon: Icons.close,
                        onPressed: _cancelAndClose,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
          sliver: SliverToBoxAdapter(child: _buildTypeDateRow()),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
          sliver: SliverReorderableList(
            itemCount: _blocks.length,
            itemBuilder: _buildBlockItem,
            // onReorderItem уже отдаёт итоговый индекс (без поправки на
            // удаление перетаскиваемого блока).
            onReorderItem: _moveBlockTo,
            // Поднятый блок отбрасывает тень: видно, что долгое нажатие
            // уже сработало, даже если палец ещё не сдвинулся.
            proxyDecorator: _buildDragProxy,
          ),
        ),
        if (_blocks.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            sliver: SliverToBoxAdapter(child: _hintLine('Блоков нет.')),
          ),
      ],
    );
  }

  /// Тень поднятого (перетаскиваемого) блока. Штатный Material-элевейшн
  /// на белом фоне почти не читается, поэтому тень своя — из
  /// AppAppearance. Анимация 0→1 при взятии/отпускании приходит от
  /// SliverReorderableList.
  Widget _buildDragProxy(
    Widget child,
    int index,
    Animation<double> animation,
  ) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = Curves.easeOut.transform(animation.value);
        final shadow = AppAppearance.dragShadowColor;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: AppAppearance.background,
            boxShadow: [
              BoxShadow(
                color: shadow.withValues(alpha: shadow.a * t),
                blurRadius: AppAppearance.dragShadowBlur * t,
                offset: AppAppearance.dragShadowOffset,
              ),
            ],
          ),
          child: child,
        );
      },
    );
  }

  Widget _hintLine(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 2),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: AppAppearance.previewFontSize,
          color: AppAppearance.textSecondary,
        ),
      ),
    );
  }

  Widget _buildTypeDateRow() {
    final type = _selectedType;
    // Дата — первой, тип — за ней.
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          DialogButton(
            label: dateTextRu(_date),
            onTap: _pickDate,
          ),
          const SizedBox(width: 6),
          if (type == null)
            const Text(
              'Нет типов обзоров',
              style: TextStyle(
                fontSize: AppAppearance.titleFontSize,
                color: AppAppearance.textSecondary,
              ),
            )
          else
            CompactDropdown<ReviewType>(
              value: type,
              items: _types,
              text: (t) => t.name,
              onChanged: _onTypeChanged,
            ),
        ],
      ),
    );
  }

  /// Блок в списке: пока не правится — тянется долгим нажатием целиком
  /// (в правке долгое нажатие принадлежит полю ввода).
  Widget _buildBlockItem(BuildContext context, int index) {
    final draft = _blocks[index];
    final body = _buildBlockBody(context, index);
    return KeyedSubtree(
      key: ObjectKey(draft),
      child: _editingBlock == index
          ? body
          : ReorderableDelayedDragStartListener(index: index, child: body),
    );
  }

  /// Кружок слева от блока: залитый — «Выделен», контурный — «Не
  /// выделен». Сам кружок мелкий, а зона нажатия — вся колонка 20×20:
  /// попасть пальцем по нему легко.
  Widget _buildSelectionMarker(int index, bool selected) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _toggleBlockSelected(index),
      child: SizedBox(
        width: AppAppearance.reviewMarkerColumnWidth,
        height: AppAppearance.reviewMarkerColumnWidth,
        child: Center(
          child: Icon(
            selected ? Icons.circle : Icons.circle_outlined,
            size: AppAppearance.reviewMarkerSize,
            color: AppAppearance.accent,
          ),
        ),
      ),
    );
  }

  Widget _buildBlockBody(BuildContext blockContext, int index) {
    final draft = _blocks[index];
    final isRating = draft.kind == ReviewBlockKinds.rating;
    final isHeading = draft.kind == ReviewBlockKinds.heading;
    final isForecast = draft.kind == ReviewBlockKinds.forecast;
    final selected = _selectedBlock == index;
    final editing = _editingBlock == index;

    final Widget content;
    if (isRating) {
      content = Align(
        alignment: Alignment.centerLeft,
        child: StarRating(
          value: draft.rating,
          showEmpty: true,
          size: AppAppearance.starSizePanel,
          onTap: (stars) => _setRating(index, stars),
        ),
      );
    } else if (isHeading) {
      // Заголовок раздела: крупнее обычного текста, без жирности (ТЗ).
      content = Text(
        _headingName(draft.controller.text),
        style: AppAppearance.reviewHeadingStyle(),
      );
    } else if (isForecast && editing) {
      // В правке «Прогноза» сразу все поля: оба текста, срок и процент.
      content = ReviewForecastEditor(
        topController: draft.controller,
        bottomController: draft.extraController!,
        percentController: draft.percentController!,
        topFocusNode: draft.focusNode,
        bottomFocusNode: draft.extraFocusNode,
        percentFocusNode: draft.percentFocusNode,
        due: draft.due,
        onPickDue: () => _pickForecastDue(index),
      );
      // Фокус — верхнему тексту, но только если ни одно поле блока ещё
      // не в фокусе: иначе тап по проценту возвращал бы курсор наверх.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _editingBlock != index) return;
        if (draft.focusNode.hasFocus ||
            draft.extraFocusNode.hasFocus ||
            draft.percentFocusNode.hasFocus) {
          return;
        }
        draft.focusNode.requestFocus();
      });
    } else if (isForecast) {
      // Вне правки — простой текст: срок и процент как надписи.
      content = ReviewForecastView(forecast: draft.forecastValue);
    } else if (editing) {
      content = TextField(
        controller: draft.controller,
        focusNode: draft.focusNode,
        minLines: 1,
        maxLines: null,
        style: AppAppearance.reviewBodyStyle(),
        decoration: thinFieldDecoration(),
        onTapOutside: (_) => _stopEditing(),
      );
      // Фокус просим КАДР СПУСТЯ (как в списке задач): тап, открывший
      // правку, успевает сам забрать фокус — иначе курсора нет, пока не
      // ткнёшь в поле ещё раз.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _editingBlock != index) return;
        if (!draft.focusNode.hasFocus) draft.focusNode.requestFocus();
      });
    } else {
      content = Text(
        draft.controller.text,
        style: AppAppearance.reviewBodyStyle(),
      );
    }

    // Без рамки и без кнопок: блок читается как одна строка текста.
    // Слева — признак выделения (у заголовка его нет, колонка остаётся
    // пустой, чтобы заголовок был выровнен с остальными блоками), всё
    // содержимое правее неё.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _tapBlock(index, blockContext),
      child: Container(
        constraints: const BoxConstraints(minHeight: 20),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        color: selected ? AppAppearance.selection : AppAppearance.background,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isHeading)
              const SizedBox(width: AppAppearance.reviewMarkerColumnWidth)
            else
              _buildSelectionMarker(index, draft.selected),
            Expanded(child: content),
          ],
        ),
      ),
    );
  }
}
