// ─────────────────────────────────────────────────────────────────────────
// view_elements.dart — реестр настраиваемых элементов интерфейса
//
// КАЖДЫЙ прячущийся элемент получает здесь кодовое имя, русское название
// для экрана настроек и значение «из коробки». Будущий экран
// «Настройки → Вид» построится по реестру автоматически: добавили
// элемент сюда — появилась строка в настройках.
//
// ДЕФОЛТЫ ЖИВУТ В КОДЕ (решено вместе), в базе — только отклонения:
// не менял настройку — строки в базе нет вовсе.
//
// ТРИ УРОВНЯ ПРИОРИТЕТА для элементов строки задачи:
//   1. параметр самой задачи (таблица note_attributes) — главный;
//   2. настройка программы по умолчанию (таблица settings);
//   3. дефолт из этого реестра.
// «Наследовать» = у задачи НЕТ своей строки в note_attributes.
// ─────────────────────────────────────────────────────────────────────────

/// Значения «да/нет», как они лежат в базе — и в settings, и в
/// note_attributes. Одна и та же строка означает одно и то же везде.
const String viewOn = '1';
const String viewOff = '0';

/// Количество строк текста заметки в списке — особые значения:
///   previewFull = -1 — показывать текст полностью (дефолт по договорённости);
///   previewHide =  0 — не показывать вообще;
///   1, 2, 3...       — показывать столько строк.
const int previewFull = -1;
const int previewHide = 0;

/// Коды переопределений вида в таблице note_attributes.
/// Нумерация продолжает коды полей базы: 1, 2, 4 заняты (цвет, иконка,
/// срок); 3, 5, 7 — отставленные коды (7 занимал ползунок перетаскивания,
/// удалённый в v4 драга). По правилу номера не используем повторно.
class ViewFieldCodes {
  static const int showCheckbox = 6; // чекбокс «выполнено»
  // код 7 — отставлен (был «ползунок перетаскивания»)
  static const int showDeadline = 8; // срок напоминания
  static const int showProgress = 9; // индикатор прогресса
  static const int showTitle = 10; // заголовок задачи
  static const int showPreview = 11; // текст заметки в списке
  static const int showNote = 16; // примечание (текст заметки) — v2
  // Разделы задачи (блок «Вид» редактора): только переопределение у
  // задачи, глобальных дефолтов в «Настройки → Вид» пока нет.
  static const int showDrawing = 31; // закреплённый рисунок (код 28)
  static const int showPinned = 32; // «Закреплено»: файлы (код 24)
  static const int showMedia = 33; // медиа папки-«Галереи» (код 23)
  static const int showCalendar = 34; // календарь задачи (код 29)
  static const int showTimer = 35; // таймер/секундомер (код 30)
}

/// Глобальный переключатель — настройка только программы в целом,
// у отдельных задач она не переопределяется.
class GlobalToggleElement {
  const GlobalToggleElement(this.code, this.name, this.defaultOn);

  final String code; // кодовое имя, например 'reviewsButton'
  final String name; // название для экрана настроек
  final bool defaultOn; // значение «из коробки»
}

/// Элемент строки задачи с выбором «показывать/скрыть». У него есть
/// глобальный дефолт И трёхпозиционное переопределение у каждой задачи:
/// нет строки — наследовать, '1' — показывать, '0' — скрыть.
class RowBoolElement {
  const RowBoolElement(this.code, this.name, this.defaultOn, this.fieldCode);

  final String code;
  final String name;
  final bool defaultOn;
  final int fieldCode; // код в note_attributes для переопределения
}

/// Текст заметки в списке: не «да/нет», а «сколько строк».
/// Значения: previewFull / previewHide / 1, 2, 3... У задачи — те же
/// значения либо «наследовать» (строки нет).
class RowPreviewElement {
  const RowPreviewElement(
    this.code,
    this.name,
    this.defaultLines,
    this.fieldCode,
  );

  final String code;
  final String name;
  final int defaultLines;
  final int fieldCode;
}

/// Реестр: все настраиваемые элементы программы в одном месте.
class ViewRegistry {
  ViewRegistry._(); // экземпляр не нужен — всё статическое

  /// Глобальные переключатели (только программа в целом).
  static const List<GlobalToggleElement> globals = [
    GlobalToggleElement('undoRedoButtons', 'Стрелки отмены и повтора', true),
    GlobalToggleElement(
      'deleteConfirm',
      'Спрашивать подтверждение при удалении',
      true,
    ),
    // Кнопка калькулятора в шапке списка задач. Только показ самой
    // кнопки: обзоры эта настройка не включает и не выключает (их
    // единственное место включения — удержание в калькуляторе), и
    // выключение калькулятора обзор не гасит. Код строки исторический
    // ('reviewsButton'): менять его — потерять сохранённые отклонения.
    // По умолчанию выключена (согласовано): поиск на её месте убран.
    GlobalToggleElement('reviewsButton', 'Кнопка калькулятора', false),
  ];

  /// Элементы строки задачи: показать/скрять. Порядок — как в строке
  /// и в редакторе (согласовано): Чекбокс, Заголовок, Примечание,
  /// Срок, Прогресс.
  static const List<RowBoolElement> rowBools = [
    RowBoolElement(
      'checkbox',
      'Чекбокс «выполнено»',
      true,
      ViewFieldCodes.showCheckbox,
    ),
    RowBoolElement('title', 'Заголовок задачи', true, ViewFieldCodes.showTitle),
    RowBoolElement('note', 'Примечание', true, ViewFieldCodes.showNote),
    RowBoolElement(
      'deadline',
      'Срок напоминания',
      true,
      ViewFieldCodes.showDeadline,
    ),
    RowBoolElement(
      'progress',
      'Индикатор прогресса',
      true,
      ViewFieldCodes.showProgress,
    ),
  ];

  /// Разделы задачи: прячутся только в строке дерева. В «Настройки → Вид»
  /// пока не выносятся — поэтому отдельный список: экран настроек
  /// перебирает один rowBools и о разделах не знает.
  /// Порядок — как в строке: рисунок, закреплённое, медиа, календарь,
  /// таймер.
  static const List<RowBoolElement> rowSections = [
    RowBoolElement('drawing', 'Рисунок', true, ViewFieldCodes.showDrawing),
    RowBoolElement('pinned', 'Закреплено', true, ViewFieldCodes.showPinned),
    RowBoolElement('media', 'Медиа', true, ViewFieldCodes.showMedia),
    RowBoolElement('calendar', 'Календарь', true, ViewFieldCodes.showCalendar),
    RowBoolElement('timer', 'Таймер', true, ViewFieldCodes.showTimer),
  ];

  /// Все переключатели у задачи: элементы строки и разделы задачи.
  /// Редактор (блок «Вид») и решатель ходят по этому списку.
  static const List<RowBoolElement> rowOverrides = [
    ...rowBools,
    ...rowSections,
  ];

  /// Текст заметки в списке: сколько строк.
  static const RowPreviewElement preview = RowPreviewElement(
    'preview',
    'Текст заметки в списке',
    previewFull,
    ViewFieldCodes.showPreview,
  );

  /// Поиск по коду. Опечатка в коде — ошибка сразу: лучше упасть громко
  /// при разработке, чем молча показать не то пользователю.
  static GlobalToggleElement global(String code) {
    for (final e in globals) {
      if (e.code == code) return e;
    }
    throw ArgumentError('Неизвестный глобальный элемент вида: "$code"');
  }

  static RowBoolElement rowBool(String code) {
    for (final e in rowOverrides) {
      if (e.code == code) return e;
    }
    throw ArgumentError('Неизвестный элемент строки вида: "$code"');
  }
}
