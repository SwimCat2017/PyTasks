// ─────────────────────────────────────────────────────────────────────────
// create_location.dart — куда добавлять задачи: корень, дети или ниже
//
// Общее «куда» для двух сценариев:
//   • пакетное создание задач из списка (batch_create_dialog);
//   • будущее перемещение задач через меню (node_picker_dialog).
//
// Три варианта:
//   • в корень (в конец списка корневых задач);
//   • детьми задачи (в конец её детей);
//   • ниже задачи (сразу после неё, среди её братьев).
//
// label — короткая подпись для показа в интерфейсе («В корне»,
// «Детьми „Купить хлеб“», «После „Купить хлеб“»). Считается при
// создании, не хранится в базе.
// ─────────────────────────────────────────────────────────────────────────

/// Три режима добавления — детьми, ниже, в корень.
enum CreateMode { asChild, below, root }

/// Куда добавить задачи: режим + опорная задача.
class CreateLocation {
  const CreateLocation({
    required this.mode,
    this.anchorTaskId,
    required this.label,
  });

  /// Режим добавления.
  final CreateMode mode;

  /// id опорной задачи; null для режима «в корень» и для «детей корня».
  final int? anchorTaskId;

  /// Подпись для UI.
  final String label;

  /// «В корень, в конец».
  static const root = CreateLocation(
    mode: CreateMode.root,
    label: 'В корень (в конец)',
  );

  @override
  bool operator ==(Object other) =>
      other is CreateLocation &&
      other.mode == mode &&
      other.anchorTaskId == anchorTaskId;

  @override
  int get hashCode => Object.hash(mode, anchorTaskId);

  @override
  String toString() => 'CreateLocation($mode, anchor=$anchorTaskId)';
}

/// Короткая подпись задачи для UI: пустая → «(без названия)»,
/// длинная → обрезать до 40 символов с многоточием. Одна функция —
/// чтобы метки в диалоге выбора и в восстановленной локации
/// совпадали.
String shortTaskTitle(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return '(без названия)';
  return t.length > 40 ? '${t.substring(0, 40)}…' : t;
}