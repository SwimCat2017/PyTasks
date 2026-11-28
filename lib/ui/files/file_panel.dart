// ─────────────────────────────────────────────────────────────────────────
// file_panel.dart — одна панель файлового менеджера (шаг 2)
//
// Вид: шапка (домой/вверх, путь, «Обновить», якорь) + список строк
// текущего места.
// Корень панели — СПИСОК АЛИАСОВ (как диски в Total Commander):
// алиас не выбран (alias == '') — панель показывает алиасы, тап по
// имени входит в корень алиаса. «Домик» всегда ведёт к списку алиасов;
// «вверх» — на уровень выше (из корня алиаса тоже к списку).
// ШАПКА:
//   • путь — кликабельные сегменты («алиас / папка / …»), тап по любому
//     ведёт в соответствующую папку (FolderPathBar);
//   • слева от папки-«Галереи» задачи — маленький значок якоря;
//   • справа, левее скрепки, — кнопка «Обновить»: перечитать имена файлов
//     папки (хозяин обновляет обе панели);
//   • справа — кнопка «Якорь»: текущую папку сделать «Галереей» или
//     снять признак (решает хозяин, панель только сообщает папку);
//   • активная панель затенена тем же цветом, что выделенный файл, и путь
//     в ней чёрный (иначе серый текст слился бы с подложкой).
// ИМЕНА ФАЙЛОВ ЧИТАЮТСЯ С ДИСКА, А НЕ ИЗ КЭША: вход в папку (тап, «вверх»,
// сегмент пути, а также открытие задачи и восстановление позиции) и
// кнопка «Обновить» перечитывают листинг текущей папки — внешняя
// программа могла всё переименовать.
// Внутри — папки и файлы:
//   • папка — иконка папки + имя; тап = внутрь;
//   • txt   — BookRow (кольцо+название+звёзды); тап по кольцу =
//             ReaderScreen, тап по строке — ВЫДЕЛИТЬ (см. ниже);
//   • прочие файлы — иконка файла + имя + звёзды (тот же StarRating, что
//             у книги: никаких исключений по типу); тап = выделить.
// Звёзды берутся ТОЛЬКО из существующих строк files_states — одним
// батч-запросом по ключам папки (головы файлов не читаем). Правка —
// в свойствах и полноэкранном просмотре; перерисовка по
// filesRatingsVersionProvider.
// Двойной тап по строке ФАЙЛА (два тапа подряд по одной строке) открывает
// FilePropsScreen (решение 12 плана): свойства любых файлов, звёзды там
// только показываются, правка — в свойствах и полноэкранном просмотре.
// У каждого ФАЙЛА — скрепка «Закрепить» (код 24 задачи): закреплённый
// файл попадает в блок «Закреплено» и в превью строки списка. Папки не
// закрепляются — у папки слот скрепки пустой (колонка не прыгает).
// В списке алиасов скрепок нет (алиас — не файл задачи).
//
// ВЫДЕЛЕНИЕ И ПАМЯТЬ ПОЗИЦИИ:
//   Панель помнит место «вплоть до файла»: выделенный файл подсвечен и
//   уходит хозяину вместе с папкой — хост сохраняет это в атрибут
//   задачи (код 26 для левой, 27 для правой). На старте строка может
//   быть и папкой, и файлом («books/a/b.txt»): панель читает листинг
//   родителя и решает по факту — файл выделяется, иначе путь считается
//   папкой.
//
// ЧЕГО ПАНЕЛЬ НЕ ДЕЛАЕТ:
//   • не менеджер (FileManagerScreen) — раскладка панелей и свайп;
//   • не пишет атрибуты задачи — это делает хост (FileManagerScreen /
//     блок «Файлы» редактора) через onPathChanged и onFolderChanged;
//   • не операции с файлами (копировать/удалить/переименовать).
//
// fileKey считается через normalizeFileKey(alias, rel, name) — тот же,
// что видит external_row.dart.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/app_database.dart' show FileState;
import '../../core/external/external_gateway.dart' show ExternalEntry;
import '../../core/external/files_state_store.dart'
    show fileReadingOf, normalizeFileKey;
import '../../core/files/favorites.dart' show FavoriteItem, isFavorite;
import '../../state/app_state.dart'
    show
        externalGatewayProvider,
        externalTreeProvider,
        filesRatingsVersionProvider,
        filesStateStoreProvider,
        folderAliasRepositoryProvider;
import '../appearance.dart';
import '../book_row.dart';
import '../common_controls.dart';
import '../external_open_action.dart' show openExternallyIfListed;
import '../file_props_screen.dart';
import '../reader_screen.dart';
import 'folder_path_bar.dart';

class FilePanel extends ConsumerStatefulWidget {
  const FilePanel({
    super.key,
    required this.alias,
    required this.relPath,
    required this.folderValue,
    required this.favorites,
    required this.onToggleFavorite,
    required this.onPathChanged,
    this.onFolderChanged,
    this.anchor,
    this.active = false,
    this.onActivated,
    this.onToggleAnchor,
    this.onRefresh,
  });

  /// Алиас, в котором стоит панель. Пусто — корень: список алиасов.
  final String alias;

  /// Путь внутри алиаса от его корня ('' — корень алиаса). Может
  /// оканчиваться файлом: «shelf1/a.txt» — панель выделит a.txt.
  final String relPath;

  /// Значение кода 21 у задачи: «алиас[/подпуть]».
  final String folderValue;

  /// Текущий набор «избранного» задачи. Панель его только читает —
  /// отрисовка состояния звёздочки. Добавляет/убирает хост.
  final List<FavoriteItem> favorites;

  /// Хост: пользователь тапнул звёздочку у элемента (alias, relPath).
  final void Function(String alias, String relPath) onToggleFavorite;

  /// Хост: позиция панели изменилась (навигация или выделение файла).
  /// relPath — папка, а для выделенного файла — «папка/файл».
  final void Function(String alias, String relPath) onPathChanged;

  /// Хост: сменилась ТЕКУЩАЯ ПАПКА панели (без файла). Нужно, чтобы
  /// знать «активную» папку задачи (код 21): выделение файла папку не
  /// меняет, но делает панель активной.
  final void Function(String alias, String folderRelPath)? onFolderChanged;

  /// Папка-«Галерея» задачи («алиас[/путь]») или null — признака нет.
  /// Панель только читает: значок якоря в пути и состояние кнопки.
  final String? anchor;

  /// Панель активна (шапка затенена, путь чёрный). В двухпанельном
  /// режиме активна панель, с которой работали последней.
  final bool active;

  /// Панель тронули (любой тап) — хост делает её активной.
  final VoidCallback? onActivated;

  /// Кнопка «Якорь» в шапке: хозяин ставит/снимает «Галерею» для
  /// (alias, folderRelPath). null — нажимать нечего (корень).
  final void Function(String alias, String folderRelPath)? onToggleAnchor;

  /// Кнопка «Обновить» в шапке: хозяин перечитывает папки ОБЕИХ панелей
  /// (вторая могла показывать ту же папку или свою). null — панель
  /// перечитывает только себя (одиночная панель, тесты).
  final VoidCallback? onRefresh;

  @override
  ConsumerState<FilePanel> createState() => _FilePanelState();
}

class _FilePanelState extends ConsumerState<FilePanel> {
  // Текущие координаты панели (стек сегментов от корня алиаса).
  late String _alias;
  late List<String> _segments; // '' = корень алиаса
  String? _selectedName; // выделенный файл текущей папки

  /// Последний тап по строке файла: (имя файла, момент). Второй тап по
  /// той же строке в пределах [_doubleTapWindow] — двойной (свойства).
  (String, DateTime)? _lastTap;

  /// Окно двойного тапа. Платформенное 300 мс; берём чуть шире — панель
  /// плотная, по строкам часто бьют быстро.
  static const Duration _doubleTapWindow = Duration(milliseconds: 400);

  // Стартовый путь ещё разбирается: может оказаться файлом. Пока false —
  // панель показывает «Загрузка…» вместо попытки читать файл как папку.
  bool _startResolved = true;

  // Текущую папку надо перечитать с диска при ближайшем показе: вход в
  // папку, восстановление позиции или «Обновить». Флаг ждёт, пока путь
  // папки разрешится (пути алиасов при старте могут быть ещё не готовы).
  bool _refreshWanted = false;

  // Имена алиасов для корневого списка (при первом показе и по кнопке
  // «Обновить»).
  List<String> _aliasNames = const [];
  bool _aliasesRequested = false;
  bool _aliasesLoaded = false;

  // Состояние файлов текущей папки: fileKey → оценка/название/прогресс.
  // Кэш на панель; набивается ОДНИМ батч-запросом по ключам (без чтения
  // голов файлов: панель показывает только уже существующие строки
  // files_states — решение 5 плана).
  final Map<String, _FileUi> _fileStates = {};
  int _fileStatesVersion = 0;

  @override
  void initState() {
    super.initState();
    _applyExternal(widget.alias, widget.relPath);
    // Хозяин должен знать, где панель стоит, ещё до первого действия:
    // от этого зависит стартовая папка полноэкранной галереи.
    _reportFolder();
  }

  @override
  void didUpdateWidget(covariant FilePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasExternal = _valueOf(oldWidget.alias, oldWidget.relPath);
    final nowExternal = _valueOf(widget.alias, widget.relPath);
    // Хозяин ничего не поменял — это наша же запись вернулась эхом.
    if (wasExternal == nowExternal) return;
    // Поменял ровно на то, где панель уже стоит, — тоже эхо.
    if (nowExternal == _positionValue) return;
    // Настоящее внешнее изменение (Ctrl+Z, другой хост) — восстановить.
    _applyExternal(widget.alias, widget.relPath);
    _reportFolder();
    setState(() {});
  }

  /// Сообщить хозяину текущую папку. После кадра: во время initState
  /// хозяин может быть в build, и менять его состояние нельзя. Пока
  /// стартовый путь не разобран, папка неизвестна (путь может оказаться
  /// файлом) — отчёт подождёт `_resolveStart`.
  void _reportFolder() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_startResolved) return;
      widget.onFolderChanged?.call(_alias, _folderRel);
    });
  }

  /// Применить позицию снаружи (старт или отмена): папку и возможный
  /// файл разберёт `_resolveStart`, когда придёт листинг родителя.
  void _applyExternal(String alias, String relPath) {
    _alias = alias;
    _segments = _splitRel(relPath);
    _selectedName = null;
    _lastTap = null;
    _startResolved = _segments.isEmpty;
    // Открыли задачу или позицию вернули снаружи — имена в папке могли
    // измениться: листинг перечитаем после разрешения пути.
    _refreshWanted = alias.isNotEmpty;
    _fileStates.clear();
    if (alias.isEmpty) {
      _loadAliasNames();
    } else if (_segments.isNotEmpty) {
      _resolveStart();
    }
  }

  static List<String> _splitRel(String rel) {
    return rel
        .split('/')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  String get _folderRel => _segments.join('/');

  /// Путь позиции: папка или «папка/файл» для выделенного файла.
  String get _positionRel => _selectedName == null
      ? _folderRel
      : (_folderRel.isEmpty ? _selectedName! : '$_folderRel/$_selectedName');

  /// Полная позиция «алиас[/папка[/файл]]»; '' — корень (список алиасов).
  String get _positionValue => _valueOf(_alias, _positionRel);

  static String _valueOf(String alias, String rel) {
    if (alias.isEmpty) return '';
    return rel.isEmpty ? alias : '$alias/$rel';
  }

  /// Путь папки на диске или null — алиаса нет / путь не выбран.
  String? _dirPath(String alias, List<String> segments) {
    if (alias.isEmpty) return null;
    final tree = ref.read(externalTreeProvider.notifier);
    final value = segments.isEmpty ? alias : '$alias/${segments.join('/')}';
    return tree.rootPathOf(value);
  }

  String? _currentDirPath() => _dirPath(_alias, _segments);

  /// Разобрать стартовый путь: последний сегмент может быть файлом.
  /// Файл — если листинг родителя реально содержит такой файл. Папка
  /// (или недоступный родитель) — путь остаётся папкой, как раньше.
  Future<void> _resolveStart() async {
    final segs = List<String>.of(_segments);
    final alias = _alias;
    if (segs.isEmpty) return;
    final parent = segs.sublist(0, segs.length - 1);
    final tree = ref.read(externalTreeProvider.notifier);
    await tree.ensureAliases();
    final parentPath = _dirPath(alias, parent);
    var isFile = false;
    if (parentPath != null) {
      await tree.ensure(parentPath);
      final listing = ref.read(externalTreeProvider).listings[parentPath];
      if (listing != null) {
        final name = segs.last;
        isFile = listing.any((e) => !e.isFolder && e.name == name);
      }
    }
    if (!mounted || _alias != alias) return;
    setState(() {
      if (isFile) {
        _segments = parent;
        _selectedName = segs.last;
      }
      _startResolved = true;
    });
    _reportFolder();
  }

  /// Имена алиасов для корневого списка. Один раз за сессию панели.
  Future<void> _loadAliasNames() async {
    if (_aliasesRequested) return;
    _aliasesRequested = true;
    try {
      final aliases = await ref.read(folderAliasRepositoryProvider).list();
      if (!mounted) return;
      setState(() {
        _aliasNames = [for (final a in aliases) a.name];
        _aliasesLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _aliasNames = const [];
        _aliasesLoaded = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Любой тап по панели (строка, шапка, скрепка) делает её активной.
    // Listener не перехватывает событие: дети работают как обычно.
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => widget.onActivated?.call(),
      child: _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final d = ref.watch(externalTreeProvider);
    final statesVersion = ref.watch(filesRatingsVersionProvider);
    if (statesVersion != _fileStatesVersion) {
      _fileStatesVersion = statesVersion;
      _fileStates.clear(); // версия сменилась (правка/отмена) — переспросим
    }

    // Пути алиасов могли не загрузиться (первый показ) — спросим после
    // кадра, как external_row.
    if (d.aliasPaths.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(externalTreeProvider.notifier).ensureAliases();
        }
      });
    }

    // Корень: список алиасов.
    if (_alias.isEmpty) {
      return _scaffold(body: _buildAliasList());
    }

    // Стартовый путь ещё разбирается (файл или папка).
    if (!_startResolved) {
      return _scaffold(
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Загрузка…',
              style: TextStyle(
                fontSize: AppAppearance.titleFontSize,
                color: AppAppearance.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    final dir = _currentDirPath();
    if (dir == null) {
      // Алиаса нет / путь не выбран — честная заглушка.
      return _scaffold(
        body: const Padding(
          padding: EdgeInsets.all(12),
          child: Text(
            'Папка недоступна: алиас не найден или путь не выбран.',
            style: TextStyle(
              fontSize: AppAppearance.titleFontSize,
              color: AppAppearance.textSecondary,
            ),
          ),
        ),
      );
    }

    // Вход в папку или «Обновить»: имена могли измениться во внешней
    // программе — перечитываем листинг, а не показываем кэш сеанса.
    // После кадра: состояние дерева во время build не трогаем.
    if (_refreshWanted) {
      _refreshWanted = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshFolder();
      });
    }

    // Листинг: после кадра (менять состояние во время build нельзя).
    if (!d.listings.containsKey(dir) &&
        !d.loading.contains(dir) &&
        !d.failed.contains(dir)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(externalTreeProvider.notifier).ensure(dir);
        }
      });
    }

    final listing = d.listings[dir];
    final isLoading = d.loading.contains(dir);
    final isFailed = d.failed.contains(dir);

    // Строки — построим один раз: и для списка, и для догрузки состояний.
    final rows = listing == null ? const <_Row>[] : _buildRows(listing);
    if (rows.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadFileStates(rows);
      });
    }

    return _scaffold(
      body: _buildBody(rows, isLoading: isLoading, isFailed: isFailed),
    );
  }

  // ── Сборка строк текущего места ─────────────────────────────────────────

  List<_Row> _buildRows(List<ExternalEntry> listing) {
    return [
      for (final e in listing)
        _Row(
          name: e.name,
          isFolder: e.isFolder,
          relPath: _relOfChild(e.name),
          fileKey: e.isFolder
              ? ''
              : normalizeFileKey(_alias, _folderRel, e.name),
          isText: !e.isFolder && _isTextName(e.name),
        ),
    ];
  }

  String _relOfChild(String name) =>
      _segments.isEmpty ? name : '$_folderRel/$name';

  static bool _isTextName(String name) {
    final i = name.lastIndexOf('.');
    if (i < 0) return false;
    return name.substring(i + 1).toLowerCase() == 'txt';
  }

  // ── Состояние файлов строк (files_states) ──────────────────────────────

  /// Спросить состояние (оценка, название, прогресс) ещё не спрошенных
  /// строк — ВСЕХ файлов папки, не только txt: звёзды в панели одинаковы
  /// для любого типа (решение 6.5 плана). Один батч-запрос по ключам,
  /// без чтения голов и листингов: показываем только то, что уже есть в
  /// files_states. Метка «спрошено» ставится синхронно — иначе каждый
  /// кадр плодил бы одинаковые запросы; ответы приезжают одним setState.
  Future<void> _loadFileStates(List<_Row> rows) async {
    final missing = <_Row>[];
    for (final r in rows) {
      if (!r.isFolder && !_fileStates.containsKey(r.fileKey)) {
        _fileStates[r.fileKey] = const _FileUi(); // метка «спрошено»
        missing.add(r);
      }
    }
    if (missing.isEmpty) return;
    final store = ref.read(filesStateStoreProvider);
    var changed = false;
    try {
      final byKey = await store.byKeys([for (final r in missing) r.fileKey]);
      for (final r in missing) {
        final row = byKey[r.fileKey];
        if (row == null) continue;
        _fileStates[r.fileKey] = _uiOf(row);
        changed = true;
      }
    } catch (_) {
      // не спросилось — пустые состояния, список не валим
    }
    if (changed && mounted) setState(() {});
  }

  /// UI-доля строки files_states: оценка, название, доля прочитанного.
  static _FileUi _uiOf(FileState row) => _FileUi(
        rating: row.rating,
        title: row.title,
        progress: fileReadingOf(row).frac,
      );

  // ── Навигация ───────────────────────────────────────────────────────────

  void _enterFolder(_Row r) {
    final next = [..._segments, r.name];
    _go(_alias, next);
  }

  void _goUp() {
    if (_segments.isNotEmpty) {
      _go(_alias, _segments.sublist(0, _segments.length - 1));
      return;
    }
    // Из корня алиаса — к списку алиасов.
    if (_alias.isNotEmpty) _go('', const []);
  }

  /// «Домик» — всегда к списку алиасов (как смена диска в Total
  /// Commander): не важно, где панель открылась и докуда дошла.
  void _goHome() => _go('', const []);

  void _go(String alias, List<String> segments) {
    setState(() {
      _alias = alias;
      _segments = List.of(segments);
      _selectedName = null;
      _lastTap = null;
      _startResolved = true;
      // Вход в папку: имена перечитаем с диска (кэш мог устареть).
      _refreshWanted = alias.isNotEmpty;
      _fileStates.clear();
    });
    if (alias.isEmpty) _loadAliasNames();
    widget.onPathChanged(alias, _folderRel);
    widget.onFolderChanged?.call(alias, _folderRel);
  }

  /// Тап по сегменту пути: 0 — корень (список алиасов), i — первые i
  /// сегментов. Последний сегмент (текущая папка) — переход в себя, не
  /// действие: лишней записи в журнал не будет (`_go` её и не делает).
  void _jumpToSegment(int index) {
    if (index <= 0) {
      if (_alias.isNotEmpty && _segments.isNotEmpty) _go(_alias, const []);
      return;
    }
    if (index >= _segments.length) return;
    _go(_alias, _segments.sublist(0, index));
  }

  /// Кнопка «Якорь»: хозяин поставит/снимет «Галерею» у текущей папки.
  void _toggleAnchor() {
    widget.onToggleAnchor?.call(_alias, _folderRel);
  }

  /// Перечитать текущую папку с диска: имена файлов могли измениться во
  /// внешней программе. Состояния строк сбрасываем — их ключи привязаны
  /// к именам файлов.
  Future<void> _refreshFolder() async {
    final dir = _currentDirPath();
    if (dir == null) return;
    _fileStates.clear();
    await ref.read(externalTreeProvider.notifier).refresh(dir);
  }

  /// Кнопка «Обновить»: в корне — имена алиасов (и папка второй панели
  /// через хозяина), в папке — её листинг. Хозяин обновляет ОБЕ панели;
  /// без него панель обновляет только себя.
  void _onRefreshPressed() {
    if (_alias.isEmpty) {
      _reloadAliasNames();
      widget.onRefresh?.call();
      return;
    }
    final host = widget.onRefresh;
    if (host != null) {
      host();
      return;
    }
    unawaited(_refreshFolder());
  }

  /// Перечитать имена алиасов корневого списка.
  void _reloadAliasNames() {
    setState(() => _aliasesLoaded = false);
    _aliasesRequested = false;
    unawaited(_loadAliasNames());
  }

  /// Одиночный тап по файлу — выделить и запомнить позицию. Папку
  /// выделять не нужно: тап по ней сразу входит внутрь.
  void _selectFile(_Row r) {
    if (_selectedName == r.name) return;
    setState(() => _selectedName = r.name);
    widget.onPathChanged(_alias, _positionRel);
    widget.onFolderChanged?.call(_alias, _folderRel);
  }

  /// Тап по строке файла: первый тап — выделение, второй по той же строке
  /// в пределах [_doubleTapWindow] — свойства файла. Двойной тап считаем
  /// сами, а не через GestureDetector.onDoubleTap: тот задерживает
  /// одиночный тап на 300 мс и каждое движение по панели шло бы с паузой.
  void _onFileTap(_Row r) {
    final now = DateTime.now();
    final prev = _lastTap;
    final isDouble = prev != null &&
        prev.$1 == r.name &&
        now.difference(prev.$2) <= _doubleTapWindow;
    if (isDouble) {
      _lastTap = null;
      _openProps(r);
      return;
    }
    _lastTap = (r.name, now);
    _selectFile(r);
  }

  /// Двойной тап по строке — свойства файла. Вход экрана — (алиас,
  /// путь внутри алиаса): он сам разрешает полный путь и отпечаток.
  Future<void> _openProps(_Row r) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FilePropsScreen(alias: _alias, relPath: r.relPath),
      ),
    );
    if (!mounted) return;
    // В свойствах могли поставить звёзды/название — состояния переспросим.
    await ref.read(filesRatingsVersionProvider.notifier).bump();
  }

  /// Открыть файл книги (кольцо строки). Расширение из списка «Внешнее
  /// открытие» важнее читалки: тогда файл открывает системная программа.
  Future<void> _openReader(_Row r) async {
    final dir = _currentDirPath();
    if (dir == null) return;
    final path = '${dir.replaceAll('\\', '/')}/${r.name}';
    if (await openExternallyIfListed(
      context,
      ref,
      name: r.name,
      resolvePath: () async => path,
    )) {
      return;
    }
    if (!mounted) return;
    final gateway = ref.read(externalGatewayProvider);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(
          fileKey: r.fileKey,
          fileName: r.name,
          readText: (_) => gateway.readText(path),
          fileFingerprint: () async {
            final fp = await gateway.fingerprintOf(path);
            return fp?.key;
          },
          store: ref.read(filesStateStoreProvider),
        ),
      ),
    );
    if (!mounted) return;
    // Читалка закрыта — оценка/название/позиция могли измениться,
    // состояния переспросим.
    await ref.read(filesRatingsVersionProvider.notifier).bump();
  }

  // ── Каркас ──────────────────────────────────────────────────────────────

  Widget _scaffold({required Widget body}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        const Divider(height: 1),
        Expanded(child: body),
      ],
    );
  }

  Widget _header() {
    final canUp = _segments.isNotEmpty || _alias.isNotEmpty;
    // Активная панель затенена как выделенный файл — путь в ней чёрный,
    // иначе серый цвет слился бы с подложкой.
    final pathColor =
        widget.active ? AppAppearance.accent : AppAppearance.textSecondary;
    return Container(
      height: AppAppearance.filePanelHeaderHeight,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      color: widget.active ? AppAppearance.selection : null,
      child: Row(
        children: [
          IconButton(
            iconSize: AppAppearance.iconSize,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            tooltip: 'К списку алиасов',
            onPressed: _alias.isEmpty ? null : _goHome,
            icon: const Icon(Icons.home),
          ),
          const SizedBox(width: 4),
          IconButton(
            iconSize: AppAppearance.iconSize,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            tooltip: 'Вверх',
            onPressed: canUp ? _goUp : null,
            icon: const Icon(Icons.arrow_upward),
          ),
          const SizedBox(width: 8),
          // Путь: каждый сегмент кликабелен, у папки-«Галереи» — якорь,
          // справа — «Обновить» и скрепка-якорь (поставить/снять признак).
          Expanded(
            child: FolderPathBar(
              alias: _alias,
              segments: _segments,
              anchor: widget.anchor,
              color: pathColor,
              onSegmentTap: _jumpToSegment,
              onToggleAnchor: _alias.isEmpty ? null : _toggleAnchor,
              onRefresh: _onRefreshPressed,
            ),
          ),
        ],
      ),
    );
  }

  // ── Корень: список алиасов ──────────────────────────────────────────────

  Widget _buildAliasList() {
    if (_aliasNames.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            _aliasesLoaded
                ? 'Алиасов нет: Настройки → Алиасы.'
                : 'Загрузка…',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: AppAppearance.titleFontSize,
              color: AppAppearance.textSecondary,
            ),
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: _aliasNames.length,
      itemBuilder: (_, i) {
        final name = _aliasNames[i];
        return InkWell(
          onTap: () => _go(name, const []),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: 6,
              vertical: AppAppearance.rowVerticalPadding,
            ),
            child: Row(
              children: [
                // Слот скрепки: в корне скрепок нет, но колонка та же,
                // чтобы строки не прыгали при входе в алиас.
                const SizedBox(
                  width: AppAppearance.iconSize,
                  height: AppAppearance.iconSize,
                ),
                const Icon(
                  Icons.folder_outlined,
                  size: AppAppearance.iconSize,
                  color: AppAppearance.textPrimary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppAppearance.titleFontSize,
                      color: AppAppearance.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(
    List<_Row> rows, {
    required bool isLoading,
    required bool isFailed,
  }) {
    if (isFailed) {
      return Center(
        child: InkWell(
          onTap: () {
            final dir = _currentDirPath();
            if (dir != null) {
              ref.read(externalTreeProvider.notifier).retry(dir);
            }
          },
          child: const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Папка недоступна. Тап — повторить.',
              style: TextStyle(
                fontSize: AppAppearance.titleFontSize,
                color: AppAppearance.textSecondary,
              ),
            ),
          ),
        ),
      );
    }
    if (isLoading && rows.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Text(
            'Загрузка…',
            style: TextStyle(
              fontSize: AppAppearance.titleFontSize,
              color: AppAppearance.textSecondary,
            ),
          ),
        ),
      );
    }
    if (rows.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Text(
            'Папка пуста.',
            style: TextStyle(
              fontSize: AppAppearance.titleFontSize,
              color: AppAppearance.textSecondary,
            ),
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: rows.length,
      itemBuilder: (_, i) => _rowWidget(rows[i]),
    );
  }

  Widget _rowWidget(_Row r) {
    // Скрепка — только у файлов: папка в «Закреплено» не попадает.
    final pinned = !r.isFolder &&
        isFavorite(
          widget.favorites,
          // FavoriteItem == MediaAttachment, но конструктор тот же.
          // Импорт MediaAttachment не нужен: FavoriteItem — typedef.
          _pinOf(r),
        );
    final selected = !r.isFolder && r.name == _selectedName;
    final background = selected ? AppAppearance.selection : null;

    if (r.isText) {
      final book = _fileStates[r.fileKey] ?? const _FileUi();
      return InkWell(
        // Тап по строке — выделить (запомнить позицию); второй тап подряд
        // по той же строке — свойства файла (двойной тап считаем сами).
        onTap: () => _onFileTap(r),
        child: Container(
          color: background,
          padding: EdgeInsets.symmetric(
            horizontal: 6,
            vertical: AppAppearance.rowVerticalPadding,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Слот скрепки (левая колонка).
              _pinButton(r, pinned),
              Expanded(
                child: BookRow(
                  fileName: r.name,
                  title: book.title,
                  rating: book.rating,
                  progress: book.progress,
                  onRingTap: () => _openReader(r),
                ),
              ),
            ],
          ),
        ),
      );
    }
    // Папка или нетекстовый файл — простая строка. Звёзды — справа, тот
    // же StarRating, что у книги (решение 6.5: никаких исключений по
    // типу файла); правка — в свойствах и полноэкранном просмотре.
    final icon = r.isFolder ? Icons.folder : Icons.insert_drive_file;
    final state = _fileStates[r.fileKey] ?? const _FileUi();
    return InkWell(
      onTap: r.isFolder ? () => _enterFolder(r) : () => _onFileTap(r),
      child: Container(
        color: background,
        padding: EdgeInsets.symmetric(
          horizontal: 6,
          vertical: AppAppearance.rowVerticalPadding,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (r.isFolder)
              // Слот скрепки: у папки её нет, но колонка та же.
              const SizedBox(
                width: AppAppearance.iconSize,
                height: AppAppearance.iconSize,
              )
            else
              _pinButton(r, pinned),
            Icon(
              icon,
              size: AppAppearance.iconSize,
              color: AppAppearance.textPrimary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                r.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: AppAppearance.textPrimary,
                ),
              ),
            ),
            if (!r.isFolder && state.rating > 0)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: StarRating(value: state.rating),
              ),
          ],
        ),
      ),
    );
  }

  /// Скрепка «Закрепить»: закреплённый файл — чёрная и повёрнута на 45°
  /// по часовой стрелке, свободный — бледная и вертикальная.
  /// Ставит и снимает хозяин (код 24 задачи через AppState).
  Widget _pinButton(_Row r, bool pinned) {
    return IconButton(
      iconSize: AppAppearance.iconSize,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(),
      tooltip: pinned ? 'Открепить' : 'Закрепить',
      onPressed: () => widget.onToggleFavorite(_alias, r.relPath),
      icon: Transform.rotate(
        angle: pinned ? AppAppearance.pinPinnedAngle : 0,
        child: Icon(
          Icons.attach_file,
          color: pinned ? AppAppearance.accent : AppAppearance.pinIdle,
        ),
      ),
    );
  }

  /// Элемент «Закреплено» для строки: (alias, relPath). relPath — от
  /// корня алиаса.
  FavoriteItem _pinOf(_Row r) {
    return FavoriteItem(alias: _alias, relPath: r.relPath);
  }
}

// ── Приватные модели строки ──────────────────────────────────────────────

class _Row {
  const _Row({
    required this.name,
    required this.isFolder,
    required this.relPath,
    required this.fileKey,
    required this.isText,
  });

  final String name;
  final bool isFolder;

  /// Путь от корня алиаса (сегменты через '/', без ведущего слэша).
  final String relPath;

  /// fileKey для читалки/files_states (только для файлов).
  final String fileKey;

  final bool isText;
}

/// UI-состояние файла строки (любого типа): оценка звёздами, правленное
/// название (показывается у книг) и доля прочитанного (тоже у книг).
/// Пустое (умолчания) — строки в files_states нет или ошибка.
class _FileUi {
  const _FileUi({this.rating = 0, this.title, this.progress = 0});
  final int rating;
  final String? title;
  final double progress;
}
