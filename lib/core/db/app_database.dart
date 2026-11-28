// ─────────────────────────────────────────────────────────────────────────
// app_database.dart — база данных: таблицы и первичная настройка
//
// База — картотека из нескольких таблиц, как листы в Excel:
//   notes            — задачи (дерево: у каждой есть «родитель»).
//   field_dictionary — справочник «код параметра → имя». В данных храним
//                       только числа, имена живут только здесь.
//   note_attributes  — редкие свойства задач (вид, прогресс...) по кодам.
//   op_journal       — «дневник» каждого действия (отмена и синхронизация).
//   settings         — мелкие настройки; среди них — настройки вида.
//   note_completions — история выполнений для будущих привычек.
//   folder_aliases   — алиасы внешних папок (пути — в settings).
//   files_states     — состояние внешних файлов: книги сегодня, дальше
//                       картинки, видео, музыка, схемы. Позиция чтения,
//                       оценка, правленное название, описание. Не задачи:
//                       своего места в дереве заметок у файлов нет.
//   drawing_previews — превьюшки рисунков заметок (PNG). Сцена рисунка —
//                       параметр заметки (код 22), PNG — производное:
//                       кэш фоновой записи, без дневника и отмены.
//   calendar_layers  — слои календаря программы (оформление + приоритет).
//   calendar_entries — даты слоя (+ название праздника, nullable).
//                       Правки слоёв — настройка программы, не действие:
//                       в дневник отмены не пишутся.
//   review_types     — типы обзоров программы (Прогноз, День, ...): имя и
//                       место в списке. Засеваются при открытии базы.
//   review_headings  — заголовки разделов обзоров: имя, порядок, мягкое
//                       удаление. Блок обзора хранит uuid заголовка.
//   reviews          — обзоры: тип + дата (без времени), плоский список.
//                       Пара «тип + дата» уникальна среди живых обзоров.
//   review_blocks    — структурные блоки обзора: тип блока + значение,
//                       порядок — строковым ключом (как у задач),
//                       признак «выделен» — отдельным полем.
//
// Таблицы описаны на Dart, а build_runner по описанию создаёт
// вспомогательный файл app_database.g.dart. Его не редактируем руками.
// ─────────────────────────────────────────────────────────────────────────

import 'package:drift/drift.dart';

import '../id/id_codec.dart';
import '../view/view_elements.dart'; // коды полей вида — для засева словаря

part 'app_database.g.dart';

// ── Коды параметров ─────────────────────────────────────────────────────────

class FieldCodes {
  static const int color = 1; // цвет заметки
  static const int icon = 2; // иконка
  // номер 3 когда-то занимал «закреплено» — убрали; номера не используем
  // повторно, пробелы — норма.
  static const int deadline = 4; // срок
  // Данные прогресса: тип, цель, текущее значение. Сам прогресс появится
  // позже, с типами задач; коды заложим в словарь сейчас.
  static const int progressType = 12;
  static const int progressGoal = 13;
  static const int progressValue = 14;
  static const int collapsed = 15; // папка свернута ('1' в note_attributes)
  static const int recurrenceRule = 17; // JSON-список правил повторения
  static const int habitConfig = 18; // JSON-конфиг привычки
  static const int hideLaterOn = 19; // «скрывать дальние» включено ('1'/'0')
  static const int hideLaterDays = 20; // «скрывать дальние»: дней N
  static const int externalFolder = 21; // внешняя папка: «алиас» или «алиас/подпапка»
  static const int drawing = 22; // рисунок: сцена markdraw (.markdraw-текст)
  // Медиа (Phase 1, коды только данные, миграция схемы не нужна):
  //   23 — задача-галерея: '1' = включено. Папка задаётся кодом 21.
  //   24 — закреплённые файлы задачи («Закреплено»), JSON-массив
  //        [{"alias": "...", "relPath": "..."}]. Ставится/снимается
  //        скрепкой в файловом менеджере и галереях; он же — превью
  //        строки списка.
  //   25 — переопределения превью в списке: JSON
  //        {"cols"?, "rows"?, "height"?, "showInList"?}. Нет строки —
  //        берём глобальные настройки media.*.
  //   26 — путь ЛЕВОЙ панели файлового менеджера: «алиас/путь/файл»
  //        или «алиас/путь/папка». Восстанавливает положение панели.
  //   27 — путь ПРАВОЙ панели — то же самое для правой.
  static const int mediaGallery = 23;
  static const int mediaAttachments = 24;
  static const int mediaPreview = 25;
  static const int filePanelLeft = 26;
  static const int filePanelRight = 27;
  //   28 — рисунок закреплён скрепкой: '1' = показывать в списке задач
  //        первым, перед закреплёнными файлами и галереей. Строки нет —
  //        рисунок в списке не показываем. Ставится скрепкой на рисунке
  //        в редакторе задачи.
  static const int drawingPinned = 28;
  //   29 — настройки календаря задачи (JSON): режим, «периодов назад/
  //        вперёд», список выбранных слоёв в порядке приоритета. Сами
  //        слои и их записи — в таблицах calendar_layers/calendar_entries.
  static const int calendar = 29;
  //   30 — секундомер/таймер задачи (JSON): включён ли ('on'), режим
  //        ('stopwatch'/'timer') и целевое значение таймера в секундах
  //        ('target'). Сам отсчёт — сеансовое состояние
  //        (state/task_timers.dart), в базе его нет.
  static const int timer = 30;
  //   31..35 — переопределения «Вид» у задачи (см. ViewFieldCodes).
  //   36 — «Действие по умолчанию» задачи: 'openPinned' (открыть первый
  //        файл общего списка «закреплено + медиа») или 'timer'
  //        (пуск/пауза секундомера/таймера). Строки нет — «ничего»:
  //        кнопки быстрого действия у задачи нет.
  static const int defaultAction = 36;
}

/// Типы действий для «дневника» (op_journal).
class OpTypes {
  static const String create = 'create'; // создали задачу
  static const String update = 'update'; // изменили
  static const String delete = 'delete'; // удалили (мягко)
  static const String restore = 'restore'; // вернули после удаления
  static const String move = 'move'; // переместили в другое место дерева

  /// Изменение параметра задачи (note_attributes): «было/стало», где
  /// значение может быть null — нет строки (наследовать). Для отмены
  /// настроек вида — вступит в силу в шаге 2б.
  static const String attr = 'attr';
  static const String check = 'check'; // отметили «выполнено»
  static const String uncheck = 'uncheck'; // сняли отметку

  static const String habitMark = 'habitMark'; // отметка привычки
  static const String habitUnmark = 'habitUnmark'; // снятие отметки

  /// Обзор: создан / сохранён / удалён / восстановлен. Одно СОХРАНЕНИЕ
  /// обзора = одна строка дневника (reviewUpdate) с полным состоянием
  /// «было/стало», сколько бы правок ни было сделано до нажатия
  /// «сохранить». Поэтому один Ctrl+Z отменяет всё сохранение целиком.
  static const String reviewCreate = 'reviewCreate';
  static const String reviewUpdate = 'reviewUpdate';
  static const String reviewDelete = 'reviewDelete';
  static const String reviewRestore = 'reviewRestore';

  /// Оценка внешнего файла звёздами (files_states.rating): «было/стало».
  /// Осознанное действие — отменяется и синхронизируется, как всё.
  /// Позиция чтения сюда НЕ пишется: она «фоновая» (см. files_state_store).
  static const String fileRating = 'fileRating';

  /// Правленное название внешнего файла (files_states.title): «было/стало»
  /// (null — показывать имя файла).
  static const String fileTitle = 'fileTitle';

  /// Описание внешнего файла (files_states.description): «было/стало»
  /// (null — описания нет). Осознанное действие, как оценка и название.
  static const String fileDescription = 'fileDescription';

  static const int recurrenceRule = 17; // JSON-правило повторения
}

// ── Описания таблиц ─────────────────────────────────────────────────────────

/// Задачи (папка — тоже задача, просто без текста).
class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();
  BlobColumn get uuid => blob()();
  IntColumn get parentId => integer().nullable()();
  TextColumn get sortKey => text().withDefault(const Constant('V'))();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get content => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// Когда задача выполнена. null — не выполнена. Дата, а не «да/нет»:
  /// знание «когда» полезнее (для привычек — история выполнений).
  DateTimeColumn get doneAt => dateTime().nullable()();

  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  List<Set<Column>> get uniqueKeys => [
    {uuid},
  ];
}

/// Справочник кодов: «код → имя → тип значения».
class FieldDictionary extends Table {
  IntColumn get code => integer()();
  TextColumn get name => text()();
  TextColumn get valueType => text()();

  @override
  Set<Column> get primaryKey => {code};
}

/// Редкие свойства задач: задача + код параметра + значение (текстом).
class NoteAttributes extends Table {
  IntColumn get noteId => integer()();
  IntColumn get fieldCode => integer()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {noteId, fieldCode};
}

/// «Дневник» операций. Каждое действие пишется сюда В ТОЙ ЖЕ транзакции,
/// что и само изменение (транзакция = «всё или ничего»).
class OpJournal extends Table {
  IntColumn get seq => integer().autoIncrement()();
  BlobColumn get deviceId => blob()();
  TextColumn get opType => text()();
  BlobColumn get entityUuid => blob()();
  TextColumn get payload => text().withDefault(const Constant('{}'))();
  TextColumn get txId => text()();
  DateTimeColumn get createdAt => dateTime()();
}

/// Простые настройки «ключ → значение». Среди них — настройки вида
/// с ключами вида 'view.<код>' (см. view_store.dart) и настройки
/// читалки 'reader.font' / 'reader.bionic' (см. files_state_store.dart).
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// История выполнений для периодических задач (привычек).
/// «Сколько раз» = число строк, «выполнено сегодня» = есть строка за
/// сегодня. Повтор в тот же день разрешён (привычка «вода 8 раз» —
/// восемь строк). Синхронизация выполнений пойдёт через дневник,
/// как и всё остальное.
class NoteCompletions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get noteId => integer()(); // внутренний номер задачи
  DateTimeColumn get doneAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();

  /// Закодированное значение отметки: 1 = пропуск, 2 = «да»,
  /// numeric-привычки — значение × 1000.
  IntColumn get value => integer()();

  /// Дата, ЗА КОТОРУЮ отметка (может быть в прошлом — задним числом);
  /// без времени, хранится как ISO-дата.
  TextColumn get deadlineDate => text()();
}

/// Алиасы внешних папок: короткое имя («project») вместо полного пути
/// на диске. ПУТЬ тут не хранится: он свой на каждом устройстве и живёт
/// в settings ключом 'alias.path.<имя>' — синхронизации не подлежит.
/// Сам алиас — идентичность: с базой он путешествует между устройствами,
/// путь каждое устройство подставляет свой. Переименование запрещено:
/// на имя будут ссылаться задачи.
///
/// DataClassName: без подсказки drift образовал бы класс строки
/// «FolderAliase» — он просто отрезает последнее «s» (Notes→Note),
/// а у «aliases» это даёт бессмыслицу. Задаём имя явно.
@DataClassName('FolderAlias')
class FolderAliases extends Table {
  TextColumn get name => text()();

  /// Задел на будущее: включать/выключать алиас, не удаляя.
  /// В Э1 не используется — всегда включён.
  BoolColumn get isEnabled => boolean().withDefault(const Constant(true))();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// Имя — ключ алиаса, как key у settings: алиас и ЕСТЬ его имя.
  @override
  Set<Column> get primaryKey => {name};
}

/// Состояние внешних файлов — любого типа: книги, картинки, pdf, прочее.
/// Одна строка — один файл.
///
/// ИДЕНТИЧНОСТЬ файла — fileHash, ОТПЕЧАТОК содержимого (размер + SHA-256
/// головы 64 КБ, FileFingerprint.key): файл переехал или скопирован —
/// состояние находится по отпечатку (файл «тот же», где бы ни
/// лежал). Одинаковых книг несколько — состояние ОДНО: строка следует
/// за последним открытым экземпляром, название и оценка — одни на все
/// копии (согласовано: «последнее найденное»).
///
/// fileKey («алиас/подпуть/имя.txt») — первичный ключ, но по смыслу
/// ИНФОРМАЦИОННЫЙ: последний известный путь файла. Файл может переехать —
/// ключ обновится при следующем открытии.
///
/// Описание — своими словами (null — нет). Рейтинг — отдельное поле
/// (звёзды 0–5). Позиция чтения, кэш доли прочитанного и момент
/// обновления — в stateJson:
///   {"pos": <символ с начала>, "frac": <0..1>, "upd": "<ISO-дата>"}
///
/// Синхронизация: оценка и название ездят через op_journal (журнал
/// переносим на другое устройство и применяем). Позиция — ЛОКАЛЬНАЯ:
/// на каждом устройстве читают своё (в журнал не пишется).
@DataClassName('FileState')
class FilesStates extends Table {
  TextColumn get fileKey => text()();

  /// Отпечаток файла «размер:hex» (FileFingerprint.key) — кто есть кто.
  /// Индекс по нему: открытие ищет состояние по отпечатку, а не по пути.
  TextColumn get fileHash => text()();

  /// Правленное пользователем название; null — показываем имя файла.
  TextColumn get title => text().nullable()();

  /// Описание файла своими словами (о книге — заметка читателя);
  /// null — описания нет.
  TextColumn get description => text().nullable()();

  /// Оценка звёздами 0–5 (0 — не оценивалась).
  IntColumn get rating => integer().withDefault(const Constant(0))();

  /// Позиция чтения и кэши — JSON (см. класс выше).
  TextColumn get stateJson => text().withDefault(const Constant('{}'))();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {fileKey};
}

/// Превьюшки рисунков заметок (PNG-кэш). Сцена рисунка — параметр
/// заметки (note_attributes, код 22): синхронизируется через дневник
/// и отменяется, как любое свойство. PNG же — ПРОИЗВОДНОЕ от сцены:
/// в любую секунду пересоздаётся из неё. Поэтому живёт отдельно и
/// пишется фоном (как позиция чтения книги) — без дневника, без
/// отмены. Понадобится позже — превьюшка в строке списка.
///
/// Ключ — uuid заметки («паспорт», путешествует с базой), а не
/// внутренний id: при переносе базы id меняются, uuid — нет.
/// Рисунка нет — строки нет: пустой кэш не храним.
class DrawingPreviews extends Table {
  BlobColumn get noteUuid => blob()();

  /// PNG-картинка сцены рисунка.
  BlobColumn get png => blob()();

  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {noteUuid};
}

/// Слои календаря — программа целиком, не задача. Один слой — «набор
/// дат» с оформлением: производственный календарь, праздники, отпуска.
///
/// У задач своих копий нет: задача хранит в своих параметрах (код 29)
/// СПИСОК выбранных слоёв в порядке приоритета (верхний важнее).
///
/// ИДЕНТИЧНОСТЬ — uuid (как у заметок): в списке слоёв задачи лежат
/// base32-строки, а не внутренние id — при переносе базы внутренние
/// номера меняются, uuid — нет. Слой удалили — задачи, которые на него
/// ссылались, просто его больше не видят (ссылки не чистим).
///
/// Правки слоёв в дневник отмены НЕ пишутся: это настройка программы,
/// как отклонения вида. Поэтому же нет ни version, ни deletedAt.
///
/// Цвета — hex-строки '#RRGGBB' из палитры AppAppearance (5 цветов).
/// null у цвета — «слой это свойство не задаёт»: тогда на ячейке
/// действует значение слоя пониже (так и накапливаются атрибуты).
@DataClassName('CalendarLayerRow')
class CalendarLayers extends Table {
  IntColumn get id => integer().autoIncrement()();
  BlobColumn get uuid => blob()();
  TextColumn get name => text().withDefault(const Constant(''))();

  /// Строковый ключ порядка — порядок слоёв в настройках программы.
  /// В задачах свой порядок (в списке слоёв задачи).
  TextColumn get sortKey => text().withDefault(const Constant('V'))();

  BoolColumn get bold => boolean().withDefault(const Constant(false))();
  TextColumn get textColor => text().nullable()();

  /// Заливка фона ячейки. null — заливки нет (значение не задано).
  TextColumn get backgroundColor => text().nullable()();

  /// false — слой задаёт атрибуты оформления ячейки (жирность, цвет
  /// числа, фон). true — слой рисует значок и в атрибутах оформления
  /// не участвует (только в значках).
  BoolColumn get showAsBadge => boolean().withDefault(const Constant(false))();

  /// Код иконки значка (см. ui/calendar/calendar_icons.dart).
  TextColumn get icon => text().withDefault(const Constant('circle'))();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {uuid},
  ];
}

/// Записи содержимого слоя: дата + название праздника/события (nullable).
///
/// Одинаковые даты в одном слое — НОРМА (два праздника в один день):
/// это разные строки, они не схлопываются. Название в этом этапе в
/// календаре не показывается — только хранится (и уходит в экспорт).
///
/// Дата — текст 'ГГГГ-ММ-ДД' без времени (как deadline_date у отметок
/// привычек): часовые пояса не учитываем, сравниваем строки — они
/// сортируются как даты. Диапазон «с даты по дату» — сравнение строк.
@DataClassName('CalendarEntryRow')
class CalendarEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  BlobColumn get layerUuid => blob()();
  TextColumn get date => text()();
  TextColumn get title => text().nullable()();
}

/// Типы обзоров — настройка программы, как слои календаря. Порядок —
/// строковый ключ (те же буквы, что у задач): сортировка и перестановка
/// без перенумерации. Сейчас список фиксирован и засевается при
/// открытии базы (см. AppDatabase._seedReviewTypes), но таблица готова
/// к добавлению, переименованию и удалению типов: uuid — идентичность
/// (на неё ссылаются обзоры), deletedAt — мягкое удаление (обзоры
/// удалённого типа продолжают показывать его имя).
///
/// В дневник отмены правки типов НЕ пишутся: это настройка программы.
@DataClassName('ReviewType')
class ReviewTypes extends Table {
  IntColumn get id => integer().autoIncrement()();
  BlobColumn get uuid => blob()();
  TextColumn get name => text().withDefault(const Constant(''))();

  /// Строковый ключ порядка — место типа в списке обзоров. Чем меньше
  /// строка, тем выше тип: в рамках одной даты обзоры идут в этом
  /// порядке.
  TextColumn get sortKey => text().withDefault(const Constant('V'))();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {uuid},
  ];
}

/// Заголовки разделов обзоров — настройка программы, как типы обзоров.
/// В блоках обзора хранится uuid заголовка: переименование строки здесь
/// сразу меняет название во всех обзорах, где блок на неё ссылается.
///
/// uuid — идентичность (не видна пользователю), sortKey — место в списке
/// (те же буквы, что у задач), deletedAt — мягкое удаление. Отдельная
/// таблица, чтобы позже добавлять к заголовкам новые свойства, не меняя
/// формат блоков.
@DataClassName('ReviewHeading')
class ReviewHeadings extends Table {
  IntColumn get id => integer().autoIncrement()();
  BlobColumn get uuid => blob()();
  TextColumn get name => text().withDefault(const Constant(''))();
  TextColumn get sortKey => text().withDefault(const Constant('V'))();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {uuid},
  ];
}

/// Обзор: плоский список (не дерево). Одна запись = тип + дата.
///
/// Дата — текст 'ГГГГ-ММ-ДД' без времени (как deadline_date у отметок
/// привычек и date у слоёв календаря): часовые пояса не учитываем,
/// сравниваем строки — они сортируются как даты. Новые обзоры — сверху.
///
/// Пара «тип + дата» уникальна среди ЖИВЫХ обзоров: повтор запрещён
/// (частичный уникальный индекс в базе + понятная ошибка в репозитории).
/// Мягко удалённый обзор паре не мешает.
@DataClassName('Review')
class Reviews extends Table {
  IntColumn get id => integer().autoIncrement()();
  BlobColumn get uuid => blob()();

  /// uuid типа обзора (review_types.uuid), а не внутренний id: при
  /// переносе базы внутренние номера меняются, uuid — нет.
  BlobColumn get typeUuid => blob()();

  TextColumn get date => text()();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  List<Set<Column>> get uniqueKeys => [
    {uuid},
  ];
}

/// Структурный блок обзора — аналог свойств задачи. Тип блока хранится
/// текстом (kind), значение — текстом: новый тип блока не требует
/// изменения схемы. Сейчас типов четыре: 'text' (строка), 'rating'
/// (целое 1–5), 'heading' (uuid заголовка из review_headings) и
/// 'forecast' (JSON: два текста, срок и процент «Сделано»). Порядок
/// блоков — строковый ключ, как у задач.
///
/// У блока есть свой uuid — им редактор различает строки при
/// сохранении (переиспользует существующие блоки, а не пересоздаёт).
///
/// selected — признак «Выделен / Не выделен» (по умолчанию не выделен).
/// Это свойство пользователя, сохраняется вместе с блоком и попадает в
/// снимок отмены.
@DataClassName('ReviewBlock')
class ReviewBlocks extends Table {
  IntColumn get id => integer().autoIncrement()();
  BlobColumn get uuid => blob()();
  BlobColumn get reviewUuid => blob()();
  TextColumn get kind => text()();
  TextColumn get value => text().withDefault(const Constant(''))();
  TextColumn get sortKey => text().withDefault(const Constant('V'))();
  BoolColumn get selected => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {uuid},
  ];
}

// ── Сама база ───────────────────────────────────────────────────────────────

@DriftDatabase(
  tables: [
    Notes,
    FieldDictionary,
    NoteAttributes,
    OpJournal,
    Settings,
    NoteCompletions,
    FolderAliases,
    FilesStates,
    DrawingPreviews,
    CalendarLayers,
    CalendarEntries,
    ReviewTypes,
    ReviewHeadings,
    Reviews,
    ReviewBlocks,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(QueryExecutor executor) : super(executor);

  /// Номер версии схемы. Изменили таблицы — увеличили и описали в
  /// migration, как старую базу перевести на новый лад без потери данных.
  @override
  int get schemaVersion => 10;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    // onCreate — один раз, при создании новой базы.
    onCreate: (m) async {
      await m.createAll();

      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_notes_parent ON notes(parent_id)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_ops_entity ON op_journal(entity_uuid)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_completions_note '
        'ON note_completions(note_id)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_files_hash ON files_states(file_hash)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_calendar_entries '
        'ON calendar_entries(layer_uuid, date)',
      );
      // Пара «тип + дата» уникальна только среди живых обзоров:
      // частичный индекс (SQLite) не мешает мягко удалённым.
      await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_reviews_type_date '
        'ON reviews(type_uuid, date) WHERE deleted_at IS NULL',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_review_blocks_review '
        'ON review_blocks(review_uuid, sort_key)',
      );
    },

    // onUpgrade — при открытии СТАРОЙ базы с меньшим номером версии.
    // Здесь — перевод с v1 на v2: новое поле и новая таблица.
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        // v1 → v2: поле «выполнено» + таблица истории выполнений.
        await m.addColumn(notes, notes.doneAt);
        await m.createTable(noteCompletions);
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_completions_note '
          'ON note_completions(note_id)',
        );
      }
      if (from < 4) {
        // v3 → v4: алиасы внешних папок. Пути — в settings, не в таблице.
        await m.createTable(folderAliases);
      }
      if (from < 5) {
        // v4 → v5: состояние внешних файлов (книги). В v4 таблицы файлов
        // НЕ было — v4 добавила только алиасы; это её продолжение.
        // Ключ — нормализованный путь, идентичность — хэш содержимого.
        await m.createTable(filesStates);
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_files_hash '
          'ON files_states(file_hash)',
        );
      }
      if (from >= 5 && from < 6) {
        // v5 → v6: описание внешнего файла. Нижний порог обязателен:
        // базы старше v5 получают таблицу ЦЕЛИКОМ по текущей схеме
        // (ветка выше) — колонка уже на месте, addColumn наткнулся бы
        // на дубликат.
        await m.addColumn(filesStates, filesStates.description);
      }
      if (from < 7) {
        // v6 → v7: превьюшки рисунков (PNG-кэш). Таблица новая: баз
        // любого возраста её не имеет, createTable безопасен всем —
        // нижний порог, как у v5 → v6, не нужен.
        await m.createTable(drawingPreviews);
      }
      if (from < 8) {
        // v7 → v8: календарь программы — слои и их записи (даты).
        // Таблицы новые, баз любого возраста нет: нижний порог не нужен.
        await m.createTable(calendarLayers);
        await m.createTable(calendarEntries);
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_calendar_entries '
          'ON calendar_entries(layer_uuid, date)',
        );
      }
      if (from < 9) {
        // v8 → v9: обзоры — типы, обзоры и их структурные блоки.
        // Таблицы новые, баз любого возраста нет: нижний порог не нужен.
        // Типы засеваются при каждом открытии (beforeOpen), не здесь.
        await m.createTable(reviewTypes);
        await m.createTable(reviews);
        await m.createTable(reviewBlocks);
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS idx_reviews_type_date '
          'ON reviews(type_uuid, date) WHERE deleted_at IS NULL',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_review_blocks_review '
          'ON review_blocks(review_uuid, sort_key)',
        );
      }
      if (from < 10) {
        // v9 → v10: заголовки разделов обзоров + признак «выделен» у
        // блока. Таблица review_headings новая для баз любого возраста.
        // Колонку selected добавляем только базе v9: более старые базы
        // получают review_blocks целиком по текущей схеме (ветка выше),
        // и addColumn наткнулся бы на дубликат.
        await m.createTable(reviewHeadings);
        if (from >= 9) {
          await m.addColumn(reviewBlocks, reviewBlocks.selected);
        }
      }
    },

    // beforeOpen — при каждом открытии базы.
    beforeOpen: (details) async {
      await customStatement('PRAGMA journal_mode = WAL;');
      await _ensureDeviceId();
      await _seedFieldDictionary(); // справочник — данные, не схема:
      // досеваем при каждом открытии, новые коды попадают
      // в старые базы без миграции версии (insertOrIgnore дёшев)
      await _seedReviewTypes(); // фиксированный список типов обзоров —
      // тоже данные: insertOrIgnore не трогает переименованные строки
    },
  );

  // ── Паспортный номер устройства ─────────────────────────────────────────

  static const String _deviceIdKey = 'device_id';

  Future<void> _ensureDeviceId() async {
    final query = select(settings)..where((s) => s.key.equals(_deviceIdKey));
    final existing = await query.getSingleOrNull();
    if (existing != null) return; // уже есть — не трогаем

    await into(settings).insert(
      SettingsCompanion.insert(
        key: _deviceIdKey,
        value: bytesToBase32(newIdBytes()), // 26 знаков
      ),
    );
  }

  Future<String> deviceId() async {
    final query = select(settings)..where((s) => s.key.equals(_deviceIdKey));
    final row = await query.getSingle();
    return row.value;
  }

  // ── Заполнение словаря кодов ────────────────────────────────────────────

  /// Встроенные коды. Засеваются при создании базы и досеваются при
  /// миграции (insertOrIgnore — уже существующие не трогает).
  static const List<({int code, String name, String type})> _builtinFields = [
    (code: FieldCodes.color, name: 'Цвет', type: 'int'),
    (code: FieldCodes.icon, name: 'Иконка', type: 'text'),
    (code: FieldCodes.deadline, name: 'Срок', type: 'date'),
    // Параметры вида у отдельных задач (трёхпозиция: нет строки / '1' / '0').
    (code: ViewFieldCodes.showCheckbox, name: 'Вид: чекбокс', type: 'bool'),
    (code: ViewFieldCodes.showDeadline, name: 'Вид: срок', type: 'bool'),
    (code: ViewFieldCodes.showProgress, name: 'Вид: прогресс', type: 'bool'),
    (code: ViewFieldCodes.showTitle, name: 'Вид: заголовок', type: 'bool'),
    (
      code: ViewFieldCodes.showPreview,
      name: 'Вид: текст в списке',
      type: 'int',
    ),
    // Данные прогресса — на будущее.
    (code: FieldCodes.progressType, name: 'Тип прогресса', type: 'text'),
    (code: FieldCodes.progressGoal, name: 'Цель прогресса', type: 'text'),
    (code: FieldCodes.progressValue, name: 'Значение прогресса', type: 'text'),
    (code: FieldCodes.collapsed, name: 'Свернута', type: 'bool'),

    (code: ViewFieldCodes.showNote, name: 'Вид: примечание', type: 'bool'),
    // Разделы задачи — только переопределение у задачи (блок «Вид»).
    (code: ViewFieldCodes.showDrawing, name: 'Вид: рисунок', type: 'bool'),
    (code: ViewFieldCodes.showPinned, name: 'Вид: закреплено', type: 'bool'),
    (code: ViewFieldCodes.showMedia, name: 'Вид: медиа', type: 'bool'),
    (code: ViewFieldCodes.showCalendar, name: 'Вид: календарь', type: 'bool'),
    (code: ViewFieldCodes.showTimer, name: 'Вид: таймер', type: 'bool'),

    (code: FieldCodes.recurrenceRule, name: 'Правило повторения', type: 'json'),
    (code: FieldCodes.habitConfig, name: 'Конфиг привычки', type: 'json'),
    (code: FieldCodes.hideLaterOn, name: 'Скрывать дальние', type: 'bool'),
    (code: FieldCodes.hideLaterDays, name: 'Дальние: дней', type: 'int'),
    (code: FieldCodes.externalFolder, name: 'Внешняя папка', type: 'text'),
    (code: FieldCodes.drawing, name: 'Рисунок', type: 'text'),
    (code: FieldCodes.mediaGallery, name: 'Медиа-галерея', type: 'bool'),
    (code: FieldCodes.mediaAttachments, name: 'Закреплённые файлы', type: 'json'),
    (code: FieldCodes.mediaPreview, name: 'Медиа-превью', type: 'json'),
    (code: FieldCodes.filePanelLeft, name: 'Левая панель', type: 'text'),
    (code: FieldCodes.filePanelRight, name: 'Правая панель', type: 'text'),
    (code: FieldCodes.drawingPinned, name: 'Рисунок закреплён', type: 'bool'),
    (code: FieldCodes.calendar, name: 'Календарь задачи', type: 'json'),
    (code: FieldCodes.timer, name: 'Таймер/секундомер', type: 'json'),
    (
      code: FieldCodes.defaultAction,
      name: 'Действие по умолчанию',
      type: 'text',
    ),
  ];

  /// Встроенные типы обзоров: порядок — как в настройках программы
  /// (сверху вниз). UUID зашиты: ссылки обзоров (review_types.uuid) не
  /// должны ломаться при переносе базы на другое устройство. Ключи
  /// порядка — буквы того же алфавита, что у задач ('V' — середина).
  ///
  /// Список фиксирован только на этом этапе; архитектура (uuid, name,
  /// sortKey, deletedAt) готова к добавлению/переименованию/удалению.
  static const List<({String uuid, String name, String sortKey})>
  _builtinReviewTypes = [
    (
      uuid: '0193a000-0000-7000-8000-000000000001',
      name: 'Прогноз',
      sortKey: 'V',
    ),
    (
      uuid: '0193a000-0000-7000-8000-000000000002',
      name: 'День',
      sortKey: 'W',
    ),
    (
      uuid: '0193a000-0000-7000-8000-000000000003',
      name: 'Неделя',
      sortKey: 'X',
    ),
    (
      uuid: '0193a000-0000-7000-8000-000000000004',
      name: 'Месяц',
      sortKey: 'Y',
    ),
    (
      uuid: '0193a000-0000-7000-8000-000000000005',
      name: 'Год',
      sortKey: 'Z',
    ),
  ];

  Future<void> _seedReviewTypes() async {
    final now = DateTime.now();
    for (final t in _builtinReviewTypes) {
      await into(reviewTypes).insert(
        ReviewTypesCompanion.insert(
          uuid: uuidToBytes(t.uuid),
          name: Value(t.name),
          sortKey: Value(t.sortKey),
          createdAt: now,
          updatedAt: now,
        ),
        mode: InsertMode.insertOrIgnore,
      );
    }
  }

  Future<void> _seedFieldDictionary() async {
    for (final f in _builtinFields) {
      await into(fieldDictionary).insert(
        FieldDictionaryCompanion.insert(
          code: Value(f.code),
          name: f.name,
          valueType: f.type,
        ),
        mode: InsertMode.insertOrIgnore,
      );
    }
  }
}
