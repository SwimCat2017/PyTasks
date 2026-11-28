// ─────────────────────────────────────────────────────────────────────────
// debug_trace.dart — ВРЕМЕННАЯ трассировка для поимки зависания
//
// Ничего не решает: только печатает в консоль «кто, что, сколько мс».
// Формат строки:
//   [trace 12345ms] тег | сообщение — от старта приложения
//
// Как читать:
//   • строки идут до какого-то места и обрываются → поток встал ИМЕННО
//     там (следующая строка после паузы покажет, что происходило);
//   • тег tick печатается раз в секунду и содержит сводные счётчики
//     медиа: если тики идут, UI-поток жив, а время уходит в диске/генерации;
//     если тики пропали — UI-поток был занят (или стоял) всё это время;
//     sched=… transient=N frames=… — состояние планировщика Flutter:
//     transient>0 значит «жив хоть один frame-callback» (идёт анимация;
//     idle-задачи в это время не выполняются), frames=false — кадры
//     вообще не запрашиваются (окно скрыто/свёрнуто);
//   • тег frame — кадры, где UI-поток провёл ≥100 мс (сборка+раскладка+
//     отрисовка) или растр ≥100 мс.
//
// Что показывают счётчики медиа (строка «медиа:» в тике):
//   • кэш: чтение hit/miss и общее время — вызов из кэша;
//   • кэш: запись ok/повтор/ошибок — непосредственно кэширование и
//     многократная запись одного и того же;
//   • генерация: очередь/запусков/дублей/ожидание/работа — сколько
//     тумбнейлов реально генерится и сколько ждут в единственной очереди;
//   • обрезка — фоновая уборка кэша (её обход может занимать минуты);
//   • превью/головы — листинг папки для превью строки и чтение голов
//     файлов (пропорции).
//
// Общий поток (trace(...): state, home, tick, cache, gen, thumb, encode,
// exit, files, row, frame и т.п.) включается kTraceGeneralOn.
//
// Категории: traceCategory(TraceCategory.xxx, ...) печатают в тот же
// вывод, но включаются/выключаются отдельно и независимо от
// kTraceGeneralOn (свой переключатель). Строка категории:
//   [trace 12345ms] drag:start | id=4 title="…" …
//
// Выключить/убрать: kTraceGeneralOn = false, затем удалить файл и все
// вызовы trace(...) — они помечены комментарием «ВРЕМЕННО».
// ─────────────────────────────────────────────────────────────────────────

/// Включатель общего потока трассировки — всех trace(...), которые не
/// размечены категорией. false — этих строк нет вовсе, и сердцебиение
/// tick со счётчиками медиа тоже не запускается. Категории (ниже) от
/// него не зависят и включаются своим переключателем.
const bool kTraceGeneralOn = false;

/// Категория трассировки: включается/выключается по отдельности и
/// независимо от [kTraceGeneralOn]. Список расширяемый — новая категория это
/// новый элемент перечисления (и, при желании, значение по умолчанию
/// в [kTraceCategoriesOn]).
enum TraceCategory {
  /// Перетаскивание строк дерева задач: вызовы — state/app_state.dart
  /// (startDrag / _applyPlan / commitDrag / cancelDrag).
  drag,
}

/// Категории, включённые на старте. Пусто — все категории выключены.
/// Включить в работе: setTraceCategory(TraceCategory.drag, on: true).
/// Правка этого набора действует сразу, в том числе после hot reload
/// (см. пояснение у [_categoryOverrides]).
const Set<TraceCategory> kTraceCategoriesOn = <TraceCategory>{
  // TraceCategory.drag,
};

/// Переключения, сделанные в работе ([setTraceCategory]). Хранятся ТОЛЬКО
/// отличия от [kTraceCategoriesOn], а значение по умолчанию читается из
/// константы при каждой проверке.
///
/// Раньше здесь лежала копия набора (`final _categoriesOn = {...}`), и
/// после hot reload она оставалась старой: ленивый top-level final VM
/// повторно не инициализирует, поэтому включённая в исходнике категория
/// молчала до полного перезапуска приложения.
final Map<TraceCategory, bool> _categoryOverrides = <TraceCategory, bool>{};

/// Включена ли категория. Дешёвая проверка; [traceCategory] делает её
/// сам до сборки строки.
bool traceCategoryOn(TraceCategory category) =>
    _categoryOverrides[category] ?? kTraceCategoriesOn.contains(category);

/// Включить/выключить категорию. Не зависит ни от [kTraceGeneralOn], ни от
/// других категорий. Возврат к значению по умолчанию — тоже этой
/// функцией: сеттер запоминает только отличие от [kTraceCategoriesOn].
void setTraceCategory(TraceCategory category, {required bool on}) {
  if (on == kTraceCategoriesOn.contains(category)) {
    _categoryOverrides.remove(category);
  } else {
    _categoryOverrides[category] = on;
  }
}

/// Одна строка категории. [message] вызывается ТОЛЬКО если категория
/// включена: при выключенной строки не собираются вовсе (никакой сборки
/// ради последующего отбрасывания). Поэтому поля сообщения передавай
/// замыканием: () => 'dy=$dy …'.
void traceCategory(
  TraceCategory category,
  String tag,
  String Function() message,
) {
  if (!traceCategoryOn(category)) return;
  // ignore: avoid_print
  print('[trace ${traceNowMs()}ms] ${category.name}:$tag | ${message()}');
}

final Stopwatch _sinceStart = Stopwatch()..start();

/// Текущее время трассы, мс от старта приложения.
int traceNowMs() => _sinceStart.elapsedMilliseconds;

/// Одна строка трассы.
void trace(String tag, String message) {
  if (!kTraceGeneralOn) return;
  // ignore: avoid_print
  print('[trace ${traceNowMs()}ms] $tag | $message');
}

/// Сводные счётчики медиа за сеанс. Печатаются в тике (main.dart):
/// по ним видно, ЧТО именно растёт, пока «выход занимает десятки минут» —
/// чтения кэша, запись, генерация, ожидание очереди, обрезка.
final MediaTraceCounters mediaTrace = MediaTraceCounters();

class MediaTraceCounters {
  // Кэш: чтение.
  int readHit = 0;
  int readMiss = 0;
  int readMs = 0;

  // Кэш: запись.
  int saveOk = 0;
  int saveRepeat = 0;
  int saveFail = 0;
  int saveMs = 0;

  // Генерация тумбнейлов.
  int genQueued = 0;
  int genDone = 0;
  int genDup = 0; // тот же файл+корзина запущен повторно
  int genWaitMs = 0; // ожидание в очереди
  int genWorkMs = 0; // чтение + декод + кодирование + запись
  int genQueue = 0; // сейчас в очереди/в работе

  // Обрезка кэша (фоновая).
  int trimRuns = 0;
  int trimFiles = 0;
  int trimMs = 0;

  // Превью строки списка: листинг папки + сбор spec'ов.
  int previewLoads = 0;
  int previewLoadMs = 0;

  // Чтение голов файлов (пропорции для раскладки).
  int headReads = 0;
  int headHit = 0;
  int headMs = 0;

  String line() =>
      'кэш: чтение hit=$readHit miss=$readMiss ${readMs}мс; '
      'запись ok=$saveOk повтор=$saveRepeat ошибок=$saveFail ${saveMs}мс; '
      'генерация в очереди=$genQueue запусков=$genQueued дублей=$genDup '
      'готово=$genDone ожидание=${genWaitMs}мс работа=${genWorkMs}мс; '
      'обрезка=$trimRuns файлов=$trimFiles ${trimMs}мс; '
      'превью=$previewLoads ${previewLoadMs}мс; '
      'головы=$headReads hit=$headHit ${headMs}мс';
}
