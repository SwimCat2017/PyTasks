// ─────────────────────────────────────────────────────────────────────────
// reviews_screen.dart — экран «Обзор»: плоский список обзоров
//
// Устройство то же, что у списка задач (общие панели — screen_chrome):
//   • шапка: настройки, отмена/повтор (по настройке), правка выделенного,
//     переход «Список задач», справа — удаление (только при выделении);
//     кнопка «Фильтр обзоров» — рядом с отменой/повтором, выделена как
//     нажатая, когда фильтр включён (настройки — review_filter_dialog);
//   • список: свежие даты сверху, в одной дате — порядок типов из
//     настроек программы; строится лениво (страницы по 50); каждый обзор —
//     карточка (Card): шапка «дата тип» полужирным, ниже — содержимое;
//   • внизу справа — только «Добавить».
//
// Содержимое карточки — только блоки с отметкой «выделен», сгруппированные
// по ближайшему заголовку выше (review_preview.dart): заголовок на группу
// один, блоки рисуются как в редакторе, но без кружков и без правки.
//
// Выделение — как у задач: первый тап выбирает, второй открывает
// редактор. Удаление подтверждается по общей настройке deleteConfirm.
// Отмена/повтор — ОБЩИЕ с задачами (UndoManager), поэтому после них
// перечитываем и список обзоров, и состояние задач.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/calendar/date_key.dart' show dateTextRuFromKey;
import '../core/db/review_repository.dart' show ReviewEntry, ReviewRepository;
import '../core/id/id_codec.dart' show bytesToUuid;
import '../core/review/review_filter.dart' show ReviewFilter;
import '../state/app_state.dart';
import 'appearance.dart';
import 'common_controls.dart';
import 'review_editor_screen.dart';
import 'review_filter_dialog.dart'
    show ReviewFilterTypeOption, showReviewFilterDialog;
import 'review_preview.dart';
import 'screen_chrome.dart';
import 'settings_screen.dart';

/// Подпись строки списка обзоров: «Дата Пробел ТипОбзора».
/// Типа нет (поломанная ссылка) — остаётся только дата.
String reviewRowLabel(String dateKey, String typeName) {
  final date = dateTextRuFromKey(dateKey);
  final name = typeName.trim();
  return name.isEmpty ? date : '$date $name';
}

class ReviewsScreen extends ConsumerStatefulWidget {
  const ReviewsScreen({super.key});

  @override
  ConsumerState<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends ConsumerState<ReviewsScreen> {
  /// Сколько обзоров читаем за один заход. Список плоский и ленивый:
  /// дочитаем при прокрутке (и сами, если страница не заполнила экран).
  static const int _pageSize = 50;

  final ScrollController _scroll = ScrollController();
  final FocusNode _focus = FocusNode();

  List<ReviewEntry> _items = const [];
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;

  /// Выделенный обзор — uuid строкой: так выделение переживает
  /// перечитывание страниц (байты сравнивать неудобно).
  String? _selected;

  /// Названия заголовков разделов по uuid — для подписей в содержимом
  /// карточек. Читаются вместе со страницей списка.
  Map<String, String> _headingNames = const {};

  /// Настройки фильтра списка (settings). До загрузки — выключен:
  /// список показывается целиком.
  ReviewFilter _filter = const ReviewFilter();

  /// Номер текущего перечитывания: ответы устаревших запросов не
  /// должны затирать свежий список.
  int _loadToken = 0;

  ReviewRepository get _repo => ref.read(reviewRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    // ignore: discarded_futures
    _init();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  /// Первый заход: сначала настройки фильтра (это настройка программы),
  /// затем список — он сразу строится с фильтром.
  Future<void> _init() async {
    final filter = await _repo.reviewFilter();
    if (!mounted) return;
    setState(() => _filter = filter);
    await _reload();
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ── Загрузка списка ────────────────────────────────────────────────────

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 300) {
      // ignore: discarded_futures
      _loadMore();
    }
  }

  Future<void> _reload() async {
    final token = ++_loadToken;
    final items = await _repo.listReviews(
      limit: _pageSize,
      filter: _filter,
    );
    final total = await _repo.countReviews(filter: _filter);
    final headingNames = await _repo.reviewHeadingNames();
    if (!mounted || token != _loadToken) return;
    setState(() {
      _items = items;
      _total = total;
      _headingNames = headingNames;
      _loading = false;
      _loadingMore = false;
      // Выделенный обзор мог исчезнуть (удалён/отменён) — снимаем.
      if (_selected != null &&
          !items.any((e) => bytesToUuid(e.review.uuid) == _selected)) {
        _selected = null;
      }
    });
    _fillViewport();
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || _items.length >= _total) return;
    setState(() => _loadingMore = true);
    final token = _loadToken;
    try {
      final more = await _repo.listReviews(
        offset: _items.length,
        limit: _pageSize,
        filter: _filter,
      );
      if (!mounted || token != _loadToken) return;
      setState(() {
        _items = [..._items, ...more];
      });
      _fillViewport();
    } finally {
      if (mounted && token == _loadToken) {
        setState(() => _loadingMore = false);
      }
    }
  }

  /// Страница может не заполнить высокий экран — тогда прокрутки нет и
  /// догрузка сама не случится. Досматриваем после кадра.
  void _fillViewport() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      if (_scroll.position.maxScrollExtent <= 0 && _items.length < _total) {
        // ignore: discarded_futures
        _loadMore();
      }
    });
  }

  // ── Действия ───────────────────────────────────────────────────────────

  ReviewEntry? get _selectedEntry {
    final id = _selected;
    if (id == null) return null;
    for (final e in _items) {
      if (bytesToUuid(e.review.uuid) == id) return e;
    }
    return null;
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
    if (!mounted) return;
    _focus.requestFocus();
    // В настройках могли переставить типы — порядок в списке меняется.
    await _reload();
  }

  /// Диалог фильтра: настройка программы, поэтому сохраняется сразу в
  /// settings и переживает перезапуск. null — отмена, список не меняем.
  Future<void> _openFilter() async {
    final types = await _repo.reviewTypes();
    if (!mounted) return;
    final result = await showReviewFilterDialog(
      context: context,
      filter: _filter,
      types: [
        for (final t in types)
          ReviewFilterTypeOption(uuid: bytesToUuid(t.uuid), name: t.name),
      ],
    );
    if (!mounted || result == null) return;
    await _repo.saveReviewFilter(result);
    if (!mounted) return;
    setState(() {
      _filter = result;
      // Пока читаем отфильтрованную страницу — спиннер вместо старого
      // списка: он мог не подходить под новый фильтр.
      _items = const [];
      _total = 0;
      _loading = true;
    });
    await _reload();
    _focus.requestFocus();
  }

  Future<void> _openEditor([ReviewEntry? entry]) async {
    final saved = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => ReviewEditorScreen(reviewUuid: entry?.review.uuid),
      ),
    );
    if (!mounted) return;
    _focus.requestFocus();
    await _reload();
    if (!mounted || saved == null) return;
    setState(() => _selected = saved);
  }

  Future<void> _undo() async {
    await ref.read(appStateProvider.notifier).undo();
    if (!mounted) return;
    await _reload();
  }

  Future<void> _redo() async {
    await ref.read(appStateProvider.notifier).redo();
    if (!mounted) return;
    await _reload();
  }

  /// Удержание 1 секунда на пустом месте нижней панели: обзоры прячутся,
  /// программа уходит на список задач. Калькулятор не трогается.
  Future<void> _hideReviews() async {
    await ref.read(appStateProvider.notifier).setReviewsMode(false);
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _deleteSelected() async {
    final entry = _selectedEntry;
    if (entry == null) return;

    // Подтверждение — по общей настройке (как удаление задачи).
    if (ref.read(appStateProvider).globalOn('deleteConfirm')) {
      final name = entry.type?.name ?? '';
      final date = dateTextRuFromKey(entry.review.date);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Удалить обзор?'),
          content: Text(
            '«$name, $date» уйдёт в корзину.\n'
            'Отмена вернёт его на место.',
          ),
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

    await ref
        .read(undoManagerProvider)
        .run(() => _repo.deleteReview(entry.review.uuid));
    if (!mounted) return;
    // Стрелки отмены в состоянии задач узнают о новом шаге.
    await ref.read(appStateProvider.notifier).refresh();
    if (!mounted) return;
    setState(() => _selected = null);
    await _reload();
  }

  void _tapRow(ReviewEntry entry) {
    final id = bytesToUuid(entry.review.uuid);
    if (_selected == id) {
      // Второй тап — редактор (как у задачи).
      // ignore: discarded_futures
      _openEditor(entry);
    } else {
      setState(() => _selected = id);
    }
  }

  void _moveSelection(int delta) {
    if (_items.isEmpty) return;
    final current = _selected == null
        ? -1
        : _items.indexWhere(
            (e) => bytesToUuid(e.review.uuid) == _selected,
          );
    var next = current < 0
        ? (delta > 0 ? 0 : _items.length - 1)
        : current + delta;
    if (next < 0) next = 0;
    if (next >= _items.length) next = _items.length - 1;
    setState(() => _selected = bytesToUuid(_items[next].review.uuid));
  }

  // ── Рисование ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final selectedEntry = _selectedEntry;

    return CallbackShortcuts(
      bindings: {
        // Delete уходит в редактор только когда он открыт — здесь его нет.
        if (selectedEntry != null)
          const SingleActivator(LogicalKeyboardKey.delete): () {
            // ignore: discarded_futures
            _deleteSelected();
          },
        if (selectedEntry != null)
          const SingleActivator(LogicalKeyboardKey.enter): () {
            // ignore: discarded_futures
            _openEditor(selectedEntry);
          },
        const SingleActivator(LogicalKeyboardKey.f2): () {
          final e = _selectedEntry;
          if (e != null) {
            // ignore: discarded_futures
            _openEditor(e);
          }
        },
        const SingleActivator(LogicalKeyboardKey.escape): () {
          setState(() => _selected = null);
        },
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            _moveSelection(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            _moveSelection(-1),
      },
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        child: Scaffold(
          body: SafeArea(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (_selected != null) setState(() => _selected = null);
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Шапка ─────────────────────────────────────────────
                  ScreenHeaderBar(
                    children: [
                      _iconBtn(
                        tooltip: 'Настройки программы',
                        icon: Icons.settings_outlined,
                        onPressed: _openSettings,
                      ),
                      if (state.globalOn('undoRedoButtons')) ...[
                        _iconBtn(
                          tooltip: 'Отменить (${state.undoDepth})',
                          icon: Icons.undo,
                          onPressed: state.undoDepth > 0 ? _undo : null,
                        ),
                        _iconBtn(
                          tooltip: 'Повторить (${state.redoDepth})',
                          icon: Icons.redo,
                          onPressed: state.redoDepth > 0 ? _redo : null,
                        ),
                      ],
                      // Фильтр списка: при включённом — выделен как нажатый.
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ToggleIconButton(
                          tooltip: 'Фильтр обзоров',
                          icon: Icons.filter_list,
                          active: _filter.enabled,
                          onPressed: _openFilter,
                        ),
                      ),
                      if (selectedEntry != null)
                        _iconBtn(
                          tooltip: 'Изменить обзор',
                          icon: Icons.edit_outlined,
                          onPressed: () => _openEditor(selectedEntry),
                        ),
                      // Обратный переход — всегда, независимо от настроек
                      // шапки: иначе с экрана не выбраться кнопкой.
                      _iconBtn(
                        tooltip: 'Список задач',
                        icon: Icons.checklist,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const Spacer(),
                      // Удаление — правый угол, только при выделении.
                      if (selectedEntry != null)
                        _iconBtn(
                          tooltip: 'Удалить обзор',
                          icon: Icons.delete_outline,
                          onPressed: _deleteSelected,
                        ),
                    ],
                  ),
                  const ScreenDivider(),
                  // ── Список ────────────────────────────────────────────
                  Expanded(child: _buildList()),
                  const ScreenDivider(),
                  // ── Нижняя панель: только «Добавить» ──────────────────
                  // Пустое место — удержание 1 с прячет обзоры.
                  ScreenBottomBar(
                    children: [
                      ScreenBottomBarHoldArea(onHold: _hideReviews),
                      ToggleIconButton(
                        tooltip: 'Добавить обзор',
                        icon: Icons.add,
                        active: false,
                        onPressed: _openEditor,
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

  Widget _buildList() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppAppearance.textSecondary),
      );
    }
    if (_items.isEmpty) {
      // При включённом фильтре пустота — это его результат, а не
      // отсутствие обзоров: подсказываем пункт, который надо поправить.
      return Center(
        child: Text(
          _filter.enabled
              ? 'Под фильтр ничего не подходит.\nИзмените настройки фильтра.'
              : 'Обзоров нет.\nНажмите «+» внизу.',
          textAlign: TextAlign.center,
          style: AppAppearance.previewStyle,
        ),
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
      itemCount: _items.length + (_loadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _items.length) {
          return const Padding(
            padding: EdgeInsets.all(8),
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppAppearance.textSecondary,
                ),
              ),
            ),
          );
        }
        return _buildRow(_items[index]);
      },
    );
  }

  /// Карточка обзора: шапка «дата + тип» и ниже — содержимое из выделенных
  /// блоков. Содержимое строится чистой функцией review_preview.dart.
  Widget _buildRow(ReviewEntry entry) {
    final selected = bytesToUuid(entry.review.uuid) == _selected;
    final sections = reviewPreviewSections(
      blocks: [
        for (final block in entry.blocks)
          ReviewPreviewBlock(
            kind: block.kind,
            value: block.value,
            selected: block.selected,
          ),
      ],
      headingOf: (uuid) => _headingNames[uuid],
    );

    return Card(
      margin: const EdgeInsets.only(bottom: AppAppearance.reviewCardGap),
      elevation: AppAppearance.reviewCardElevation,
      shadowColor: AppAppearance.reviewCardShadow,
      surfaceTintColor: AppAppearance.reviewCardSurfaceTint,
      color: selected ? AppAppearance.selection : AppAppearance.background,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppAppearance.reviewCardRadius),
        side: BorderSide(
          color: AppAppearance.reviewCardBorder,
          width: AppAppearance.reviewCardBorderWidth,
        ),
      ),
      child: InkWell(
        onTap: () => _tapRow(entry),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Шапка карточки: как заголовок раздела, но полужирная.
              Text(
                reviewRowLabel(entry.review.date, entry.type?.name ?? ''),
                style: AppAppearance.reviewCardTitleStyle(),
              ),
              ReviewPreviewContent(sections: sections),
            ],
          ),
        ),
      ),
    );
  }

  /// Кнопка шапки — тот же вид, что на списке задач.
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
