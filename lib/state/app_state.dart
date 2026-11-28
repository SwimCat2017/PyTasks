// ─────────────────────────────────────────────────────────────────────────
// app_state.dart — состояние приложения (Riverpod, без генерации кода)
//
// Провайдеры — «одна копия на всё приложение». AppState (Notifier) —
// единственный, кто трогает базу; виджеты вызывают его методы и
// слушают его состояние.
//
// Секции AppState: запуск, вид, тапы/правка, редактор, действия,
// перетаскивание (v4.3), отмена.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config.dart'; // newNotePlacement
import '../core/db/app_database.dart';
import '../core/db/database_factory.dart';
import '../core/db/folder_alias_repository.dart';
import '../core/db/note_repository.dart';
import '../core/db/review_repository.dart';
import '../core/db/undo_manager.dart';
import '../core/db/drawing_preview_store.dart' show DrawingPreviewStore;
import '../core/debug_trace.dart'; // ВРЕМЕННО: трассировка
import '../core/external/external_gateway.dart'
    show ExternalFolderGateway, IoFolderGateway;
import '../core/external/external_ref.dart' show normalizeExternalFolder;
import '../core/id/id_codec.dart' show bytesToUuid;
import '../core/hotkey/hotkey_binding.dart' show HotkeyBinding;

import 'dart:convert' show jsonDecode, jsonEncode;

import '../ui/create_location.dart'
    show CreateLocation, CreateMode, shortTaskTitle;
import '../core/external/all_files_access.dart' show AllFilesAccess;
import '../core/external/files_state_store.dart' show FilesStateStore;
import '../core/view/view_elements.dart' show viewOn, viewOff;
import '../core/view/view_resolver.dart';
import '../core/view/view_store.dart';
import '../core/view/visibility_filter.dart';
import '../core/view/task_default_action.dart';
import '../ui/appearance.dart' show AppAppearance;
import '../ui/drop_planner.dart'
    show DropPlan, SiblingOrder, planDrop, siblingOrderOf;
import '../core/recurrence/rule.dart';
import '../core/calendar/task_calendar.dart';
import '../core/timer/task_timer.dart';

import 'dart:typed_data';

import '../core/habit/habit_config.dart';
import '../core/media/media_attachments.dart'
    show MediaAttachment, encodeAttachments, parseAttachments;
import '../core/media/media_gallery.dart' show isGalleryTask;
import 'external_tree.dart';

// ── Провайдеры ─────────────────────────────────────────────────────────────

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = openDatabaseOnDisk();
  ref.onDispose(db.close);
  return db;
});

final noteRepositoryProvider = Provider<NoteRepository>(
  (ref) => NoteRepository(ref.watch(appDatabaseProvider)),
);

/// Обзоры: плоский список, типы и структурные блоки. Отдельная «дверь»
/// к своим таблицам; дневник отмены у них общий с задачами (UndoManager).
final reviewRepositoryProvider = Provider<ReviewRepository>(
  (ref) => ReviewRepository(ref.watch(appDatabaseProvider)),
);

/// Алиасы внешних папок: автономная служба. Состоянием задач не
/// пользуется и его не трогает (Э1 — только реестр имён и путей).
final folderAliasRepositoryProvider = Provider<FolderAliasRepository>(
  (ref) => FolderAliasRepository(ref.watch(appDatabaseProvider)),
);

/// Шлюз к внешним папкам: один на приложение. В программе — dart:io
/// (Windows и Android с полным доступом); тесты экранов подменяют его
/// фейком (FakeFolderGateway), чтобы не трогать настоящий диск.
final externalGatewayProvider = Provider<ExternalFolderGateway>(
  (ref) => const IoFolderGateway(),
);

/// Состояние внешних файлов (files_states): позиция чтения, оценка,
/// название. Читалка берёт его отсюда; тесты экранов переопределяют
/// вместе с базой (appDatabaseProvider).
final filesStateStoreProvider = Provider<FilesStateStore>(
  (ref) => FilesStateStore(ref.watch(appDatabaseProvider)),
);

/// Превьюшки рисунков заметок (drawing_previews): PNG-кэш. Сцена —
/// параметр заметки (код 22), едет с журналом и отменой; превьюшка —
/// ПРОИЗВОДНОЕ от неё, пишется фоном, без журнала (как позиция чтения
/// книг в сторе выше). Пишет AppState.setDrawing при сохранении
/// рисунка в редакторе.
final drawingPreviewStoreProvider = Provider<DrawingPreviewStore>(
  (ref) => DrawingPreviewStore(ref.watch(appDatabaseProvider)),
);

/// «Доступ ко всем файлам» (Android, MANAGE_EXTERNAL_STORAGE): статус,
/// выдача и маркер «в этой версии уже спрашивали» (settings). Без
/// права внешние папки листятся пусто — файлы не видны. Windows —
/// всегда «выдан»; тесты подменяют провайдер фейком, перекрывая
/// платформенные вызовы (checkGranted / request / appVersion).
final allFilesAccessProvider = Provider<AllFilesAccess>(
  (ref) => AllFilesAccess(ref.watch(appDatabaseProvider)),
);

/// Версия оценок/названий книг: +1 после каждого undo/redo. Журнал
/// отмены один на всё — отмена откатывает и оценку книги (setRating
/// из читалки пишет в него), а refresh() про files_states не знает.
/// Виртуальные строки внешней папки (external_row.dart) слушают
/// версию и переспрашивают звёзды при открытом списке; закрытие
/// читалки поднимает её само (правка оценки). Действия с задачами
/// версию не трогают: листинги и оценки тут ни при чём.
///
/// Notifier, а не StateProvider: в этой версии Riverpod StateProvider
/// живёт в legacy-импорте — не тянем его ради одного счётчика.
final filesRatingsVersionProvider = NotifierProvider<FilesRatingsVersion, int>(
  FilesRatingsVersion.new,
);

/// Счётчик версий состояния файлов (см. провайдер выше).
class FilesRatingsVersion extends Notifier<int> {
  @override
  int build() => 0;

  /// Поднять версию: слушатели (строки-книги) переспросят состояние.
  /// Перед подъёмом — забрать из дневника файловые записи: правки в
  /// читалке и на экране свойств пишут в журнал МИМО UndoManager.run,
  /// и без подхвата Ctrl+Z узнавал бы о них лишь после какого-нибудь
  /// действия с задачами (а при пустой стопке — никогда). Поднятые
  /// записи — «новое действие»: повтор (redo) они стирают, как любое
  /// действие пользователя. Подхват — лучшее усилие: база уже закрыта
  /// (teardown теста раньше закрытия экрана) — тихо уходим, версия
  /// всё равно поднимается (как savePosition в читалке).
  Future<void> bump() async {
    try {
      await ref.read(undoManagerProvider).pull();
    } catch (_) {}
    state++;
    // Подтянутые записи меняют и глубину отмены — обновить её в
    // состоянии списка: правки файлов приходят мимо действий с
    // задачами, и без refresh() стрелки отмены/повтора в шапке спали
    // бы до первого действия с задачей. Один рецепт для всех входов
    // (экран свойств, читалка из списка); undo/redo зовут refresh до
    // bump — там выходит чуть двойная работа, зато порядок не меняется.
    try {
      await ref.read(appStateProvider.notifier).refresh();
    } catch (_) {}
  }
}

/// Виртуальное дерево внешних папок: сеансовый кэш листингов,
/// развернутостей и путей алиасов. В базе его нет — содержимое диска
/// не данные задачи. Движок — state/external_tree.dart; рисование
/// виртуальных строк — шаг Э4-2.
final externalTreeProvider = NotifierProvider<ExternalTree, ExternalTreeData>(
  ExternalTree.new,
);

final undoManagerProvider = Provider<UndoManager>(
  (ref) => UndoManager(
    ref.watch(noteRepositoryProvider),
    ref.watch(appDatabaseProvider),
    // Общая копия стора файлов: отмена оценок/названий/описаний
    // обновляет и его кэши (files_states).
    ref.watch(filesStateStoreProvider),
  ),
);

final viewStoreProvider = Provider<ViewStore>(
  (ref) => ViewStore(ref.watch(appDatabaseProvider)),
);

final appStateProvider = NotifierProvider<AppState, AppStateData>(AppState.new);

/// Комбинация глобальной горячей клавиши диалога «Добавить список задач»
/// (Windows; hotkey_manager — системный уровень, работает без фокуса).
///
/// Хранение — settings «hotkey.batchCreate»: JSON HotkeyBinding
/// ({ctrl, alt, shift, meta, key: <keyId LogicalKeyboardKey>}). Нет строки
/// или мусор — дефолт Ctrl+5 (мусор не роняет чтение: fromJsonString
/// отдаёт null — тот же принцип, что у batchCreate.location и
/// habitConfigFromJson).
///
/// Регистрацию в ОС делает НЕ этот Notifier, а слушатель в main.dart
/// (container.listen → BatchCreateHotkeyController.rebind). Согласовано
/// (2026-11-17): при неудачной rebind настройка НЕ откатывается —
/// остаётся сохранённой, следующий запуск попробует снова; клавиша
/// мёртва до следующей смены настройки.
final batchCreateHotkeyProvider =
    NotifierProvider<BatchCreateHotkey, HotkeyBinding>(BatchCreateHotkey.new);

/// Notifier настройки глобальной клавиши «Добавить список задач»
/// (см. провайдер выше).
class BatchCreateHotkey extends Notifier<HotkeyBinding> {
  /// Ключ строки в settings.
  static const String _settingKey = 'hotkey.batchCreate';

  @override
  HotkeyBinding build() => HotkeyBinding.defaultBinding;

  /// Прочитать настройку из базы (старт приложения — main.dart; экран
  /// настроек перечитает при открытии). Мусор и отсутствие строки —
  /// дефолт Ctrl+5. Состояние меняется только при отличии: лишнего
  /// уведомления слушателю не будет.
  Future<void> load() async {
    final raw = await _readSetting(_settingKey);
    final saved =
        HotkeyBinding.fromJsonString(raw) ?? HotkeyBinding.defaultBinding;
    if (state != saved) state = saved;
  }

  /// Сохранить новую комбинацию: сначала в базу, потом состояние. Смена
  /// состояния разбудит слушателя в main.dart — перерегистрация клавиши
  /// в ОС (BatchCreateHotkeyController.rebind: при сбое он откатывает
  /// РЕГИСТРАЦИЮ к прежней, но не настройку — см. провайдер выше).
  ///
  /// Невалидная — ArgumentError на пороге (capture-диалог валиден по
  /// построению, но путь открыт и напрямую). Та же, что стоит, — не
  /// действие: ни записи, ни уведомления.
  Future<void> set(HotkeyBinding binding) async {
    if (!binding.isValid) {
      throw ArgumentError('Невалидная комбинация: ${binding.label}');
    }
    if (state == binding) return;
    await _writeSetting(_settingKey, binding.toJsonString());
    state = binding;
  }

  /// Сброс к дефолту Ctrl+5 (кнопка «Сбросить» в настройках) — обычный
  /// set с дефолтом: строка в settings остаётся с явным значением
  /// (как «показывать выполненные» и batchCreate.location — проект
  /// строки настроек не стирает, явное значение проще удаления).
  Future<void> reset() => set(HotkeyBinding.defaultBinding);

  // SQL настройки — свой: приватные хелперы AppState недоступны, а по
  // проекту каждая настройка держит свой доступ к settings (прецеденты:
  // ViewStore, FilesStateStore, AllFilesAccess).

  Future<String?> _readSetting(String key) async {
    final db = ref.read(appDatabaseProvider);
    final query = db.select(db.settings)..where((s) => s.key.equals(key));
    return (await query.getSingleOrNull())?.value;
  }

  Future<void> _writeSetting(String key, String value) async {
    final db = ref.read(appDatabaseProvider);
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(key: key, value: value),
        );
  }
}

// ── Данные состояния ───────────────────────────────────────────────────────

/// Одна строка списка для рисования: задача + глубина + решённый вид.
class UiTask {
  const UiTask({
    required this.note,
    required this.depth,
    required this.attrs,
    required this.rowView,
    required this.hasChildren,
    this.habitMarks = const [],
  });

  final Note note;
  final int depth;
  final Map<int, String> attrs;
  final RowView rowView;

  /// Есть ли у задачи дети (в том числе скрытые сворачиванием).
  final bool hasChildren;

  /// Отметки истории привычки (пусто — не привычка или не загружено).
  final List<HabitMark> habitMarks;
}

/// Immutable-снимок состояния. Меняется только целиком (copyWith).
class AppStateData {
  const AppStateData({
    this.rows = const [],
    this.selectedId,
    this.selectedBook,
    this.editingId,
    this.editorNoteId,
    this.undoDepth = 0,
    this.redoDepth = 0,
    this.resolver,
    this.dragPlan,
    this.reviewsEnabled = false,
  });

  final List<UiTask> rows;
  final int? selectedId; // выделенная задача (1-й тап)

  /// Путь выделенной книги — txt-строки внешней папки (виртуальная,
  /// не задача). Взаимоисключимо с selectedId: тап по задаче гасит
  /// книгу, тап по книге — задачу. Путь, а не fileKey: путь стабилен
  /// между пересборками списка, fileKey — рантаймный ключ обмена.
  final String? selectedBook;

  final int? editingId; // задача в инлайн-правке (2-й тап)
  final int? editorNoteId; // задача, открытая в ПОЛНОМ редакторе
  final int undoDepth;
  final int redoDepth;
  final ViewResolver? resolver;
  final DropPlan? dragPlan; // живёт только во время перетаскивания

  /// Показ обзоров: независимая настройка программы, переживает
  /// перезапуск. Включается ТОЛЬКО удержанием 2 с на поле ввода
  /// калькулятора, выключается удержанием 1 с на пустом месте нижней
  /// панели. С калькулятором не связан: оба живут вместе.
  final bool reviewsEnabled;

  bool globalOn(String code) => (resolver ?? ViewResolver()).globalOn(code);

  AppStateData copyWith({
    List<UiTask>? rows,
    int? selectedId,
    String? selectedBook,
    int? editingId,
    int? editorNoteId,
    int? undoDepth,
    int? redoDepth,
    ViewResolver? resolver,
    DropPlan? dragPlan,
    bool? reviewsEnabled,
    bool clearDragPlan = false,
    bool clearSelected = false,
    bool clearSelectedBook = false,
    bool clearEditing = false,
    bool clearEditor = false,
  }) {
    return AppStateData(
      rows: rows ?? this.rows,
      selectedId: clearSelected ? null : (selectedId ?? this.selectedId),
      selectedBook: clearSelectedBook
          ? null
          : (selectedBook ?? this.selectedBook),
      editingId: clearEditing ? null : (editingId ?? this.editingId),
      editorNoteId: clearEditor ? null : (editorNoteId ?? this.editorNoteId),
      undoDepth: undoDepth ?? this.undoDepth,
      redoDepth: redoDepth ?? this.redoDepth,
      resolver: resolver ?? this.resolver,
      dragPlan: clearDragPlan ? null : dragPlan,
      reviewsEnabled: reviewsEnabled ?? this.reviewsEnabled,
    );
  }
}

// ── Само состояние ─────────────────────────────────────────────────────────

class AppState extends Notifier<AppStateData> {
  NoteRepository get _repo => ref.read(noteRepositoryProvider);
  UndoManager get _undo => ref.read(undoManagerProvider);
  ViewStore get _store => ref.read(viewStoreProvider);

  String _draft = '';
  bool _inited = false;
  VisibilitySettings _visibility = const VisibilitySettings();
  ViewResolver _resolver = ViewResolver();

  /// Показ обзоров. Включение — только удержание 2 с на поле ввода
  /// калькулятора; выключение — удержание 1 с на пустом месте нижней
  /// панели. Настройка программы: в дневник отмены не пишется,
  /// переживает перезапуск. Калькулятор и его галочка в настройках тут
  /// ни при чём — выключение калькулятора обзоры не гасит.
  bool _reviewsEnabled = false;

  /// Ключ настройки обзоров в settings (исторический: раньше здесь
  /// лежал «режим» — обзоры ИЛИ калькулятор). Не элемент вида: это не
  /// «показать элемент», а доступность экрана (ViewResolver о нём не
  /// знает).
  static const String _reviewsModeKey = 'review.mode';

  /// Значения настройки: 'on' — обзоры видны, 'off' — спрятаны.
  /// Старое 'reviews' (время «режима») читается как включено, чтобы
  /// обновление не гасило уже включённые обзоры.
  static const String _reviewsOnValue = 'on';
  static const String _reviewsOffValue = 'off';

  /// Порядок ВСЕХ живых братьев из последнего снимка дерева. Видимость
  /// его не режет: позиция в базе считается среди всех братьев, а превью
  /// показывает только видимых — переводит drop_planner.
  SiblingOrder _order = const SiblingOrder.empty();

  @override
  AppStateData build() => const AppStateData();

  /// Один раз при старте: история прошлых сеансов — вне отмены.
  Future<void> init() async {
    if (_inited) return;
    _inited = true;
    await _undo.init();
    await _loadVisibilitySettings(); // режим видимости — из settings
    await _loadReviewsMode(); // обзоры включены или спрятаны — из settings
    await reloadView();
  }

  // ── Вид и видимость ─────────────────────────────────────────────────────

  VisibilitySettings get visibilitySettings => _visibility;

  Future<void> reloadView() async {
    _resolver = ViewResolver(overrides: await _store.loadOverrides());
    await refresh();
  }

  Future<void> setVisibility(VisibilitySettings v) async {
    _visibility = v;
    await refresh();
  }

  /// Режим показа выполненных задач — настройка программы (не задачи),
  /// в дневник отмены не пишется (как отклонения вида). Хранится
  /// в settings — переживает перезапуск.
  Future<void> setCompletedVisibility(CompletedVisibility mode) async {
    if (_visibility.completedVisibility == mode) return;
    _visibility = VisibilitySettings(
      completedVisibility: mode,
      hideCompletedAfter: _visibility.hideCompletedAfter,
    );
    await _writeSetting(_completedModeKey, _completedModeToKey(mode));
    await refresh();
  }

  /// Порог «скрывать через время». Действует в этом режиме, но
  /// сохраняется при любом — переключение режимов порог не теряет.
  Future<void> setHideCompletedAfter(Duration value) async {
    if (_visibility.hideCompletedAfter == value) return;
    _visibility = VisibilitySettings(
      completedVisibility: _visibility.completedVisibility,
      hideCompletedAfter: value,
    );
    await _writeSetting(_hideAfterMsKey, value.inMilliseconds.toString());
    await refresh();
  }

  static const String _completedModeKey = 'visibility.completedMode';
  static const String _hideAfterMsKey = 'visibility.hideAfterMs';

  /// Включить/выключить показ обзоров. Включение — удержание 2 с на поле
  /// ввода калькулятора (единственное место), выключение — удержание 1 с
  /// на пустом месте нижней панели. Настройка программы: в дневник
  /// отмены не пишется, переживает перезапуск. Калькулятор не трогает.
  Future<void> setReviewsMode(bool enabled) async {
    if (_reviewsEnabled == enabled) return;
    _reviewsEnabled = enabled;
    await _writeSetting(
      _reviewsModeKey,
      enabled ? _reviewsOnValue : _reviewsOffValue,
    );
    await refresh();
  }

  Future<void> _loadReviewsMode() async {
    final raw = await _readSetting(_reviewsModeKey);
    // Нет строки или мусор — обзоры спрятаны (как по умолчанию);
    // 'reviews' — старое значение «режима обзоров».
    _reviewsEnabled = raw == _reviewsOnValue || raw == 'reviews';
  }

  Future<void> _loadVisibilitySettings() async {
    final modeRaw = await _readSetting(_completedModeKey);
    final msRaw = await _readSetting(_hideAfterMsKey);
    final CompletedVisibility mode = switch (modeRaw) {
      'hide' => CompletedVisibility.hideCompleted,
      'late' => CompletedVisibility.hideLateCompleted,
      _ => CompletedVisibility.showCompleted, // нет строки/мусор — дефолт
    };
    final ms = msRaw == null ? null : int.tryParse(msRaw);
    _visibility = VisibilitySettings(
      completedVisibility: mode,
      hideCompletedAfter: ms != null && ms >= 0
          ? Duration(milliseconds: ms)
          : VisibilitySettings.defaultHideCompletedAfter,
    );
  }

  static String _completedModeToKey(CompletedVisibility mode) => switch (mode) {
    CompletedVisibility.showCompleted => 'show',
    CompletedVisibility.hideCompleted => 'hide',
    CompletedVisibility.hideLateCompleted => 'late',
  };

  Future<String?> _readSetting(String key) async {
    final db = ref.read(appDatabaseProvider);
    final query = db.select(db.settings)..where((s) => s.key.equals(key));
    return (await query.getSingleOrNull())?.value;
  }

  Future<void> _writeSetting(String key, String value) async {
    final db = ref.read(appDatabaseProvider);
    await db
        .into(db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion.insert(key: key, value: value),
        );
  }

  /// Перечитать дерево из базы и пересобрать список видимых строк.
  Future<void> refresh() async {
    final t0 = traceNowMs(); // ВРЕМЕННО
    final snap = await _repo.loadTree();
    // Порядок всех живых братьев — до фильтра видимости: он нужен плану
    // дропа, чтобы позиция совпадала с той, что ждёт база (см. SiblingOrder).
    _order = siblingOrderOf(snap.notes);
    final visible = filterVisible(
      notes: snap.notes,
      attrsByNote: snap.attrsByNote,
      settings: _visibility,
    );
    final parentsWithKids = snap.notes.map((n) => n.parentId).toSet();

    // Привычки: подтягиваем историю отметок только для них —
    // обычные задачи не платят за незнакомые им таблицы.
    final habitIds = <int>{};
    for (final v in visible) {
      if (v.attrs.containsKey(FieldCodes.habitConfig)) {
        habitIds.add(v.note.id);
      }
    }
    final marksByNote = <int, List<HabitMark>>{};
    for (final id in habitIds) {
      marksByNote[id] = await _repo.habitMarksOf(id);
    }

    final rows = [
      for (final v in visible)
        UiTask(
          note: v.note,
          depth: v.depth,
          attrs: v.attrs,
          rowView: _resolver.resolveRow(v.attrs),
          hasChildren: parentsWithKids.contains(v.note.id),
          habitMarks: marksByNote[v.note.id] ?? const [],
        ),
    ];

    final alive = rows.map((r) => r.note.id).toSet();
    final s = state;
    state = AppStateData(
      rows: rows,
      selectedId: (s.selectedId != null && alive.contains(s.selectedId))
          ? s.selectedId
          : null,
      // Выделение книги живёт через пересборку: refresh про виртуальные
      // строки не знает (они не задачи), а действия с задачами и
      // отмена/повтор не должны снимать выделение книги. Книга могла
      // исчезнуть из вида (свернули папку) — выделение снимет следующий
      // тап; экран свойств (шаг 3) открывается по пути и без строки.
      selectedBook: s.selectedBook,
      editingId: (s.editingId != null && alive.contains(s.editingId))
          ? s.editingId
          : null,
      undoDepth: _undo.undoDepth,
      redoDepth: _undo.redoDepth,
      resolver: _resolver,
      reviewsEnabled: _reviewsEnabled,
    );
    // ВРЕМЕННО
    trace(
      'state',
      'refresh rows=${rows.length} visible=${visible.length} '
          '${traceNowMs() - t0}ms',
    );
  }

  // ── Тапы и инлайн-правка ────────────────────────────────────────────────

  Future<void> tapRow(int id) async {
    if (state.editingId != null && state.editingId != id) {
      await commitEditing();
    }
    if (id == state.selectedId) {
      if (state.editingId == id) return; // уже в правке — не сбрасываем
      final row = _rowById(id);
      if (row == null) return;
      _draft = row.note.title;
      state = state.copyWith(editingId: id);
      return;
    }
    // Выделение задачи гасит выделение книги (взаимоисключительность).
    state = state.copyWith(selectedId: id, clearSelectedBook: true);
  }

  Future<void> tapBackground() async {
    await commitEditing();
    state = state.copyWith(clearSelected: true, clearSelectedBook: true);
  }

  /// Тап по строке-книге (виртуальная строка внешней папки): первый тап —
  /// выделение, взаимоисключимое с задачей (её выделение и инлайн-правка
  /// гаснут). Повторный тап по ВЫДЕЛЕННОЙ книге — чтение, но его делает
  /// сам список (external_row): ему виднее, КАК читать, и с таким тапом
  /// он сюда не заходит. Тап по кольцу — сразу чтение, выделение не
  /// трогает (зону различает тоже список).
  Future<void> tapBook(String path) async {
    if (state.editingId != null) await commitEditing();
    state = state.copyWith(selectedBook: path, clearSelected: true);
  }

  void updateDraft(String text) => _draft = text;

  // ── Клавиатурная навигация по списку (Windows) ──────────────────────
  //
  // Методы двигают ВЫДЕЛЕНИЕ по видимым строкам (state.rows), НЕ входя
  // в правку: стрелки в списке — это выбор, а не редактирование (в
  // Windows-списках так же). Во время правки методы бездействуют —
  // клавиши уходят в TextField (там курсор). В UI это дублируется
  // выключенным Action (см. keyboard/list_navigation.dart), но сами
  // методы тоже должны быть безопасны — тесты зовут их напрямую.
  //
  // Книги в state.rows не входят (они — виртуальные строки): если
  // выделена книга, шаг стрелкой снимает её и берёт первую/последнюю
  // задачу. Полная навигация по книгам — отдельный шаг.
  //
  // Возвращают true, если выделение изменилось. false — двигаться
  // некуда, список пуст, идёт правка/драг, или строка уже крайняя.
  // Возврат нужен на будущее: следующий слой клавиш сможет «отдать
  // клавишу выше», если здесь ничего не произошло.

  /// Шаг по видимым строкам: [delta] = +1 вниз, −1 вверх.
  /// С пустого выделения: вниз → первая, вверх → последняя.
  /// При выделенной книге: снимаем книгу, берём первую (вниз) или
  /// последнюю (вверх) задачу.
  Future<bool> moveSelection(int delta) async {
    if (delta == 0) return false;
    // Правка и драг — не время для навигации.
    if (state.editingId != null || state.dragPlan != null) return false;
    final rows = state.rows;
    if (rows.isEmpty) return false;

    // С выделенной книгой: книга — не задача; шаг снимает её и берёт
    // крайнюю задачу в нужную сторону (вниз — первую, вверх — последнюю).
    final wasBookSelected = state.selectedBook != null;
    final int nextIndex;
    if (wasBookSelected || state.selectedId == null) {
      nextIndex = delta > 0 ? 0 : rows.length - 1;
    } else {
      final current = rows.indexWhere((r) => r.note.id == state.selectedId);
      if (current < 0) {
        // Строки в снимке нет (устаревшее выделение) — как с пустого.
        nextIndex = delta > 0 ? 0 : rows.length - 1;
      } else {
        final target = current + delta;
        if (target < 0 || target >= rows.length) return false; // край
        nextIndex = target;
      }
    }

    state = state.copyWith(
      selectedId: rows[nextIndex].note.id,
      clearSelectedBook: true, // книга, если была, гаснет
    );
    return true;
  }

  /// Home: выделить первую видимую. При пустом списке — false.
  Future<bool> selectFirstVisible() async {
    if (state.editingId != null || state.dragPlan != null) return false;
    final rows = state.rows;
    if (rows.isEmpty) return false;
    state = state.copyWith(
      selectedId: rows.first.note.id,
      clearSelectedBook: true,
    );
    return true;
  }

  /// End: выделить последнюю видимую.
  Future<bool> selectLastVisible() async {
    if (state.editingId != null || state.dragPlan != null) return false;
    final rows = state.rows;
    if (rows.isEmpty) return false;
    state = state.copyWith(
      selectedId: rows.last.note.id,
      clearSelectedBook: true,
    );
    return true;
  }

  /// Сколько строк считаем «страницей», когда home_screen не передал
  /// точную высоту viewport. PgUp/PgDown в норме идут по пикселям
  /// (viewport из ScrollController), а этот запас — для тестов и для
  /// случаев, когда пиксели недоступны (например, вызов из AppState
  /// напрямую). 5 — компромисс: не одна строка и не «весь список».
  static const int pageStep = 5;

  /// PgUp/PgDown: шаг на «страницу» по видимым строкам.
  ///
  /// [down] — true = PgDown (вниз), false = PgUp (вверх).
  /// [step] — сколько строк пропустить; null = [pageStep]. home_screen
  /// передаёт сюда реальный шаг, посчитанный по высоте viewport, —
  /// тогда PgDown уезжает ровно на экран, а не на N абстрактных строк.
  ///
  /// Семантика краёв — как у стрелок: с пустого выделения вниз →
  /// первая, вверх → последняя; на краю — остаёмся (false); при
  /// выделенной книге — снимаем её и берём крайнюю.
  Future<bool> moveSelectionByPage({required bool down, int? step}) async {
    if (state.editingId != null || state.dragPlan != null) return false;
    final rows = state.rows;
    if (rows.isEmpty) return false;
    final n = (step == null || step <= 0) ? pageStep : step;

    final wasBookSelected = state.selectedBook != null;
    final int nextIndex;
    if (wasBookSelected || state.selectedId == null) {
      // С пустого/книги — как у стрелок: вниз в первую, вверх в последнюю.
      nextIndex = down ? 0 : rows.length - 1;
    } else {
      final current = rows.indexWhere((r) => r.note.id == state.selectedId);
      if (current < 0) {
        nextIndex = down ? 0 : rows.length - 1;
      } else {
        final target = current + (down ? n : -n);
        // У края: если до него меньше целой страницы — встаём на
        // крайнюю (первую при PgUp, последнюю при PgDown). Это не
        // «отказ»: пользователь нажал PgDown — хочет вниз, и если
        // страницы не хватает, логичный результат — последняя строка
        // (как в Windows-списках). Совсем некуда (уже на краю) —
        // выделение не меняется, возвращаем false.
        if (down) {
          if (current >= rows.length - 1) return false; // уже последняя
          nextIndex = target >= rows.length ? rows.length - 1 : target;
        } else {
          if (current <= 0) return false; // уже первая
          nextIndex = target < 0 ? 0 : target;
        }
      }
    }

    state = state.copyWith(
      selectedId: rows[nextIndex].note.id,
      clearSelectedBook: true,
    );
    return true;
  }

  /// Alt+Shift+↑/↓: сдвинуть выделенную задачу на один шаг среди её
  /// братьев (на том же уровне). [delta] = -1 вверх, +1 вниз.
  /// На краю (нет брата сверху/снизу) — false, не действие.
  /// Переиспользует moveTo: одна транзакция, один Ctrl+Z, refresh
  /// сохраняет выделение (строка остаётся живой).
  Future<bool> moveSelectedSibling(int delta) async {
    if (delta == 0) return false;
    if (state.editingId != null || state.dragPlan != null) return false;
    final id = state.selectedId;
    if (id == null) return false;
    final row = _rowById(id);
    if (row == null) return false;

    // ВИДИМЫЕ братья — те же, кого пользователь видит на экране
    // (state.rows — плоский список видимых строк после filterVisible).
    // Шаг «на одного брата» должен быть шагом «на одного ВИДИМОГО
    // брата»: иначе Alt+Shift+↑ «прыгает» мимо скрытого (выполненного
    // или свёрнутого) брата, и визуально ничего не меняется.
    final parentId = row.note.parentId;
    final visibleSiblings = <UiTask>[];
    for (final r in state.rows) {
      if (r.note.parentId == parentId) visibleSiblings.add(r);
    }
    final currentVisibleIdx =
        visibleSiblings.indexWhere((r) => r.note.id == id);
    if (currentVisibleIdx < 0) return false;

    final targetVisibleIdx = currentVisibleIdx + delta;
    if (targetVisibleIdx < 0 || targetVisibleIdx >= visibleSiblings.length) {
      return false; // край среди видимых — не действие
    }
    final targetVisible = visibleSiblings[targetVisibleIdx];

    // Переводим «индекс среди видимых» в «индекс среди ВСЕХ живых
    // братьев без перемещаемой» — это то, что ждёт moveTo/moveNote
    // (position = индекс среди всех живых братьев, включая скрытых).
    final allSiblings = (await _repo.childrenOf(parentId))
        .where((n) => n.id != id)
        .toList();
    final targetAllIdx =
        allSiblings.indexWhere((n) => n.id == targetVisible.note.id);
    if (targetAllIdx < 0) return false; // рассинхрон видимых и живых
    // Вверх — ставим ПЕРЕД видимым соседом; вниз — ПОСЛЕ него.
    final allPos = delta < 0 ? targetAllIdx : targetAllIdx + 1;

    await moveTo(id, parentId, allPos);
    return true;
  }

  /// Alt+Shift+→: повысить уровень вложенности — выделенная становится
  /// ПОСЛЕДНИМ ребёнком брата сверху (предыдущего видимого брата того
  /// же родителя). Если брата сверху нет — false. Если брат сверху
  /// свёрнут — разворачиваем его, чтобы выделенная не пропала из вида
  /// (согласовано: пользователь ждёт видеть результат). Одна транзакция
  /// (разворот брата + перенос), один Ctrl+Z.
  Future<bool> indentSelected() async {
    if (state.editingId != null || state.dragPlan != null) return false;
    final id = state.selectedId;
    if (id == null) return false;
    final row = _rowById(id);
    if (row == null) return false;

    final parentId = row.note.parentId;
    // ВИДИМЫЕ братья того же родителя — как в moveSelectedSibling.
    final visibleSiblings = <UiTask>[];
    for (final r in state.rows) {
      if (r.note.parentId == parentId) visibleSiblings.add(r);
    }
    final currentIdx = visibleSiblings.indexWhere((r) => r.note.id == id);
    if (currentIdx <= 0) return false; // брата сверху нет
    final prevSibling = visibleSiblings[currentIdx - 1];
    final prevId = prevSibling.note.id;
    final prevCollapsed =
        prevSibling.attrs[FieldCodes.collapsed] == '1';

    await _undo.run(() async {
      // Свёрнутый брат сверху — разворачиваем: иначе выделенная станет
      // ребёнком и пропадёт из вида (согласовано).
      if (prevCollapsed) {
        await _repo.applyNoteAttr(
          prevSibling.note.uuid,
          FieldCodes.collapsed,
          null,
        );
      }
      // Переносим выделенную последним ребёнком брата сверху.
      // position: null — «в конец» (moveNote сам поставит после всех).
      await _repo.moveNote(
        row.note.uuid,
        newParentId: prevId,
        position: null,
      );
    });
    await refresh();
    return true;
  }

    /// Alt+Shift+←: понизить уровень вложенности — выделенная становится
  /// СЛЕДУЮЩИМ братом своего родителя (сразу после него) на уровне
  /// родителя. Если родителя нет (в корне) — false. Одна транзакция,
  /// один Ctrl+Z.
  Future<bool> outdentSelected() async {
    if (state.editingId != null || state.dragPlan != null) return false;
    final id = state.selectedId;
    if (id == null) return false;
    final row = _rowById(id);
    if (row == null) return false;

    final oldParentId = row.note.parentId;
    if (oldParentId == null) return false; // в корне — некуда

    // Родитель выделенной — берём из state.rows (он там есть, иначе
    // выделенной бы не было: родитель развёрнут, ребёнок виден).
    UiTask? oldParentRow;
    for (final r in state.rows) {
      if (r.note.id == oldParentId) {
        oldParentRow = r;
        break;
      }
    }
    if (oldParentRow == null) return false; // родителя нет в снимке
    final grandParentId = oldParentRow.note.parentId;

    // Позиция родителя среди его братьев — чтобы встать сразу после
    // него на уровне деда. Индекс среди братьев БЕЗ перемещаемой.
    final parentSiblings = (await _repo.childrenOf(grandParentId))
        .where((n) => n.id != id)
        .toList();
    final parentIdx = parentSiblings.indexWhere(
      (n) => n.id == oldParentId,
    );
    if (parentIdx < 0) return false; // рассинхрон
    final targetPos = parentIdx + 1; // сразу после родителя

    await _undo.run(
      () => _repo.moveNote(
        row.note.uuid,
        newParentId: grandParentId,
        position: targetPos,
      ),
    );
    await refresh();
    return true;
  }

  /// ←/→: свернуть/развернуть выделенную задачу. [collapsed] = true —
  /// свернуть, false — развернуть. Сворачивать/разворачивать есть что
  /// только у задачи с детьми — иначе false, не действие. Уже в
  /// нужном состоянии — тоже false.
  Future<bool> setCollapsedSelected(bool collapsed) async {
    if (state.editingId != null || state.dragPlan != null) return false;
    final id = state.selectedId;
    if (id == null) return false;
    final row = _rowById(id);
    if (row == null) return false;
    // Виртуальных детей у задачи-папки больше нет — сворачивать есть
    // что только при реальных детях.
    if (!row.hasChildren) return false;
    final isCollapsedNow = row.attrs[FieldCodes.collapsed] == '1';
    if (isCollapsedNow == collapsed) return false;

    await _undo.run(
      () => _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.collapsed,
        collapsed ? '1' : null,
      ),
    );
    await refresh();
    return true;
  }

  /// Esc в инлайн-правке: выйти из правки, НЕ сохраняя черновик.
  /// Заголовок остаётся прежним, записей в журнал нет — это не действие,
  /// а отказ от него. Симметрия с [commitEditing] (Enter): тот сохраняет,
  /// этот отбрасывает. Вне правки — false, ничего не делает.
  Future<bool> cancelEditing() async {
    final id = state.editingId;
    if (id == null) return false;
    // Черновик выбрасываем: дальнейшие updateDraft/commitEditing
    // увидят пустую строку, но commitEditing уже не вызовется —
    // editingId сброшен, следующий tapRow начнёт с заголовка.
    _draft = '';
    state = state.copyWith(clearEditing: true);
    return true;
  }

  Future<void> commitEditing() async {
    final id = state.editingId;
    if (id == null) return;
    final row = _rowById(id);
    state = state.copyWith(clearEditing: true);
    if (row == null) return;

    final text = _draft.trim();
    // Пустой черновок — ТОЖЕ действие, если пользователь стирал
    // (черновик менялся относительно заголовка): сознательное
    // стирание сохраняется (баг «заголовок не стирался»).
    // «Вошёл и сразу вышел» — черновик равен заголовку, не менялся:
    // не действие, заголовок цел (правило сохраняется).
    if (text != row.note.title) {
      await _undo.run(() => _repo.updateNote(row.note.uuid, title: text));
    }
    await refresh();
  }

  // ── Полный редактор ─────────────────────────────────────────────────────

  Future<void> openEditor(int noteId) async {
    await commitEditing(); // инлайн-правку — сперва завершить
    state = state.copyWith(editorNoteId: noteId);
  }

  void closeEditor() {
    state = state.copyWith(clearEditor: true);
  }

  /// Срок задачи: установить (не-null) или снять (null).
  Future<void> setDeadline(int noteId, DateTime? deadline) async {
    final row = _rowById(noteId);
    if (row == null) return;
    await _undo.run(
      () => _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.deadline,
        deadline == null ? null : deadline.toIso8601String(),
      ),
    );
    await refresh();
  }

  /// Правило «скрывать дальние подзадачи» (блок «Дальние» в редакторе):
  /// [on] — включено, [days] — за сколько дней. days == null — правило
  /// убирается целиком, обе строки атрибутов (как «Срок» при скрытии
  /// блока с заполненным сроком). Обе записи — одной группой дневника:
  /// один Ctrl+Z.
  Future<void> setFarHide(int noteId, {required bool? on, int? days}) async {
    final row = _rowById(noteId);
    if (row == null) return;
    await _undo.run(() async {
      await _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.hideLaterDays,
        days == null ? null : days.toString(),
      );
      await _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.hideLaterOn,
        days == null ? null : (on == true ? '1' : '0'),
      );
    });
    await refresh();
  }

  /// Внешняя папка задачи (код 21) из живого снимка. null — не задана.
  /// Читается в редакторе и в блоке «Файлы» (галерея), чтобы не
  /// тащить attrs наружу.
  String? externalFolderOf(int noteId) {
    final row = _rowById(noteId);
    return row?.attrs[FieldCodes.externalFolder];
  }

  /// Внешняя папка задачи (код 21): «алиас» или «алиас/подпапка».
  /// Нормализуется (пробелы, «\» → «/», пустые сегменты долой); пустое
  /// или недопустимое («..») — строки нет. Алиас не проверяем: его может
  /// не быть на этом устройстве — ссылка ждёт пересоздания алиаса.
  Future<void> setExternalFolder(int noteId, String? value) async {
    final row = _rowById(noteId);
    if (row == null) return;
    await _undo.run(
      () => _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.externalFolder,
        normalizeExternalFolder(value),
      ),
    );
    await refresh();
  }

  /// Рисунок заметки (код 22): сцена (.markdraw-текст) или null —
  /// рисунка нет. Чтение — из живого снимка списка (как habitOf).
  String? drawingOf(int noteId) {
    final row = _rowById(noteId);
    return row?.attrs[FieldCodes.drawing];
  }

  /// Рисунок закреплён скрепкой (код 28): показывать его в списке
  /// первым — перед закреплёнными файлами и медиа галереи.
  bool isDrawingPinnedOf(int noteId) {
    final row = _rowById(noteId);
    return row?.attrs[FieldCodes.drawingPinned] == '1';
  }

  /// Поставить/снять скрепку рисунка (код 28). Нет рисунка — скрепке
  /// нечего закреплять: состояние не меняется. Уже как надо — не
  /// действие (ни записи, ни журнала).
  Future<void> setDrawingPinned(int noteId, bool pinned) async {
    final row = _rowById(noteId);
    if (row == null) return;
    if (row.attrs[FieldCodes.drawing] == null) return;
    final current = row.attrs[FieldCodes.drawingPinned] == '1';
    if (current == pinned) return;
    await _undo.run(
      () => _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.drawingPinned,
        pinned ? '1' : null,
      ),
    );
    await refresh();
  }

  /// Сохранить/убрать рисунок заметки (null — убрать сцену).
  ///
  /// Сцена — обычный параметр заметки (applyNoteAttr): журнал, Ctrl+Z
  /// и будущая синхронизация — «бесплатно», undo_manager не трогаем.
  /// Превьюшка (PNG) — ПРОИЗВОДНОЕ от сцены: фоном, без журнала и
  /// отмены, как позиция чтения книги. Поэтому отмена вернёт сцену,
  /// но не превьюшку — она пересоздаётся следующим сохранением.
  ///
  /// Сцена не изменилась — не действие: ни журнал, ни превьюшка.
  /// Сцена убрана — кэш убираем и снимаем скрепку (код 28): закреплять
  /// нечего, и новый рисунок не должен «всплыть» в списке сам.
  /// Сцена не-null при null-превьюшке (экспорт не удался) — кэш тоже
  /// убираем: устаревшая превьюшка хуже отсутствующей.
  Future<void> setDrawing(
    int noteId,
    String? content,
    Uint8List? previewPng,
  ) async {
    final row = _rowById(noteId);
    if (row == null) return;
    final before = row.attrs[FieldCodes.drawing];
    if (before == content) return; // не действие

    await _undo.run(() async {
      await _repo.applyNoteAttr(row.note.uuid, FieldCodes.drawing, content);
      if (content == null) {
        // Скрепка рисунка — часть того же действия: один Ctrl+Z.
        await _repo.applyNoteAttr(
          row.note.uuid,
          FieldCodes.drawingPinned,
          null,
        );
      }
    });
    final store = ref.read(drawingPreviewStoreProvider);
    if (content == null || previewPng == null) {
      await store.removePreview(row.note.uuid);
    } else {
      await store.savePreview(row.note.uuid, previewPng);
    }
    await refresh();
  }

  // ── Закреплённые файлы (код 24) ────────────────────────────────────────

  /// Снимок закреплённого задачи из живого состояния (как
  /// recurrencesOf / habitOf): источник правды — state.rows, редактор
  /// держит свой буфер.
  List<MediaAttachment> mediaAttachmentsOf(int noteId) {
    final row = _rowById(noteId);
    if (row == null) return const [];
    return parseAttachments(row.attrs[FieldCodes.mediaAttachments]);
  }

  /// Сохранить/заменить список вложений. Пустой список — вложений нет:
  /// строка параметра убирается (как value == null у applyNoteAttr).
  /// Список не изменился — не действие: ни записи, ни refresh.
  ///
  /// Одна группа undo на всё изменение: один Ctrl+Z возвращает
  /// предыдущий набор. Сравнение — по списку как множеству порядка
  /// (порядок отображения важен пользователю, значит и в сравнении
  /// он важен).
  Future<void> setMediaAttachments(
    int noteId,
    List<MediaAttachment> items,
  ) async {
    final row = _rowById(noteId);
    if (row == null) return;
    final before = parseAttachments(row.attrs[FieldCodes.mediaAttachments]);
    if (_attachmentsEqual(before, items)) return;

    final json = items.isEmpty ? null : encodeAttachments(items);
    await _undo.run(
      () => _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.mediaAttachments,
        json,
      ),
    );
    await refresh();
  }

  /// Задача помечена как медиа-галерея (код 23): '1' — да, null — нет.
  /// Папка галереи задаётся кодом 21 (externalFolder) — отдельно не
  /// дублируем, одно место правды.
  bool isGalleryOf(int noteId) {
    final row = _rowById(noteId);
    return row == null ? false : isGalleryTask(row.attrs);
  }

  /// Включить/выключить режим медиа-галереи (код 23).
  /// Уже в нужном состоянии — не действие.
  Future<void> setMediaGallery(int noteId, bool enabled) async {
    final row = _rowById(noteId);
    if (row == null) return;
    final current = isGalleryTask(row.attrs);
    if (current == enabled) return;
    await _undo.run(
      () => _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.mediaGallery,
        enabled ? '1' : null,
      ),
    );
    await refresh();
  }

  // ── Файловый менеджер: пути панелей (коды 26/27) ──────────────────────
  //
  // Каждая панель менеджера помнит «где стоит» — вплоть до файла, на
  // котором остановился пользователь. Значение — «алиас/путь/файл»
  // или «алиас/путь» (файл опционален). Пустая строка/мусор — панель
  // стартует со значения кода 21 (стартовая папка задачи).
  //
  // Хранение — атрибуты задачи, потому что панель привязана к задаче:
  // открыл менеджер из задачи A — увидел её панели; из задачи B — её.
  // Запись — через undo (как любое действие пользователя): Ctrl+Z
  // вернёт предыдущее положение панели.

  /// Сторона панели. Определено здесь (а не в UI), чтобы AppState не
  /// импортировал UI-слой: FileManagerScreen использует этот же enum.
  /// Сторона — логическая: left/right. Значения 0 и 1 совпадают с
  /// порядком в PageView, но это деталь UI, а не модели.
  int _panelAttrCode(int side) =>
      side == 0 ? FieldCodes.filePanelLeft : FieldCodes.filePanelRight;

  /// Сохранённый путь панели [side] (0 — левая, 1 — правая) для задачи
  /// [noteId]. null — не сохранён (панель стартует со значения кода 21).
  String? filePanelPathOf(int noteId, int side) {
    final row = _rowById(noteId);
    if (row == null) return null;
    final raw = row.attrs[_panelAttrCode(side)];
    if (raw == null || raw.trim().isEmpty) return null;
    return raw;
  }

  /// Запомнить путь панели [side] для задачи [noteId]. [path] — строка
  /// «алиас/путь[/файл]», может быть пустой (тогда строка атрибута
  /// удаляется — «панель не двигалась»). Нормализуем через
  /// normalizeExternalFolder: пробелы, «\», пустые сегменты — долой;
  /// «..» — запрещено (возврат null → строка удаляется).
  ///
  /// Не действие (значение не изменилось) — ни записи, ни undo.
  Future<void> setFilePanelPath(
    int noteId,
    int side,
    String? path,
  ) async {
    final row = _rowById(noteId);
    if (row == null) return;
    final code = _panelAttrCode(side);
    final before = row.attrs[code];
    final normalized = (path == null || path.trim().isEmpty)
        ? null
        : normalizeExternalFolder(path);
    if ((before ?? '') == (normalized ?? '')) return; // не действие
    await _undo.run(
      () => _repo.applyNoteAttr(row.note.uuid, code, normalized),
    );
    await refresh();
  }

  // ── Закреплённые файлы задачи (тот же код 24) ──────────────────────────
  //
  // «Закреплено» — файлы, помеченные скрепкой в файловом менеджере и
  // галереях. Тот же JSON-формат, что у «Медиа» (alias + relPath): формат
  // и код не меняются — миграция не нужна. Закреплённые файлы дают
  // превью строки списка (код 24 читается media_thumb_source).

  /// Снимок «Закреплено» задачи. Тот же список, что mediaAttachmentsOf —
  /// просто читается через понятное имя в контексте менеджера.
  List<MediaAttachment> favoriteFilesOf(int noteId) =>
      mediaAttachmentsOf(noteId);

  /// Переключить файл в «Закреплено»: был — убрать, не было — добавить.
  /// Одна транзакция, один Ctrl+Z. Список не изменился — не действие
  /// (setMediaAttachments уже так делает).
  Future<void> toggleFavoriteFile(
    int noteId,
    MediaAttachment item,
  ) async {
    final current = favoriteFilesOf(noteId);
    final next = current.contains(item)
        ? [for (final a in current) if (a != item) a]
        : [...current, item];
    await setMediaAttachments(noteId, next);
  }

  // ── Файловый менеджер: якорь «Галерея» у задачи ───────────────────────
  //
  // Кнопка «Якорь» в шапке панели/галереи заменяет прежний переключатель
  // вида: одно действие пользователя пишет и тип задачи (код 23), и папку
  // галереи (код 21 — папка, где нажали якорь). Снятие якоря стирает
  // только код 23: папка задачи остаётся, менеджер продолжает с неё.
  // Не изменилось — не действие (как setMediaGallery).

  /// Поставить/снять признак «Галерея» у задачи. [folder] — папка
  /// (код 21), которую увидит галерея; пишется только при установке.
  Future<void> setGalleryView(
    int noteId, {
    required bool on,
    String? folder,
  }) async {
    final row = _rowById(noteId);
    if (row == null) return;
    final wasGallery = isGalleryTask(row.attrs);
    if (on) {
      final wantFolder = normalizeExternalFolder(folder);
      final beforeFolder = row.attrs[FieldCodes.externalFolder];
      if (wasGallery && (wantFolder ?? '') == (beforeFolder ?? '')) return;
      await _undo.run(() async {
        await _repo.applyNoteAttr(
          row.note.uuid,
          FieldCodes.externalFolder,
          wantFolder,
        );
        await _repo.applyNoteAttr(row.note.uuid, FieldCodes.mediaGallery, '1');
      });
    } else {
      if (!wasGallery) return;
      await _undo.run(
        () => _repo.applyNoteAttr(row.note.uuid, FieldCodes.mediaGallery, null),
      );
    }
    await refresh();
  }

  /// Скрыть секцию «Папка»: стирает код 21 и код 23 одной группой —
  /// одно действие пользователя, один Ctrl+Z. Заодно стираются пути
  /// панелей (26/27): без папки они не нужны, а редактор по ним больше
  /// не должен считать задачу папкой (баг «признак возвращается»).
  /// Стирать нечего — не действие.
  Future<void> clearFiles(int noteId) async {
    final row = _rowById(noteId);
    if (row == null) return;
    final hadFolder = row.attrs[FieldCodes.externalFolder] != null;
    final hadGallery = isGalleryTask(row.attrs);
    final hadPanels = row.attrs[FieldCodes.filePanelLeft] != null ||
        row.attrs[FieldCodes.filePanelRight] != null;
    if (!hadFolder && !hadGallery && !hadPanels) return;
    await _undo.run(() async {
      await _repo.applyNoteAttr(row.note.uuid, FieldCodes.externalFolder, null);
      await _repo.applyNoteAttr(row.note.uuid, FieldCodes.mediaGallery, null);
      await _repo.applyNoteAttr(row.note.uuid, FieldCodes.filePanelLeft, null);
      await _repo.applyNoteAttr(row.note.uuid, FieldCodes.filePanelRight, null);
    });
    await refresh();
  }

  /// Сравнение двух списков вложений по порядку.
  static bool _attachmentsEqual(
    List<MediaAttachment> a,
    List<MediaAttachment> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Снимок рисунков строк ДО отмены/повтора: id заметки →
  /// (uuid, сцена). После операции сравним — чей рисунок тронуло.
  Map<int, (Uint8List, String?)> _drawingSnapshot() {
    return {
      for (final r in state.rows)
        r.note.id: (r.note.uuid, r.attrs[FieldCodes.drawing]),
    };
  }

  /// Отмена/повтор меняют сцену рисунка, а превьюшка (PNG-кэш) —
  /// производное: журнал её не хранит, при сохранении она была
  /// перезаписана новой. Откатили сцену — в кэше висит PNG от ДРУГОЙ
  /// версии: стираем (устаревшая превьюшка хуже отсутствующей, как
  /// в setDrawing). Стираем по любому изменению через отмену/повтор:
  /// сцена изменилась, заметка исчезла (создание отменено) или
  /// появилась (восстановлена — перестраховка). Восстановится
  /// превьюшка выходом с холста (а после шага B2 — и сама).
  /// Прочие поля (заголовок, срок и т.п.) превьюшек не трогают.
  Future<void> _invalidateStaleDrawingPreviews(
    Map<int, (Uint8List, String?)> before,
  ) async {
    final after = _drawingSnapshot();
    final stale = <Uint8List>[];
    for (final e in before.entries) {
      final fresh = after[e.key];
      if (fresh == null || fresh.$2 != e.value.$2) {
        stale.add(e.value.$1);
      }
    }
    for (final e in after.entries) {
      if (!before.containsKey(e.key)) stale.add(e.value.$1);
    }
    if (stale.isEmpty) return;
    final store = ref.read(drawingPreviewStoreProvider);
    for (final uuid in stale) {
      await store.removePreview(uuid);
    }
  }

  /// Полная правка из редактора: заголовок и текст одной операцией.
  Future<void> updateNoteFull(
    int noteId, {
    required String title,
    required String content,
  }) async {
    final row = _rowById(noteId);
    if (row == null) return;
    await _undo.run(
      () => _repo.updateNote(row.note.uuid, title: title, content: content),
    );
    await refresh();
  }

  // ── Повторение ──────────────────────────────────────────────────────────

  /// Сохранить СПИСОК повторов задачи. Пустой список — повторов нет:
  /// строка параметра убирается (как value == null у applyNoteAttr).
  ///
  /// Перенастройка правила = новая серия: счётчик выполненных циклов
  /// («после N раз») сбрасывается в ноль. Иначе выполненные ранее 6
  /// раз навсегда забили бы новое «всего 5 раз». Рост счётчика при
  /// выполнении цикла идёт мимо этого метода (напрямую в базу) —
  /// поэтому сброс происходит только при явной перенастройке здесь.
  Future<void> setRecurrences(int noteId, List<RecurrenceRule> rules) async {
    final row = _rowById(noteId);
    if (row == null) return;
    final fresh = [for (final r in rules) r.withDoneCount(0)];
    final json = fresh.isEmpty ? null : rulesToJson(fresh);
    await _undo.run(
      () => _repo.applyNoteAttr(row.note.uuid, FieldCodes.recurrenceRule, json),
    );
    await refresh();
  }

  // ── Привычки ────────────────────────────────────────────────────────────

  /// Конфиг привычки задачи (или null — обычная задача).
  HabitConfig? habitOf(int noteId) {
    final row = _rowById(noteId);
    final raw = row?.attrs[FieldCodes.habitConfig];
    if (raw == null) return null;
    return habitConfigFromJson(raw);
  }

  /// Сохранить/убрать конфиг привычки (null — убрать). Взаимоисключимо
  /// со сроком и повторами (согласовано): при включении привычки они
  /// стираются, при включении их — привычка стирается. «Стирание» —
  /// только строка параметра; включение обратно начинается с нуля.
  Future<void> setHabit(int noteId, HabitConfig? config) async {
    final row = _rowById(noteId);
    if (row == null) return;
    await _undo.run(() async {
      await _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.habitConfig,
        config == null ? null : habitConfigToJson(config),
      );
      if (config != null) {
        // Привычка несовместима со сроком и повторами. С папкой —
        // совместима (согласовано 2026-11-20): в строке списка
        // рисуется кольцо привычки (приоритет), папка живёт в attrs.
        await _repo.applyNoteAttr(row.note.uuid, FieldCodes.deadline, null);
        await _repo.applyNoteAttr(
          row.note.uuid,
          FieldCodes.recurrenceRule,
          null,
        );
      } else {
        // Обычная задача: конфиг привычки ушёл — больше нечего чистить.
      }
    });
    await refresh();
  }

  /// Отметка привычки за дату (value 1/2 или numeric ×1000; null —
  /// удалить отметку). Через журнал — отменяется.
  Future<void> setCompletion(int noteId, DateTime date, int? value) async {
    final row = _rowById(noteId);
    if (row == null) return;
    await _undo.run(() => _repo.setCompletion(row.note.uuid, date, value));
    await refresh();
  }

  /// Отметки истории задачи (для кольца и мини-истории).
  Future<List<HabitMark>> habitMarks(int noteId) => _repo.habitMarksOf(noteId);

  /// Повторы задачи (разобранные). Битый JSON честно даёт пустой
  /// список — экран не ломается.
  List<RecurrenceRule> recurrencesOf(int noteId) {
    final row = _rowById(noteId);
    final raw = row?.attrs[FieldCodes.recurrenceRule];
    if (raw == null) return const [];
    return rulesFromJson(raw);
  }

  /// Чекбокс у повторяющейся задачи (согласовано):
  /// • тап по невыполненной = «цикл выполнен»: родитель и ВСЯ ЕГО
  ///   ВЕТКА переходят в новый цикл — галочки сняты; срок родителя =
  ///   следующий повтор; у детей с календарными правилами срок =
  ///   ближайшая дата ПОСЛЕ нового срока родителя (нет — не трогаем);
  ///   следующей даты у родителя нет — галочка ОСТАЁТСЯ выполненной
  ///   (последняя задача выполнена), ветка не трогается;
  /// • тап по выполненной — просто снять галочку, дату не трогать;
  /// • без правил — обычное переключение.
  ///
  /// ВЕСЬ тап — одна группа записей дневника: один Ctrl+Z отменяет
  /// каскад целиком. Момент выполнения остаётся в дневнике — история
  /// циклов (задел под привычки).
  Future<void> toggleDoneWithRecurrence(int noteId) async {
    final row = _rowById(noteId);
    if (row == null) return;
    final calendarRules = recurrencesOf(noteId)
        .where((r) => r.isCalendar)
        .toList();

    if (calendarRules.isEmpty) {
      await _undo.run(() => _repo.toggleDone(row.note.uuid));
      await refresh();
      return;
    }

    await _undo.run(() async {
      // 1. Цикл выполнен (момент — в дневнике).
      await _repo.toggleDone(row.note.uuid);
      final fresh = await _repo.findByUuid(row.note.uuid);
      if (fresh == null || fresh.doneAt == null) {
        return; // сняли галочку — ничего не пересчитываем
      }

      // 2. Счётчик циклов у каждого правила +1 (для «после N раз»).
      final bumped = [
        for (final r in calendarRules) r.withDoneCount(r.doneCount + 1),
      ];
      await _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.recurrenceRule,
        rulesToJson(bumped),
      );

      // 3. Следующий повтор родителя (правила уже с новым счётчиком).
      //    Отсчёт — от ТЕКУЩЕЙ даты срока: выполнен именно этот цикл,
      //    следующий — после его даты. Досрочное выполнение тоже
      //    сдвигает цикл вперёд. Срока нет — отсчёт от сегодня.
      final dlRaw = row.attrs[FieldCodes.deadline];
      final currentDl = dlRaw == null ? null : DateTime.tryParse(dlRaw);
      final next = nextAfterAll(bumped, currentDl ?? DateTime.now());
      if (next == null) return; // правило исчерпано: остаётся выполненной
      await _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.deadline,
        next.toIso8601String(),
      );

      // 4. Ветка в новый цикл.
      await _resetSubtreeForNewCycle(row.note.uuid, from: next);

      // 5. Новый цикл: родитель снова не выполнен.
      await _repo.toggleDone(row.note.uuid);
    });
    await refresh();
  }

  /// Новый цикл родителя — для всей ветки (вариант А): галочки сняты;
  /// у детей с календарными правилами срок = ближайшая дата ПОСЛЕ
  /// нового срока родителя (гарантированно не раньше его); даты нет —
  /// срок не трогается; правил нет — только галочка.
  Future<void> _resetSubtreeForNewCycle(
    Uint8List rootUuid, {
    required DateTime from,
  }) async {
    final kids = await _repo.subtreeOf(rootUuid);
    for (final k in kids) {
      if (k.doneAt != null) {
        await _repo.setDone(k.uuid, done: false);
      }
      final raw = (await _repo.attrsOf(k.id))[FieldCodes.recurrenceRule];
      if (raw == null) continue;
      final rules = rulesFromJson(raw).where((r) => r.isCalendar).toList();
      if (rules.isEmpty) continue;
      final next = nextAfterAll(rules, from);
      if (next == null) continue;
      await _repo.applyNoteAttr(
        k.uuid,
        FieldCodes.deadline,
        next.toIso8601String(),
      );
    }
  }

  /// Трёхпозиция вида у задачи (редактор): true/false/null.
  Future<void> setViewOverride(int noteId, int fieldCode, bool? value) async {
    final row = _rowById(noteId);
    if (row == null) return;
    await _undo.run(
      () => _repo.applyNoteAttr(
        row.note.uuid,
        fieldCode,
        value == null ? null : (value ? viewOn : viewOff),
      ),
    );
    await refresh();
  }

  // ── Календарь задачи ────────────────────────────────────────────────────

  /// Настройки календаря задачи. null — параметра нет (календарь не
  /// включали). Мусор в JSON читается как null — строка не ломается.
  TaskCalendarSettings? taskCalendarOf(int noteId) {
    final row = _rowById(noteId);
    return taskCalendarFromJson(row?.attrs[FieldCodes.calendar]);
  }

  /// Сохранить настройки календаря задачи. Один параметр (код 29) —
  /// одно действие пользователя: один Ctrl+Z возвращает прежние
  /// настройки целиком (признак включения, режим, back/forward, состав
  /// и порядок слоёв). Сами слои правятся в настройках программы и через
  /// отмену задачи НЕ откатываются.
  Future<void> setTaskCalendar(
    int noteId,
    TaskCalendarSettings settings,
  ) async {
    final row = _rowById(noteId);
    if (row == null) return;
    await _undo.run(
      () => _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.calendar,
        taskCalendarToJson(settings),
      ),
    );
    await refresh();
  }

  // ── Секундомер / таймер задачи ──────────────────────────────────────────

  /// Настройки таймера задачи. null — параметра нет (свойство не
  /// включали). Мусор в JSON читается как null — строка не ломается.
  TaskTimerSettings? taskTimerOf(int noteId) {
    final row = _rowById(noteId);
    return taskTimerFromJson(row?.attrs[FieldCodes.timer]);
  }

  /// Сохранить настройки таймера задачи (код 30): включённость, режим,
  /// целевое значение. Один параметр — одно действие пользователя: один
  /// Ctrl+Z возвращает прежние настройки целиком. Живой отсчёт —
  /// сеансовое состояние (state/task_timers.dart) и в отмену не входит.
  Future<void> setTaskTimer(int noteId, TaskTimerSettings settings) async {
    final row = _rowById(noteId);
    if (row == null) return;
    await _undo.run(
      () => _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.timer,
        taskTimerToJson(settings),
      ),
    );
    await refresh();
  }

  // ── Действие по умолчанию ───────────────────────────────────────────────

  /// «Действие по умолчанию» задачи (код 36): что делает кнопка быстрого
  /// действия в нижней панели главного экрана. none — строки нет.
  TaskDefaultAction defaultActionOf(int noteId) {
    final row = _rowById(noteId);
    return taskDefaultActionFromValue(row?.attrs[FieldCodes.defaultAction]);
  }

  /// Сохранить «Действие по умолчанию» задачи. none — «ничего»: строки в
  /// базе не остаётся. Одно действие пользователя — один Ctrl+Z.
  Future<void> setDefaultAction(int noteId, TaskDefaultAction action) async {
    final row = _rowById(noteId);
    if (row == null) return;
    await _undo.run(
      () => _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.defaultAction,
        taskDefaultActionToValue(action),
      ),
    );
    await refresh();
  }

  // ── Действия ────────────────────────────────────────────────────────────

  /// FAB «+»: без выделения — в конец корня; при выделении — по
  /// настройке newNotePlacement ('below' — ниже выделенной, 'inside' —
  /// внутрь неё). Новая задача сразу выделяется и входит в правку.
  Future<void> createNote() async {
    await commitEditing(); // если шла правка — сначала завершить её
    final sel = _rowById(state.selectedId ?? -1);

    Note created;
    if (sel == null) {
      created = await _undo.run(() => _repo.createNote());
    } else if (newNotePlacement == 'inside') {
      created = await _undo.run(() => _repo.createNote(parentId: sel.note.id));
    } else {
      final siblings = await _repo.childrenOf(sel.note.parentId);
      final index = siblings.indexWhere((n) => n.id == sel.note.id);
      created = await _undo.run(
        () =>
            _repo.createNote(parentId: sel.note.parentId, position: index + 1),
      );
    }

    await refresh();
    _draft = '';
    // Новая задача выделяется и входит в правку — выделение книги
    // гаснет (взаимоисключительность).
    state = state.copyWith(
      selectedId: created.id,
      editingId: created.id,
      clearSelectedBook: true,
    );
  }

  /// «Добавить как ребёнка»: новая задача внутри выделенной — последним
  /// ребёнком. Вызывается только при живом выделении (кнопка внизу
  /// главного экрана видна только тогда). Ничего не выделено —
  /// не действие.
  Future<void> createChildNote() async {
    await commitEditing();
    final sel = _rowById(state.selectedId ?? -1);
    if (sel == null) return;

    final created = await _undo.run(
      () => _repo.createNote(parentId: sel.note.id),
    );

    await refresh();
    _draft = '';
    state = state.copyWith(
      selectedId: created.id,
      editingId: created.id,
      clearSelectedBook: true,
    );
  }

  /// Создать пакет задач из списка заголовков (порядок — как в списке:
  /// первая строка = первая задача). Все задачи — одна группа undo:
  /// один Ctrl+Z отменяет весь пакет.
  ///
  /// Куда вставать — ОДИН из двух вариантов:
  ///   • [parentId] + [position] — явное место среди детей;
  ///   • [afterTaskId] — сразу после указанной задачи (parentId и
  ///     position вычисляются репозиторием по фактическим братьям
  ///     в базе — этот путь надёжнее для «ниже задачи»).
  ///
  /// После создания первая задача ВЫДЕЛЯЕТСЯ (без автоправки): список
  /// из диалога можно продолжать вводить, фокус не выдёргиваем.
  /// Пустой список — не действие.
  Future<void> createNoteBatch({
    required List<String> titles,
    int? parentId,
    int? position,
    int? afterTaskId,
  }) async {
    await commitEditing();
    if (titles.isEmpty) return;

    final created = await _undo.run(
      () => _repo.createNotes(
        titles: titles,
        parentId: parentId,
        position: position,
        afterTaskId: afterTaskId,
      ),
    );

    await refresh();
    _draft = '';
    if (created.isEmpty) return;
    state = state.copyWith(
      selectedId: created.first.id,
      clearSelectedBook: true,
      clearEditing: true,
    );
  }

  // ── Куда добавлять пакет задач (память между сессиями) ──────────────
  //
  // Ключ в settings: `batchCreate.location` — JSON {mode, anchorUuid}.
  // Якорь храним по uuid, а не id: id пересоздаются при переносе базы.
  // Если uuid не найден среди живых строк (задачу удалили) — отдаём
  // «В корень», как договорились: такого узла уже нет, значит пусто.

  static const String _batchLocationKey = 'batchCreate.location';

  /// Прочитать сохранённый «куда добавлять». null — ничего не сохранено.
  Future<CreateLocation?> loadBatchCreateLocation() async {
    final raw = await _readSetting(_batchLocationKey);
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final modeStr = m['mode'] as String?;
      final anchorUuid = m['anchorUuid'] as String?;
      final mode = switch (modeStr) {
        'asChild' => CreateMode.asChild,
        'below' => CreateMode.below,
        _ => CreateMode.root,
      };
      // Ищем задачу по uuid среди текущих строк.
      UiTask? anchorTask;
      if (anchorUuid != null) {
        for (final r in state.rows) {
          if (bytesToUuid(r.note.uuid) == anchorUuid) {
            anchorTask = r;
            break;
          }
        }
      }
      // Якорь был, но задачи больше нет — «В корень».
      if (anchorUuid != null && anchorTask == null) {
        return CreateLocation.root;
      }
      // Без якоря — только «В корень».
      if (mode == CreateMode.root || anchorTask == null) {
        return CreateLocation.root;
      }
      final label = mode == CreateMode.below
          ? 'Ниже «${shortTaskTitle(anchorTask.note.title)}»'
          : 'Детьми «${shortTaskTitle(anchorTask.note.title)}»';
      return CreateLocation(
        mode: mode,
        anchorTaskId: anchorTask.note.id,
        label: label,
      );
    } catch (_) {
      return null; // битый JSON — как «не сохранено»
    }
  }

  /// Сохранить «куда добавлять». Режим «В корень» тоже сохраняется —
  /// чтобы выбор не слетал на «Детьми» после перезапуска, если
  /// пользователь сознательно выбрал корень.
  Future<void> saveBatchCreateLocation(CreateLocation location) async {
    String? anchorUuid;
    if (location.anchorTaskId != null) {
      final row = _rowById(location.anchorTaskId!);
      if (row != null) anchorUuid = bytesToUuid(row.note.uuid);
    }
    await _writeSetting(
      _batchLocationKey,
      jsonEncode({'mode': location.mode.name, 'anchorUuid': anchorUuid}),
    );
  }

  Future<void> toggleDone(int id) async {
    final row = _rowById(id);
    if (row == null) return;
    await _undo.run(() => _repo.toggleDone(row.note.uuid));
    await refresh();
  }

  /// Пробел в списке: «нажать на галочку» у ВЫДЕЛЕННОЙ строки.
  ///
  /// Что такое «галочка» зависит от задачи:
  ///   • обычная задача с видимым чекбоксом (RowView.checkbox == true)
  ///     → toggleDoneWithRecurrence: одна группа записей дневника,
  ///     для повторяющихся — каскад по ветке (как тап по чекбоксу);
  ///   • привычка (attrs[habitConfig] != null) — бездействуем: у
  ///     привычки вместо чекбокса кольцо, тапа по нему нет (согласовано
  ///     2026-11-18). Отметки — тап по ячейкам мини-истории;
  ///   • чекбокс скрыт настройкой (RowView.checkbox == false) —
  ///     бездействуем: раз галочки не видно, команда «нажать её» не
  ///     имеет смысла (согласовано 2026-11-18).
  ///
  /// Вне выделения (selectedId == null, выделена книга) — false.
  /// Привычка важнее checkbox: у неё rowView.checkbox может быть true,
  /// но кольцо — это не чекбокс.
  ///
  /// Возвращает true, если галочка переключилась; false — не действие
  /// (нет выделения / привычка / чекбокс скрыт / строка исчезла).
  Future<bool> toggleSelectedDone() async {
    final id = state.selectedId;
    if (id == null) return false;
    final row = _rowById(id);
    if (row == null) return false;
    // Привычка — не чекбокс. Порядок проверок важен: у привычки
    // rowView.checkbox может быть true (вид не знает про привычку).
    // Папка/галерея чекбокс не блокируют (согласовано 2026-11-20):
    // кольцо привычки — приоритет в строке, папка сосуществует.
    if (row.attrs.containsKey(FieldCodes.habitConfig)) return false;
    // Чекбокс скрыт настройкой — «нажать» нечего.
    if (!row.rowView.checkbox) return false;
    await toggleDoneWithRecurrence(id);
    return true;
  }

  /// Перенос: положить задачу к [parentId] на позицию [position].
  Future<void> moveTo(int id, int? parentId, int position) async {
    final row = _rowById(id);
    if (row == null) return;

    if (parentId == row.note.parentId) {
      // «То же место» — не действие. Единый язык позиций: индекс среди
      // братьев БЕЗ тащимой.
      final siblings = (await _repo.childrenOf(parentId))
          .where((n) => n.id != id)
          .toList();
      var currentPos = 0;
      for (final s in siblings) {
        if (s.sortKey.compareTo(row.note.sortKey) < 0) currentPos++;
      }
      final target = position.clamp(0, siblings.length);
      if (target == currentPos) return;
    }

    await _undo.run(
      () => _repo.moveNote(
        row.note.uuid,
        newParentId: parentId,
        position: position,
      ),
    );
    await refresh();
  }

  /// Свернуть/развернуть папку (параметр задачи, с отменой).
  Future<void> collapseToggle(int id) async {
    final row = _rowById(id);
    if (row == null) return;
    final collapsedNow = row.attrs[FieldCodes.collapsed] == '1';
    await _undo.run(
      () => _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.collapsed,
        collapsedNow ? null : '1',
      ),
    );
    await refresh();
  }

  /// Глаз «дальние» в строке списка: переключить правило (код 19,
  /// '1'/'0'), число дней не трогаем. Список пересобирается — задача
  /// с дальним сроком скрывается/показывается сразу. Один Ctrl+Z.
  Future<void> toggleHideLater(int id) async {
    final row = _rowById(id);
    if (row == null) return;
    final onNow = row.attrs[FieldCodes.hideLaterOn] == '1';
    await _undo.run(
      () => _repo.applyNoteAttr(
        row.note.uuid,
        FieldCodes.hideLaterOn,
        onNow ? '0' : '1',
      ),
    );
    await refresh();
  }

  /// Удалить выделенную задачу. После удаления выделение встаёт на
  /// преемника по видимым строкам (согласовано): видимый брат снизу →
  /// видимый брат сверху → родитель → никуда. Обе дороги удаления
  /// (иконка «Удалить задачу» и клавиша Delete) идут сюда, поэтому
  /// правило одно для обеих.
  Future<void> deleteSelected() async {
    final row = _rowById(state.selectedId ?? -1);
    if (row == null) return;
    // Преемника ищем ДО удаления: после refresh() удалённой строки в
    // state.rows нет, и «брата снизу» по ней уже не найти.
    final nextId = _successorAfterDelete(row);
    await _undo.run(() => _repo.deleteNote(row.note.uuid));
    state = state.copyWith(clearSelected: true, clearEditing: true);
    await refresh();
    // Ставим выделение на преемника — если он ещё в списке. После
    // удаления он должен быть (его не трогали), но проверка дешёвая
    // и честная: пропал — оставляем выделение снятым.
    if (nextId != null && _rowById(nextId) != null) {
      state = state.copyWith(selectedId: nextId);
    }
  }

  /// Преемник выделения после удаления [row] — по ВИДИМЫМ строкам
  /// (плоский список DFS после filterVisible):
  ///  1) видимый брат снизу — ближайший следующий в state.rows с тем
  ///     же parentId (между сиблингами идут потомки предыдущих —
  ///     поэтому фильтр по parentId, а не «следующая строка»);
  ///  2) видимый брат сверху — ближайший предыдущий с тем же parentId;
  ///  3) родитель — если row в корне, родителя нет;
  ///  4) никого — null.
  ///
  /// Возвращает id преемника (или null). Живость преемника после
  /// удаления проверяет вызывающий: здесь только поиск по снимку.
  int? _successorAfterDelete(UiTask row) {
    final parentId = row.note.parentId;
    final idx = state.rows.indexWhere((r) => r.note.id == row.note.id);
    if (idx < 0) return null; // выделенного нет в снимке — как «некуда»
    // 1. Брат снизу.
    for (var i = idx + 1; i < state.rows.length; i++) {
      final r = state.rows[i];
      if (r.note.parentId == parentId) return r.note.id;
    }
    // 2. Брат сверху.
    for (var i = idx - 1; i >= 0; i--) {
      final r = state.rows[i];
      if (r.note.parentId == parentId) return r.note.id;
    }
    // 3. Родитель.
    if (parentId != null) return parentId;
    // 4. Никого.
    return null;
  }

  // ── Перетаскивание v6: строка под курсором, глубина по колонке ──────────

  int? _draggedId;
  int _draggedSpan = 1;
  double _grabDx = 0; // X взятия — от него считается горизонтальный сдвиг
  int _baseDepth = 0; // глубина тащимой при взятии
  DropPlan? _lastValid;

  // Входные данные последнего расчёта позиции (превью). drop своего
  // расчёта не делает — он берёт последний показанный план, а эти
  // значения повторяет, чтобы строка «drop» сравнивалась с «preview»
  // построчно по одним и тем же полям.
  double _lastDragDy = 0;
  double _lastDragDx = 0;
  bool _lastDragOverSelf = false;
  bool _lastDragLowerHalf = false; // сторона прицела: нижняя половина
  int _lastDragAnchor = -1;

  /// Строка «куда метим» для категории «перетаскивание»: у preview и
  /// drop один и тот же набор полей. Собирать только замыканием
  /// traceCategory (при выключенной категории строка не строится).
  String _dragPosLine({
    required double dy,
    required double dx,
    required bool overSelf,
    required bool lowerHalf,
    required int anchor,
    required List<UiTask> rest,
    required DropPlan plan,
  }) {
    final depth =
        plan.draggedIndex >= 0 ? plan.rows[plan.draggedIndex].depth : -1;
    // Видимая позиция — только для сверки в логе: position считает по
    // ВСЕМ живым братьям (как база), visPos — по строкам превью. При
    // скрытых братьях значения расходятся, и место в базе должно
    // совпасть с местом на экране, а не с visPos.
    var visPos = 0;
    for (var i = 0; i < plan.draggedIndex; i++) {
      final r = plan.rows[i];
      if (r.depth == depth && r.note.parentId == plan.parentId) visPos++;
    }
    final rows = [for (final r in rest) '${r.note.id}:${r.depth}'].join(' ');
    return 'dy=${dy.toStringAsFixed(1)} dx=${dx.toStringAsFixed(1)} '
        'overSelf=$overSelf lower=$lowerHalf anchor=$anchor rest=[$rows] '
        'insertAt=${plan.draggedIndex} parent=${plan.parentId ?? '-'} '
        'position=${plan.position} visPos=$visPos depth=$depth '
        'into=${plan.into}';
  }

  void startDrag(int draggedIndex, double dx) {
    if (state.dragPlan != null) return;
    if (draggedIndex < 0 || draggedIndex >= state.rows.length) return;
    final dragged = state.rows[draggedIndex];
    _draggedId = dragged.note.id;
    _grabDx = dx; // точка взятия по горизонтали
    _baseDepth = dragged.depth; // глубина при взятии
    _draggedSpan = 1;
    for (var i = draggedIndex + 1; i < state.rows.length; i++) {
      if (state.rows[i].depth > dragged.depth) {
        _draggedSpan++;
      } else {
        break;
      }
    }
    _lastDragDy = 0;
    _lastDragDx = 0;
    _lastDragOverSelf = false;
    _lastDragLowerHalf = false;
    _lastDragAnchor = -1;

    traceCategory(
      TraceCategory.drag,
      'start',
      () => 'id=${dragged.note.id} title="${dragged.note.title}" '
          'idx=$draggedIndex depth=${dragged.depth} span=$_draggedSpan '
          'x=${dx.toStringAsFixed(1)}',
    );

    // Стартовый план: тащимая на исходном месте, дети скрыты («+N»).
    final rest = <UiTask>[...state.rows]
      ..removeRange(draggedIndex, draggedIndex + _draggedSpan);
    // Стартовая позиция — среди ВСЕХ живых братьев (как и любая другая:
    // единая логика в drop_planner): ранг задачи в общем порядке = число
    // братьев перед ней, а в списке без неё это и есть индекс вставки.
    final pos = _order.positionOf(dragged.note.id);
    _lastValid = DropPlan(
      rows: [...rest]..insert(draggedIndex, dragged),
      draggedIndex: draggedIndex,
      parentId: dragged.note.parentId,
      position: pos,
      subtreeRows: _draggedSpan,
      into: false,
    );
    state = state.copyWith(dragPlan: _lastValid);
  }

  void updateDrag(double dy, double dx, List<Rect> rects) {
    if (_draggedId == null) return;
    _applyPlan(dy, dx, rects);
  }

  void _applyPlan(double dy, double dx, List<Rect> rects) {
    final plan = state.dragPlan;
    if (plan == null) return;
    // Прямоугольники — с живого превью: ждём кадр, когда совпадут.
    if (rects.length != plan.rows.length) {
      traceCategory(
        TraceCategory.drag,
        'skip',
        () => 'rects=${rects.length} rows=${plan.rows.length} '
            'dy=${dy.toStringAsFixed(1)} dx=${dx.toStringAsFixed(1)}',
      );
      return;
    }
    final di = plan.draggedIndex;
    if (di < 0 || di >= rects.length) return;

    // Курсор над самой тащимой строкой превью — «своя строка»:
    // план пересчитывается с слотом = ТЕКУЩАЯ позиция тащимы (см.
    // ниже). Такой пересчёт при том же курсоре даёт тот же план —
    // мельтешение невозможно.
    final self = rects[di];
    final overSelf = dy >= self.top && dy < self.bottom;

    // Прицел: первая строка превью, чей низ ниже курсора; ниже всех —
    // «в конец списка».
    var anchorPreview = -1;
    for (var i = 0; i < rects.length; i++) {
      if (dy < rects[i].bottom) {
        anchorPreview = i;
        break;
      }
    }

    // Сторона прицела: нижняя половина строки → вставка ПОСЛЕ её ветки,
    // верхняя → ПЕРЕД ней. Именно половины делают достижимым любой
    // промежуток между соседями (исходный — верхняя половина следующей
    // строки), а не только «перед» или «после ветки» целиком.
    final bool lowerHalf;
    if (overSelf) {
      lowerHalf = false; // своя строка — сторона не участвует
    } else if (anchorPreview < 0) {
      lowerHalf = true; // ниже всех — после последней строки
    } else {
      lowerHalf = dy >= rects[anchorPreview].center.dy;
    }

    // rest — план без тащимой строки (в превью она одна, дети скрыты).
    final rest = <UiTask>[...plan.rows]..removeAt(di);
    final dragged = plan.rows[di];

    final delta = dx - _grabDx; // сдвиг от точки взятия

    final DropPlan candidate;
    if (overSelf) {
      // «Своя строка»: слот — ТЕКУЩАЯ позиция тащимы в плане (она
      // уже здесь, привезена планом), глубина — от глубины взятия
      // по сдвигу (ступени работают). Привезли — она под курсором;
      // пересчитали — она снова в той же точке. Цикла нет.
      candidate = planDrop(
        rest: rest,
        dragged: dragged,
        anchorIndex: di.clamp(0, rest.length),
        ownRow: true,
        anchorLowerHalf: lowerHalf,
        delta: delta,
        grabDepth: _baseDepth,
        indent: AppAppearance.indentPerDepth,
        draggedSpan: _draggedSpan,
        order: _order,
      );
    } else if (anchorPreview < 0) {
      candidate = planDrop(
        rest: rest,
        dragged: dragged,
        anchorIndex: rest.isEmpty ? 0 : rest.length - 1,
        ownRow: false,
        anchorLowerHalf: lowerHalf, // конец списка
        delta: delta,
        grabDepth: _baseDepth,
        indent: AppAppearance.indentPerDepth,
        draggedSpan: _draggedSpan,
        order: _order,
      );
    } else {
      final anchorRest = anchorPreview > di ? anchorPreview - 1 : anchorPreview;
      candidate = planDrop(
        rest: rest,
        dragged: dragged,
        anchorIndex: anchorRest,
        ownRow: false,
        // Сторона — по курсору в половине строки под ним.
        anchorLowerHalf: lowerHalf,
        delta: delta,
        grabDepth: _baseDepth,
        indent: AppAppearance.indentPerDepth,
        draggedSpan: _draggedSpan,
        order: _order,
      );
    }

    if (candidate.draggedIndex >= 0) {
      _lastValid = candidate;
      state = state.copyWith(dragPlan: candidate);
    } else {
      // Запрет (страховка): тащимая остаётся на последнем валидном месте.
      final last = _lastValid;
      if (last != null) state = state.copyWith(dragPlan: last);
    }

    _lastDragDy = dy;
    _lastDragDx = dx;
    _lastDragOverSelf = overSelf;
    _lastDragLowerHalf = lowerHalf;
    _lastDragAnchor = anchorPreview;

    // Строка превью: входные данные курсора, видимые строки в порядке
    // превью, вычисленный план; shown — что реально показано (расходится
    // с insertAt только при отказе кандидата).
    final shown = state.dragPlan;
    if (shown != null) {
      traceCategory(TraceCategory.drag, 'preview', () {
        final line = _dragPosLine(
          dy: dy,
          dx: dx,
          overSelf: overSelf,
          lowerHalf: lowerHalf,
          anchor: anchorPreview,
          rest: rest,
          plan: candidate,
        );
        return '$line shown=${shown.draggedIndex}';
      });
    }
  }

  Future<void> commitDrag() async {
    final plan = state.dragPlan;
    final id = _draggedId;
    final lastDy = _lastDragDy;
    final lastDx = _lastDragDx;
    final lastOverSelf = _lastDragOverSelf;
    final lastLowerHalf = _lastDragLowerHalf;
    final lastAnchor = _lastDragAnchor;
    _draggedId = null;
    _lastValid = null;
    state = state.copyWith(clearDragPlan: true);
    if (plan == null || id == null) return;

    // Цель дропа — последний показанный план (своего расчёта у drop нет):
    // печатаем те же поля, что у preview, из тех же входных данных.
    if (plan.draggedIndex >= 0) {
      final rest = [...plan.rows]..removeAt(plan.draggedIndex);
      traceCategory(
        TraceCategory.drag,
        'drop',
        () => _dragPosLine(
          dy: lastDy,
          dx: lastDx,
          overSelf: lastOverSelf,
          lowerHalf: lastLowerHalf,
          anchor: lastAnchor,
          rest: rest,
          plan: plan,
        ),
      );
    } else {
      traceCategory(
        TraceCategory.drag,
        'drop',
        () => 'insertAt=-1 (применять нечего)',
      );
    }

    var applied = true; // false — репозиторий отклонил (кольцо)
    try {
      await moveTo(id, plan.parentId, plan.position);
    } on ArgumentError {
      // Кольцо: тихий отказ (защита репозитория — последняя линия).
      applied = false;
    }
    traceCategory(TraceCategory.drag, 'commit', () {
      final depth =
          plan.draggedIndex >= 0 ? plan.rows[plan.draggedIndex].depth : -1;
      return 'id=$id parent=${plan.parentId ?? '-'} '
          'position=${plan.position} insertAt=${plan.draggedIndex} '
          'depth=$depth into=${plan.into} applied=$applied';
    });
    await refresh();
  }

  void cancelDrag() {
    final id = _draggedId;
    traceCategory(TraceCategory.drag, 'cancel', () => 'id=${id ?? '-'}');
    _draggedId = null;
    _lastValid = null;
    state = state.copyWith(clearDragPlan: true);
  }

  // ── Отмена/повтор ───────────────────────────────────────────────────────

  Future<void> undo() async {
    if (_draggedId != null) return; // драг в разгаре — отмену игнорим
    final drawingsBefore = _drawingSnapshot();
    await _undo.undo();
    await refresh();
    await _invalidateStaleDrawingPreviews(drawingsBefore);
    // Отмена могла откатить и оценку/название/описание файла (журнал
    // один) — слушатели files_states переспросят себя. bump заодно
    // подхватывает дневник (см. FilesRatingsVersion.bump); после самой
    // отмены новых записей там нет — повтор не стёрт.
    await ref.read(filesRatingsVersionProvider.notifier).bump();
  }

  Future<void> redo() async {
    if (_draggedId != null) return;
    final drawingsBefore = _drawingSnapshot();
    await _undo.redo();
    await refresh();
    await _invalidateStaleDrawingPreviews(drawingsBefore);
    await ref.read(filesRatingsVersionProvider.notifier).bump();
  }

  UiTask? _rowById(int id) {
    for (final r in state.rows) {
      if (r.note.id == id) return r;
    }
    return null;
  }
}
