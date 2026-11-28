// ─────────────────────────────────────────────────────────────────────────
// external_row.dart — виртуальные строки внешней папки (Э4, рисунок)
//
// Задача со ссылкой на внешнюю папку (код 21, Э3) показывает её
// содержимое строками-«детьми» — НЕ задачами: без чекбоксов, без
// перетаскивания;
// тап по папке = свернуть/развернуть;
// txt-файл — строка-книга (book_row.dart): тап по кольцу прочитанного —
// сразу читалка (reader_screen.dart); тап по остальной строке —
// выделение (взаимоисключимое с выделением задачи), повторный тап по
// выделенной — чтение; выделенная книга + «правка» в шапке — экран
// свойств файла (шаг 3). Прочие файлы не показываем вовсе
// (фильтр-константа расширений). Оценка, название и прогресс книги —
// из files_states: идентичность — ОТПЕЧАТОК файла (размер + SHA-256
// головы), поэтому переезд и копия дают одно состояние; живо
// перерисовываются правкой в читалке и Ctrl+Z.
//
// Лениво, как договорились: листинг нечитанной папки спрашивается
// у шлюза ПОСЛЕ кадра (менять провайдер во время build нельзя) и
// приезжает новым состоянием кадром-два; повторный заход — из кэша
// сеанса. Неудача — строка «папка недоступна», тап по ней — повтор.
//
// Один виджет-блок вставляется в список после строки задачи; в превью
// перетаскивания его нет — план и ростер работают только с задачами.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../core/db/app_database.dart' show FileState;
import '../core/external/external_gateway.dart' show ExternalFolderGateway;
import '../core/external/files_state_store.dart'
    show FilesStateStore, fileReadingOf, normalizeFileKey;
import '../state/app_state.dart'
    show
        appStateProvider,
        externalGatewayProvider,
        externalTreeProvider,
        filesRatingsVersionProvider,
        filesStateStoreProvider;
import '../state/external_tree.dart' show ExternalTreeData;
import 'appearance.dart';
import 'book_row.dart';
import 'external_open_action.dart' show openExternallyIfListed;
import 'reader_screen.dart';

/// Показываемые файлы: расширения из константы, регистр не важен.
/// Пока только txt; расширится — правится одна строка.
const Set<String> textFileExtensions = {'txt'};

/// Блок виртуальных строк: содержимое внешней папки задачи. Пуст,
/// если алиас неизвестен, путь не выбран, папка пуста или ещё
/// читается; статус ошибки живёт в строке «папка недоступна».
class ExternalTaskFolder extends ConsumerStatefulWidget {
  const ExternalTaskFolder({
    super.key,
    required this.value,
    required this.taskDepth,
  });

  /// Значение кода 21: «алиас» или «алиас/подпапка».
  final String value;

  /// Глубина задачи-хозяина: содержимое папки — на глубину глубже.
  final int taskDepth;

  @override
  ConsumerState<ExternalTaskFolder> createState() =>
      _ExternalTaskFolderState();
}

class _ExternalTaskFolderState extends ConsumerState<ExternalTaskFolder> {
  // Состояние книг видимых txt-строк: fileKey → оценка/название/прогресс.
  // Здесь, а не в дереве: листинги — про папки, чтение — про книги.
  final Map<String, _BookUi> _books = {};

  // Состояние «по хэшу» для путей, чей ключ стору не знаком (файл с
  // этого пути не открывали): путь → оценка/название/прогресс. Статик
  // на сеанс: виртуальный список выбрасывает строки за экран и строит
  // заново — без кэша каждый возврат перечитывал бы файлы. Сбрасывается
  // при смене версии журнала: Ctrl+Z, правка в читалке или на экране
  // свойств могли изменить и оценку, и название, и позицию чтения.
  static final Map<String, _BookUi> _bookByPath = {};

  // Версия состояния книг (filesRatingsVersionProvider), которую видели
  // эти строки: сменилась — книги переспрашиваются заново.
  int _booksVersion = 0;

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(externalTreeProvider);
    // Ctrl+Z/повтор/правка в читалке могли изменить состояние книг —
    // слушаем версию журнала. Сравнение, а не «чистить всегда»: build
    // бежит и от дерева (разворот папки) — тогда книги на месте.
    final booksVersion = ref.watch(filesRatingsVersionProvider);
    if (booksVersion != _booksVersion) {
      _booksVersion = booksVersion;
      _books.clear(); // метки «спрошено» долой — спросится заново
      _bookByPath.clear(); // и кэш «по хэшу» мог устареть
    }
    // Выделение книги: перерисовка только при его смене (select, а не
    // весь appState — иначе любое действие с задачами перебирало бы
    // виртуальные строки зря). Взаимоисключительность держит AppState.
    final selectedBook = ref.watch(
      appStateProvider.select((s) => s.selectedBook),
    );
    final root =
        ref.read(externalTreeProvider.notifier).rootPathOf(widget.value);

    // Алиаса нет / путь не выбран / мусор в ссылке — рисовать нечего:
    // честный статус живёт в блоке «Папка» редактора (Э3). Пути
    // алиасов могли ещё не загрузиться (первый показ за сеанс) —
    // спросим после кадра.
    if (root == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(externalTreeProvider.notifier).ensureAliases();
        }
      });
      return const SizedBox.shrink();
    }

    // Корень ещё не спрошен — листинг после кадра: состояние дерева
    // во время build не трогаем. Уже читается / не удалось — тихо.
    if (!d.listings.containsKey(root) &&
        !d.loading.contains(root) &&
        !d.failed.contains(root)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(externalTreeProvider.notifier).ensure(root);
        }
      });
    }

    final rows = _collect(d, root);
    if (rows.isEmpty) return const SizedBox.shrink();

    // Состояние видимых txt-строк — после кадра (база асинхронна, build
    // не ждёт): приедет своим setState, как и листинги. Спрошенное не
    // переспрашивается.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadBookStates(rows);
    });

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final r in rows) _row(r, d, selectedBook)],
    );
  }

  // ── Плоский список виртуальных строк ──────────────────────────────────

  List<_VRow> _collect(ExternalTreeData d, String root) {
    final out = <_VRow>[];

    // rel — путь от корня папки задачи ('' у корня). Ключ файла —
    // «алиас/…/имя.txt» со ВСЕМИ промежуточными папками: раньше
    // вложенный файл получал ключ корневого («алиас/имя.txt»), и
    // одноимённые книги в разных папках делили позицию и оценку.
    void walk(String path, String rel, int depth) {
      if (d.failed.contains(path)) {
        out.add(_VRow(kind: _VKind.error, path: path, depth: depth));
        return;
      }
      final listing = d.listings[path];
      if (listing == null) return; // ещё читается — придёт состоянием
      for (final e in listing) {
        final child = p.join(path, e.name);
        final childRel = rel.isEmpty ? e.name : '$rel/${e.name}';
        if (e.isFolder) {
          out.add(
            _VRow(
              kind: _VKind.folder,
              name: e.name,
              path: child,
              depth: depth,
            ),
          );
          if (d.expanded.contains(child)) walk(child, childRel, depth + 1);
        } else if (_isTextFileName(e.name)) {
          out.add(
            _VRow(
              kind: _VKind.file,
              name: e.name,
              path: child,
              fileKey: normalizeFileKey(widget.value, rel, e.name),
              depth: depth,
            ),
          );
        }
        // Прочие файлы не показываем вовсе (согласовано).
      }
    }

    walk(root, '', widget.taskDepth + 1);
    return out;
  }

  /// Файл показываем? Расширение — из константы, регистр не важен.
  static bool _isTextFileName(String name) {
    final ext = p.extension(name).toLowerCase(); // '.txt' либо ''
    return ext.length > 1 && textFileExtensions.contains(ext.substring(1));
  }

  // ── Состояние книг в строках (files_states) ───────────────────────────

  /// Спросить состояние (оценка, название, прогресс) ещё не спрошенных
  /// txt-строк. Метка «спрошено» ставится синхронно — иначе каждый кадр
  /// плодил бы одинаковые запросы; ответы приезжают одним setState.
  /// Сперва byKey — быстро и без чтения файла; ключ стору незнаком — по
  /// ОТПЕЧАТКУ содержимого (тот же файл в другом месте уже читан —
  /// состояние одно). Не спросилось — пустое состояние, список не валить.
  Future<void> _loadBookStates(List<_VRow> rows) async {
    final missing = <_VRow>[];
    for (final r in rows) {
      if (r.kind == _VKind.file && !_books.containsKey(r.fileKey)) {
        _books[r.fileKey] = const _BookUi(); // метка «спрошено»
        missing.add(r);
      }
    }
    if (missing.isEmpty) return;
    final store = ref.read(filesStateStoreProvider);
    final gateway = ref.read(externalGatewayProvider);
    var changed = false;
    for (final r in missing) {
      final v = await _bookStateOf(store, gateway, r.path, r.fileKey);
      if (v.rating != 0 || v.title != null || v.progress > 0) {
        _books[r.fileKey] = v;
        changed = true;
      }
    }
    if (changed && mounted) setState(() {});
  }

  /// Состояние книги: сперва byKey — файл открывали с этого пути, быстро
  /// и без чтения. Ключ стору не знает — по ОТПЕЧАТКУ содержимого
  /// (размер + SHA-256 головы через шлюз): файл переехал или
  /// переименован — строка найдётся та же; тот же файл в другом месте —
  /// то же состояние (звёзды, название, прогресс). Ответ «по отпечатку»
  /// кэшируется по пути — до смены версии журнала. Любая ошибка —
  /// пустое состояние: список важнее.
  Future<_BookUi> _bookStateOf(
    FilesStateStore store,
    ExternalFolderGateway gateway,
    String path,
    String fileKey,
  ) async {
    try {
      final byKeyRow = await store.byKey(fileKey);
      if (byKeyRow != null) return _uiOf(byKeyRow);
      final cached = _bookByPath[path];
      if (cached != null) return cached;
      final fingerprint = await gateway.fingerprintOf(path);
      if (fingerprint == null) return const _BookUi(); // не читается
      final byHashRow = await store.byHash(fingerprint.key);
      final v = byHashRow == null ? const _BookUi() : _uiOf(byHashRow);
      _bookByPath[path] = v;
      return v;
    } catch (_) {
      return const _BookUi(); // не спросилось — пусто
    }
  }

  /// UI-доля строки files_states: оценка, название, доля прочитанного.
  static _BookUi _uiOf(FileState row) => _BookUi(
        rating: row.rating,
        title: row.title,
        progress: fileReadingOf(row).frac,
      );

  // ── Рисование одной строки ─────────────────────────────────────────────

  Widget _row(_VRow r, ExternalTreeData d, String? selectedBook) {
    if (r.kind == _VKind.file) return _fileRow(r, selectedBook == r.path);
    return InkWell(
      onTap: () => _tap(r),
      child: Container(
        padding: EdgeInsets.only(
          left: 4.0 + r.depth * AppAppearance.indentPerDepth,
          right: 6,
          top: AppAppearance.rowVerticalPadding,
          bottom: AppAppearance.rowVerticalPadding,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Стрелка у папки; у ошибки слот пустой — колонки
            // виртуальных строк ровно над колонками строк задач.
            SizedBox(
              width: 26,
              height: 26,
              child: r.kind == _VKind.folder
                  ? IconButton(
                      iconSize: AppAppearance.iconSize,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => _toggle(r.path),
                      icon: Icon(
                        d.expanded.contains(r.path)
                            ? Icons.expand_more
                            : Icons.chevron_right,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 26, height: 26), // слот чекбокса
            const SizedBox(width: 4),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: _label(r),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Строка-книга: BookRow (кольцо с иконкой + название + звёзды) —
  /// содержимое; выделение, отступы и тапы — здесь, у списка. Тап по
  /// «остальной» строке: не выделена — выделить (гасит выделение задачи
  /// и её инлайн-правку), выделена — читать. Кольцо тапается само
  /// (onRingTap у BookRow) — сразу читать, выделение не трогает.
  /// Выделенная книга + «правка» в шапке — экран свойств файла (шаг 3).
  Widget _fileRow(_VRow r, bool selected) {
    final book = _books[r.fileKey] ?? const _BookUi();
    return InkWell(
      onTap: () => _tapBook(r),
      child: Container(
        padding: EdgeInsets.only(
          left: 4.0 + r.depth * AppAppearance.indentPerDepth,
          right: 6,
          top: AppAppearance.rowVerticalPadding,
          bottom: AppAppearance.rowVerticalPadding,
        ),
        // Выделение книги — та же подсветка, что у задач.
        color: selected ? AppAppearance.selection : AppAppearance.background,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(width: 26, height: 26), // слот стрелки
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

  /// Надпись строки-папки или строки-ошибки (книгу рисует BookRow).
  Widget _label(_VRow r) {
    if (r.kind == _VKind.folder) {
      return Text(
        r.name,
        style: const TextStyle(
          fontSize: AppAppearance.titleFontSize,
          color: AppAppearance.textPrimary,
        ),
      );
    }
    return const Text(
      'папка недоступна',
      style: TextStyle(
        fontSize: AppAppearance.titleFontSize,
        color: AppAppearance.textSecondary,
      ),
    );
  }

  // ── Тапы ───────────────────────────────────────────────────────────────

  /// Тап по строке-папке (как по стрелке) или по строке-ошибке (повтор).
  /// Книга тапается своей зоной — _tapBook.
  void _tap(_VRow r) {
    if (r.kind == _VKind.folder) {
      _toggle(r.path); // тап по строке — как по стрелке
    } else {
      ref.read(externalTreeProvider.notifier).retry(r.path);
    }
  }

  /// Тап по строке-книге (всё, кроме кольца): не выделена — выделить,
  /// выделена — читать. Зону различает _fileRow: кольцо — у BookRow.
  void _tapBook(_VRow r) {
    if (ref.read(appStateProvider).selectedBook == r.path) {
      _openReader(r);
      return;
    }
    ref.read(appStateProvider.notifier).tapBook(r.path);
  }

  Future<void> _toggle(String path) =>
      ref.read(externalTreeProvider.notifier).toggle(path);

  /// Открыть файл книги (тап по кольцу или повторный тап по выделенной
  /// строке). Расширение из списка «Внешнее открытие» важнее читалки:
  /// тогда файл открывает системная программа. Иначе — читалка. Ключ
  /// файла — из строки («алиас/…/имя.txt», собран в _collect вместе с
  /// промежуточными папками), идентичность в files_states — отпечаток
  /// файла (читалка просит его замыканием): позиция чтения и оценка
  /// находятся и после переезда. Текст — замыканием через шлюз.
  Future<void> _openReader(_VRow r) async {
    if (await openExternallyIfListed(
      context,
      ref,
      name: r.name,
      resolvePath: () async => r.path,
    )) {
      return;
    }
    if (!mounted) return;
    final gateway = ref.read(externalGatewayProvider);
    final path = r.path;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(
          fileKey: r.fileKey,
          fileName: r.name,
          readText: (_) => _readText(path),
          fileFingerprint: () async {
            final fp = await gateway.fingerprintOf(path);
            return fp?.key;
          },
          store: ref.read(filesStateStoreProvider),
        ),
      ),
    );
    // Читалка закрыта: оценка, название и позиция чтения могли
    // измениться — поднимаем версию: строки переспросят себя сами (не
    // только эта — и копии того же файла в других папках, если видны).
    if (!mounted) return;
    // bump теперь async (подхватывает дневник) — здесь не ждём.
    unawaited(ref.read(filesRatingsVersionProvider.notifier).bump());
  }

  /// Текст файла целиком — шлюзом (UTF-8 с допуском ошибок).
  /// null — файл не читается: читалка различит и скажет сама.
  Future<String?> _readText(String path) =>
      ref.read(externalGatewayProvider).readText(path);
}

// ── Данные строки (приватно: тесты гоняют блок целиком) ─────────────────

/// UI-состояние книги для строки: оценка, правленное название, доля
/// прочитанного. Пустое (умолчания) — книга не открывалась или ошибка.
class _BookUi {
  const _BookUi({this.rating = 0, this.title, this.progress = 0});

  final int rating;
  final String? title;
  final double progress;
}

enum _VKind { folder, file, error }

class _VRow {
  const _VRow({
    required this.kind,
    required this.path,
    required this.depth,
    this.name = '',
    this.fileKey = '',
  });

  final _VKind kind;

  /// Имя элемента (у строки-ошибки не используется).
  final String name;

  /// Полный путь элемента: тапы и загрузки ходят по нему.
  final String path;

  /// Ключ файла «алиас/…/имя.txt» (только у txt-строк): оценка и
  /// читалка ходят в files_states по нему.
  final String fileKey;

  final int depth;
}