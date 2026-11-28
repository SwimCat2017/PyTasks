// ─────────────────────────────────────────────────────────────────────────
// review_editor_history.dart — локальная отмена/повтор редактора обзора
//
// Это НЕ общий UndoManager и не op_journal: история живёт только в
// редакторе обзора и умирает вместе с экраном. В базе обзор меняется
// одним сохранением, поэтому поштучная отмена правок черновика в
// дневнике бессмысленна.
//
// Шаг истории — снимок ВСЕГО черновика (дата, тип, блоки по порядку,
// выделение, признак «выделен» у блока). Действие «добавить/удалить/
// перенести блок, поставить оценку, сохранить текст, переключить
// признак» сначала запоминает текущий снимок, а отмена возвращает
// последний запомненный. Правка текста живёт одним шагом: снимок берётся
// при входе в правку, а не на каждый символ.
// ─────────────────────────────────────────────────────────────────────────

/// Снимок одного блока черновика: вид, uuid существующего блока, текст,
/// звёзды и признак «выделен». Для текстового блока значим [value], для
/// оценки — [rating], для «Прогноза» — [value] с закодированными полями
/// (оба текста, срок, процент: см. review_forecast.dart).
class ReviewEditorBlockSnapshot {
  const ReviewEditorBlockSnapshot({
    required this.kind,
    this.uuid,
    this.value = '',
    this.rating = 0,
    this.selected = false,
  });

  final String kind;
  final String? uuid;
  final String value;
  final int rating;
  final bool selected;

  bool sameAs(ReviewEditorBlockSnapshot other) =>
      kind == other.kind &&
      uuid == other.uuid &&
      value == other.value &&
      rating == other.rating &&
      selected == other.selected;
}

/// Снимок черновика обзора целиком.
class ReviewEditorSnapshot {
  ReviewEditorSnapshot({
    required this.date,
    required this.typeUuid,
    required this.blocks,
    this.selectedBlock,
  });

  /// Дата обзора; сравнивается по нормализованным год/месяц/день.
  final DateTime date;

  /// uuid типа строкой: снимки сравниваются, а байты сравнивать неудобно.
  final String? typeUuid;

  final List<ReviewEditorBlockSnapshot> blocks;

  /// Выделенный блок на момент снимка. Восстанавливается вместе с
  /// содержимым: после отмены удаления выделение возвращается на место.
  final int? selectedBlock;

  bool sameAs(ReviewEditorSnapshot other) {
    if (typeUuid != other.typeUuid) return false;
    if (selectedBlock != other.selectedBlock) return false;
    if (date.year != other.date.year ||
        date.month != other.date.month ||
        date.day != other.date.day) {
      return false;
    }
    if (blocks.length != other.blocks.length) return false;
    for (var i = 0; i < blocks.length; i++) {
      if (!blocks[i].sameAs(other.blocks[i])) return false;
    }
    return true;
  }
}

/// Две стопки редактора: «что отменить» и «что повторить». Новое
/// действие выбрасывает стопку повтора целиком (как в общем менеджере).
class ReviewEditorHistory {
  final List<ReviewEditorSnapshot> _undo = [];
  final List<ReviewEditorSnapshot> _redo = [];

  int get undoDepth => _undo.length;
  int get redoDepth => _redo.length;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Запомнить шаг, только если черновик действительно изменился:
  /// выбор того же типа/даты и повторный тап по той же звезде шага не
  /// создают.
  void pushIfChanged(ReviewEditorSnapshot before, ReviewEditorSnapshot after) {
    if (before.sameAs(after)) return;
    _undo.add(before);
    _redo.clear();
  }

  /// Шаг назад: [current] уходит в стопку повтора, возвращается снимок
  /// «до действия». null — отменять нечего.
  ReviewEditorSnapshot? undo(ReviewEditorSnapshot current) {
    if (_undo.isEmpty) return null;
    _redo.add(current);
    return _undo.removeLast();
  }

  /// Шаг вперёд: [current] возвращается в стопку отмены, возвращается
  /// снимок «после отменённого действия». null — повторять нечего.
  ReviewEditorSnapshot? redo(ReviewEditorSnapshot current) {
    if (_redo.isEmpty) return null;
    _undo.add(current);
    return _redo.removeLast();
  }
}
