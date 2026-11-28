// ─────────────────────────────────────────────────────────────────────────
// file_manager_screen.dart — двухпанельный файловый менеджер (шаг 3)
//
// Экран с двумя панелями FilePanel — как в Total Commander / FAR.
// Верхний уровень панели — алиасы (реестр FolderAliasRepository), а
// не диски. Навигация внутри панели: папка → внутрь, txt → читалка,
// звёздочка → избранное задачи.
//
// ЧТО ДЕЛАЕТ ЭТОТ ЭКРАН:
//   • размещает 1 или 2 панели в зависимости от ширины (адаптив);
//   • помнит «активную» панель: в двухпанельном режиме — та, с которой
//     работали последней (её шапка выделена), в однопанельном — видимая;
//     из активной панели открывается полноэкранная галерея, и в неё же
//     возвращается папка, где галерею закрыли;
//   • пробрасывает наверх (в хост) смену позиции каждой панели, смену
//     текущей папки (для кода 21), смену «избранного» и кнопку «Якорь» —
//     хост сам решает, что с этим делать (сохранить в атрибуты задачи,
//     обновить превью в строке, и т.п.);
//   • «Обновить» в шапке любой панели перечитывает с диска текущие папки
//     ОБЕИХ панелей: внешняя программа могла изменить имена в любой из
//     них (листинги живут в общем дереве — панели перерисуются сами).
//
// ЧЕГО ЭКРАН НЕ ЗНАЕТ (нарочно):
//   • что пути панелей хранятся в note_attributes (коды 25/26);
//   • что такое noteId и задача — это знает хост (редактор);
//   • что «избранное» — это код 24 задачи (media_attachments).
//
// Такое разделение позволяет тестировать экран через один только
// FakeFolderGateway + in-memory базу, без моков AppState и без
// знания про undo.
//
// АДАПТИВ:
//   • ширина >= adaptiveTwoPanelWidth — две панели рядом (Row);
//   • иначе — одна панель + свайп (PageView) между левой и правой.
// Порог — AppAppearance.adaptiveTwoPanelWidth (новый геттер, 700).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/files/favorites.dart' show FavoriteItem;
import '../../state/app_state.dart' show externalTreeProvider;
import '../appearance.dart';
import 'file_panel.dart';

/// Какая панель сейчас видна/активна. Семантика — «сторона», не
/// «правая/левая панель менеджера»: в двухпанельном режиме обе видны,
/// активна одна (та, с которой работали последней), в однопанельном —
/// видимая.
enum FilePanelSide { left, right }

/// Экран с двумя панелями файлового менеджера.
///
/// [initialLeft] и [initialRight] — стартовые пути панелей:
/// (alias, relPath). relPath — сегменты через '/', без ведущего
/// слэша; '' = корень алиаса.
///
/// [favorites] — текущее «избранное» задачи (код 24). Панели его
/// только читают (состояние звёздочек). Меняет его хост через
/// [onToggleFavorite].
///
/// [onPathChanged] — панель сменила текущий путь. side — какая панель,
/// (alias, relPath) — новый путь. Хост обычно сохраняет это в
/// атрибут задачи (код 25 для left, 26 для right).
///
/// [onToggleFavorite] — пользователь тапнул звёздочку в панели side
/// у элемента (alias, relPath). Хост сам решает, добавить или убрать
/// (обычно — toggleFavorite из favorites.dart). После этого он должен
/// перерисовать этот экран с новым [favorites] (через setState хоста
/// или провайдер).
class FileManagerScreen extends ConsumerStatefulWidget {
  const FileManagerScreen({
    super.key,
    required this.initialLeft,
    required this.initialRight,
    required this.favorites,
    required this.onToggleFavorite,
    required this.onPathChanged,
    this.onFolderChanged,
    this.anchor,
    this.onToggleAnchor,
    this.onActiveSideChanged,
  });

  /// Стартовый путь левой панели: (alias, relPath). Пустой alias —
  /// корень: панель показывает список алиасов.
  final (String, String) initialLeft;

  /// Стартовый путь правой панели: (alias, relPath).
  final (String, String) initialRight;

  final List<FavoriteItem> favorites;

  /// Колбэк «звёздочка»: (side, alias, relPath).
  final void Function(FilePanelSide side, String alias, String relPath)
      onToggleFavorite;

  /// Колбэк «панель переехала»: (side, alias, relPath). relPath — папка
  /// или «папка/файл» для выделенного файла: это и есть позиция панели.
  final void Function(FilePanelSide side, String alias, String relPath)
      onPathChanged;

  /// Колбэк «текущая папка панели» (без файла): (side, alias, folderRel).
  /// Хозяину нужен, чтобы знать активную папку задачи (код 21).
  final void Function(FilePanelSide side, String alias, String folderRel)?
      onFolderChanged;

  /// Папка-«Галерея» задачи («алиас[/путь]») или null — признака нет.
  /// Панели рисуют у неё значок якоря и состояние кнопки.
  final String? anchor;

  /// Кнопка «Якорь» в шапке панели: хозяин ставит/снимает «Галерею».
  /// Сторона не важна — признак у задачи один, поэтому вторая панель
  /// обновится сама (перерисовка от состояния).
  final void Function(String alias, String folderRel)? onToggleAnchor;

  /// Активная панель сменилась (тап по панели, свайп в однопанельном
  /// режиме). Хозяину нужно знать, чья папка станет стартом галереи.
  final void Function(FilePanelSide side)? onActiveSideChanged;

  @override
  ConsumerState<FileManagerScreen> createState() => _FileManagerScreenState();
}

class _FileManagerScreenState extends ConsumerState<FileManagerScreen> {
  // Текущие пути панелей: (alias, relPath). Храним локально, чтобы
  // «вверх/домой» перерисовывались мгновенно, а не ждали возврата
  // сохранённого атрибута из хоста. При смене пути — синхронизируем
  // с хостом через onPathChanged.
  late (String, String) _left;
  late (String, String) _right;

  // В однопанельном режиме: какая панель видна. В двухпанельном —
  // обе видны, активна та, с которой работали последней (её шапка
  // выделена, из неё открывается полноэкранная галерея).
  FilePanelSide _activeSide = FilePanelSide.left;

  // Текущие папки панелей («алиас[/подпуть]», '' — список алиасов) из
  // отчётов onFolderChanged. Нужны кнопке «Обновить»: перечитываются
  // папки обеих панелей. null — панель ещё не отчиталась (не построена).
  String? _leftFolder;
  String? _rightFolder;

  // Контроллер PageView для однопанельного режима: программно
  // переключать «активную» панель (сейчас это делает только свайп,
  // но controller нужен для тестов и на будущее — кнопка «вторая
  // панель» в шапке).
  final PageController _pageController = PageController();

  @override
  void initState() {
    super.initState();
    _left = widget.initialLeft;
    _right = widget.initialRight;
  }

  @override
  void didUpdateWidget(covariant FileManagerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Хост прислал новые стартовые позиции (undo, восстановление из
    // 26/27 при монтировании) — применяем; панели сами решают, эхо это
    // или настоящее внешнее перемещение.
    if (oldWidget.initialLeft != widget.initialLeft) {
      _left = widget.initialLeft;
    }
    if (oldWidget.initialRight != widget.initialRight) {
      _right = widget.initialRight;
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _handlePathChanged(
    FilePanelSide side,
    String alias,
    String relPath,
  ) {
    setState(() {
      if (side == FilePanelSide.left) {
        _left = (alias, relPath);
      } else {
        _right = (alias, relPath);
      }
    });
    widget.onPathChanged(side, alias, relPath);
  }

  void _handleFolderChanged(
    FilePanelSide side,
    String alias,
    String folderRel,
  ) {
    // Запомнить папку: из неё «Обновить» перечитает листинг.
    final value = _valueOf(alias, folderRel);
    if (side == FilePanelSide.left) {
      _leftFolder = value;
    } else {
      _rightFolder = value;
    }
    widget.onFolderChanged?.call(side, alias, folderRel);
  }

  /// Значение папки «алиас[/подпуть]»; '' — корень (список алиасов).
  static String _valueOf(String alias, String rel) {
    if (alias.isEmpty) return '';
    return rel.isEmpty ? alias : '$alias/$rel';
  }

  /// «Обновить»: перечитать с диска текущие папки обеих панелей —
  /// изменения во внешней программе могли коснуться любой из них. Обе
  /// панели слушают общее дерево и перерисуются сами.
  Future<void> _refreshPanels() async {
    final tree = ref.read(externalTreeProvider.notifier);
    await tree.ensureAliases();
    final folders = <String>{};
    final left = _leftFolder;
    final right = _rightFolder;
    if (left != null) folders.add(left);
    if (right != null) folders.add(right);
    for (final value in folders) {
      final path = tree.rootPathOf(value);
      if (path != null && path.isNotEmpty) await tree.refresh(path);
    }
  }

  /// Панель стала активной: её шапка выделяется, а полноэкранная галерея
  /// открывается именно из её папки.
  void _activate(FilePanelSide side) {
    if (_activeSide == side) return;
    setState(() => _activeSide = side);
    widget.onActiveSideChanged?.call(side);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoPanels =
            constraints.maxWidth >= AppAppearance.adaptiveTwoPanelWidth;
        if (twoPanels) {
          return _buildTwoPanels();
        }
        return _buildOnePanel();
      },
    );
  }

  // ── Две панели рядом ────────────────────────────────────────────────────

  Widget _buildTwoPanels() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _buildPanel(FilePanelSide.left)),
        const VerticalDivider(width: 1, thickness: 1),
        Expanded(child: _buildPanel(FilePanelSide.right)),
      ],
    );
  }

  // ── Одна панель + свайп ────────────────────────────────────────────────

  Widget _buildOnePanel() {
    return PageView(
      controller: _pageController,
      onPageChanged: (i) {
        _activate(i == 0 ? FilePanelSide.left : FilePanelSide.right);
      },
      children: [
        _buildPanel(FilePanelSide.left),
        _buildPanel(FilePanelSide.right),
      ],
    );
  }

  // ── Одна панель (общая сборка для двух режимов) ────────────────────────

  Widget _buildPanel(FilePanelSide side) {
    final path = side == FilePanelSide.left ? _left : _right;
    return FilePanel(
      key: ValueKey('file-panel-$side'),
      alias: path.$1,
      relPath: path.$2,
      // folderValue — значение кода 21 задачи. Менеджер его не знает
      // (пути панелей могут свободно уходить от стартовой папки);
      // используем сами панельные координаты — normalizeFileKey всё
      // равно даст канонический «алиас/путь/имя».
      folderValue: path.$2.isEmpty ? path.$1 : '${path.$1}/${path.$2}',
      favorites: widget.favorites,
      anchor: widget.anchor,
      active: _activeSide == side,
      onActivated: () => _activate(side),
      onToggleFavorite: (alias, relPath) =>
          widget.onToggleFavorite(side, alias, relPath),
      onPathChanged: (alias, relPath) =>
          _handlePathChanged(side, alias, relPath),
      onFolderChanged: (alias, folderRel) =>
          _handleFolderChanged(side, alias, folderRel),
      onToggleAnchor: widget.onToggleAnchor,
      onRefresh: _refreshPanels,
    );
  }
}