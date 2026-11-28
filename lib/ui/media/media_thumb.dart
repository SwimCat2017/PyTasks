// ─────────────────────────────────────────────────────────────────────────
// media_thumb.dart — один тумбнейл: картинка / кадр видео / страница PDF /
// иконка типа
//
// Задача: показать ячейку в сетке превью. Кадр для всех типов, у которых он
// вообще есть, лежит в дисковом кэше (MediaCache) под своим kind:
//   • картинка — файл читаем и ужимаем (dart:ui + image/encodeJpg);
//   • видео — кадр снимает media_kit, ужимаем тем же путём; если человек
//     выбрал кадр-обложку в плеере (media_custom_previews.dart), кадр
//     берётся из неё, а не снимается на mediaVideoThumbSeconds;
//   • PDF — первая страница (pdfx) рендерится сразу в JPEG корзины;
//   • аудио кадра не имеет — иконка типа (обложки из метаданных в этой
//     итерации взять нечем);
//   • файл без превью (txt, документ) — иконка типа (txt — книга,
//     прочие — общий значок файла).
// В ячейке без превью (аудио и файл) иконка стоит в левом верхнем углу,
// чёрная; под ней название из свойств, иначе имя файла с расширением.
// Кегль подписи зависит от размера ячейки (крупнее ячейка — крупнее
// шрифт), базовый кегль — в AppAppearance
// (mediaThumbFallbackLabelBaseFontSize). Длинная подпись переносится и
// обрезается по ячейке.
// Сам рендер — media_thumb_frames.dart (плагины), решение «что рисовать» —
// mediaThumbPlanOf в media_thumb_source.dart.
//
// Качество (фаза 2 плана):
//   • размер запроса = ширина ячейки × devicePixelRatio, не больше 2048;
//   • кэш адресуется корзиной ширины (64/128/…/2048), а не «как вышло»:
//     крупная ячейка и полный экран получают свою корзину, а не первую
//     сгенерированную мелкую;
//   • нет своей корзины — сразу показываем ближайшую меньшую (без
//     апскейла) и догенерируем нужную в фоне; готовую подменяем через
//     gaplessPlayback, без «прыжка»;
//   • натуральный размер — предел: шире картинку не растягиваем.
//
// Фоновая генерация запускается следующим тиком event loop (Timer.run),
// а НЕ как idle-задача планировщика Flutter: idle-задачи не выполняются,
// пока в планировщике есть хоть один frame-callback (анимация, переход
// маршрута). Из-за этого очередь простаивала 16 с на выходе из редактора,
// хотя задачи уже были поставлены (см. лог: «в очереди=0» 16 секунд).
// Ячейка ушла с экрана (dispose/смена spec) — задача себя отменяет по
// токену и ничего не пишет в state.
//
// Тяжёлое кодирование JPEG — в отдельном изоляте (пакет image — чистый
// Dart): на UI-потоке оно занимает секунды и замораживает окно.
//
// Никакого Colors.* — только AppAppearance.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async' show Timer;
import 'dart:io' show File;
import 'dart:isolate' show Isolate;
import 'dart:math' as math;
import 'dart:typed_data' show Uint8List;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image/image.dart' as im;

import '../../core/debug_trace.dart'; // ВРЕМЕННО: трассировка
import '../../core/media/media_cache.dart';
import '../../core/media/media_custom_previews.dart';
import '../../core/media/media_dimensions.dart' show mediaDimensionsFromHead;
import '../../core/media/media_thumb_frames.dart';
import '../../core/media/media_thumb_source.dart';
import '../../core/media/media_types.dart';
import '../appearance.dart';

// ── Очередь генерации: строго по одной задаче ────────────────────────────
//
// Каждая ячейка запускала свой декод и своё кодирование сразу: десятки
// ячеек — десятки параллельных декодов и изолятов, все ядра заняты,
// UI-потоку не достаётся времени, и окно «умирает», пока пачка не
// отработает. Теперь работа идёт по одной, в порядке поступления.
//
// Состояние очереди — список задач и флаг «разбор идёт», без цепочки
// Future: цепочка запоминает зону, в которой создана, и в тестах
// (FakeAsync) задача из одного теста никогда бы не выполнилась в другом.
final List<Future<void> Function()> _generationJobs =
    <Future<void> Function()>[];
bool _generationDraining = false;
int _generationDepth = 0; // ВРЕМЕННО: глубина очереди для трассы

/// ВРЕМЕННО: «файл+корзина» → сколько раз генерацию запускали за сеанс.
/// > 1 — один и тот же тумбнейл генерится повторно (впустую).
final Map<String, int> _genStarts = <String, int>{};

/// ВРЕМЕННО: файл (без корзины) → сколько раз его генерировали.
/// Ловит случай «одна картинка в разных корзинах» (разные ключи кэша) —
/// визуально та же работа делается дважды.
final Map<String, int> _genFileStarts = <String, int>{};

/// ВРЕМЕННО: ключи, которые сейчас лежат в очереди или генерируются.
/// Повторный запуск того же ключа — двойная работа (печатается ДУБЛЬ).
final Set<String> _genActive = <String>{};

String _genKeyOf(MediaThumbSpec s, int bucket) =>
    '${s.alias}/${s.relPath} b=$bucket';

/// Поставить генерацию в очередь. Ничего не возвращает: ячейке итог
/// приходит через setState в самой задаче.
void _enqueueGeneration(
  Future<void> Function() job,
  MediaThumbSpec spec,
  int bucket,
) {
  _generationDepth++;
  mediaTrace.genQueue = _generationDepth;
  final key = _genKeyOf(spec, bucket);
  final attempt = (_genStarts[key] ?? 0) + 1;
  _genStarts[key] = attempt;
  final fileKey = '${spec.alias}/${spec.relPath}';
  final fileAttempt = (_genFileStarts[fileKey] ?? 0) + 1;
  _genFileStarts[fileKey] = fileAttempt;
  if (fileAttempt > 1) {
    // ВРЕМЕННО: та же картинка уже генерировалась — возможно, в другой
    // корзине (ключ кэша другой, а работа та же).
    trace(
      'gen',
      'ПОВТОР ПО ФАЙЛУ #$fileAttempt $fileKey b=$bucket',
    );
  }
  if (_genActive.contains(key)) {
    mediaTrace.genDup++;
    // ВРЕМЕННО: та же картинка в той же корзине уже ждёт/делается —
    // второй заход прочитает, декодирует и закодирует её ещё раз.
    trace(
      'gen',
      'ДУБЛЬ ${spec.alias}/${spec.relPath} b=$bucket '
          'size=${spec.size} mtime=${spec.mtimeMs} '
          'попытка#$attempt (в очереди $_generationDepth)',
    );
  }
  _genActive.add(key);
  final tQueued = traceNowMs();
  _generationJobs.add(() async {
    final waitMs = traceNowMs() - tQueued;
    mediaTrace.genQueued++;
    mediaTrace.genWaitMs += waitMs;
    trace(
      'gen',
      'старт ${spec.name} b=$bucket ожидание=${waitMs}мс '
          'в очереди=$_generationDepth',
    );
    final tWork = traceNowMs();
    try {
      await job();
    } finally {
      mediaTrace.genWorkMs += traceNowMs() - tWork;
      _generationDepth--;
      mediaTrace.genQueue = _generationDepth;
      _genActive.remove(key);
    }
  });
  if (_generationDraining) return;
  _generationDraining = true;
  _drainGenerationQueue();
}

/// Разобрать очередь: одна задача за раз, до пустоты.
Future<void> _drainGenerationQueue() async {
  try {
    while (_generationJobs.isNotEmpty) {
      final job = _generationJobs.removeAt(0);
      try {
        await job();
      } catch (_) {
        // Генерация сама глушит ошибки; страховка, чтобы очередь шла.
      }
    }
  } finally {
    _generationDraining = false;
  }
}

/// Один тумбнейл. Размер задаётся снаружи (SizedBox), тумбнейл
/// растягивается по нему.
class MediaThumb extends StatefulWidget {
  const MediaThumb({
    super.key,
    required this.spec,
    required this.cache,
    required this.sourceAbsPath,
    this.targetWidth = 120,
    this.onTap,
    this.borderRadius,
    this.fit = BoxFit.cover,
    this.framed = true,
    this.onMeasuredAspect,
    this.label,
    this.fallbackIconFactor,
    this.readFile,
    this.encodeThumb,
    this.frames,
    this.customPreviews,
    this.scheduleBackground,
  });

  /// Описание файла (id + метаданные для ключа кэша).
  final MediaThumbSpec spec;

  /// Кэш тумбнейлов.
  final MediaCache cache;

  /// Абсолютный путь к исходному файлу. Для картинок — читаем его,
  /// декодируем, отдаём JPEG в кэш. Для видео и PDF — кадр рендерится
  /// из него (media_kit / pdfx). У аудио не используется: только иконка.
  final String sourceAbsPath;

  /// Логическая ширина ячейки (px). Физическая ширина запроса —
  /// она × devicePixelRatio, но не больше kMediaThumbMaxBucket.
  final double targetWidth;

  /// Тап по ячейке (открыть просмотрщик / навигация). null — пассивный.
  final VoidCallback? onTap;

  /// Скругление. null — AppAppearance.mediaThumbRadius.
  final BorderRadius? borderRadius;

  /// Как вписывать картинку в ячейку. По умолчанию cover (сетки с
  /// обрезкой); превью строки списка передаёт contain — без обрезки.
  final BoxFit fit;

  /// Рамка с фоном-заглушкой под картинкой. true — сетки (галереи,
  /// «Закреплено»): фон и тонкая рамка видны там, где картинка не
  /// заполнила ячейку. false — превью строки списка: только изображение,
  /// без серого фона и рамочки (и без фона в полях вписывания).
  final bool framed;

  /// Фактическая пропорция (ширина/высота) ГОТОВОГО тумбнейла — с ней
  /// картинка и рисуется. Вызывается один раз на каждый показанный
  /// вариант тумбнейла. Раскладке строки нужна, чтобы считать зазоры по
  /// реальным размерам, а не по голове исходника (там бывает поворот
  /// EXIF или незнакомый формат).
  final void Function(double aspect)? onMeasuredAspect;

  /// Подпись ячейки без картинки: название из свойств файла, иначе имя
  /// файла. У ячейки без превью (файл, аудио) рисуется под иконкой в
  /// левом верхнем углу. null — подписи нет (галереи и обычные сетки).
  final String? label;

  /// Доля меньшей стороны ячейки для иконки-заглушки. null — обычный
  /// мелкий размер (сетки); строка списка и блок «Закреплено» передают
  /// почти треть. У ячейки без превью (файл, аудио) иконка ставится в
  /// левый верхний угол, у остальных типов — по центру.
  final double? fallbackIconFactor;

  /// Читатель байтов файла. null — реальное чтение через dart:io
  /// (_readImageBytes). В тестах передаётся фейк: testWidgets работает
  /// в FakeAsync и не пропускает настоящие I/O-операции.
  final Future<Uint8List?> Function(String path)? readFile;

  /// Декодер исходных байтов → байты тумбнейла (JPEG) заданной
  /// физической ширины. null — реальный (_encodeThumb:
  /// InstantiateImageCodec + image/encodeJpg). В тестах передаётся
  /// фейк: ui.instantiateImageCodec — нативный async, в FakeAsync не
  /// завершается.
  final Future<Uint8List?> Function(Uint8List raw, int targetWidthPx)?
      encodeThumb;

  /// Кадры для типов без готовой картинки: видео (media_kit) и PDF (pdfx).
  /// null — общий на приложение источник (mediaFrameThumbSource). В тестах
  /// подменяется фейком: mpv и pdfium в тестовом окружении не поднимаются.
  final MediaFrameThumbSource? frames;

  /// Обложки видео, выбранные человеком в плеере. null — общее на
  /// приложение хранилище (mediaCustomPreviews). Есть обложка — кадр видео
  /// кодируется из неё, а не снимается на mediaVideoThumbSeconds.
  final MediaCustomPreviews? customPreviews;

  /// Как запускать фоновую генерацию. null — следующим тиком event loop
  /// (_scheduleNextEvent: Timer.run). idle-приоритет планировщика здесь
  /// не годится: он ждёт полного отсутствия frame-callback'ов.
  final void Function(VoidCallback task)? scheduleBackground;

  @override
  State<MediaThumb> createState() => _MediaThumbState();
}

class _MediaThumbState extends State<MediaThumb> {
  /// Что показываем сейчас: готовые байты тумбнейла или null.
  Uint8List? _bytes;

  /// Корзина, в которой лежат показанные байты. Нужна, чтобы при
  /// уменьшении ячейки не перечитывать и не мигать: версия не мельче
  /// нужной уже есть.
  int? _bytesBucket;

  /// Тумбнейла нет и не будет (нет файла / битый / аудио или файл без
  /// превью — остаётся иконка типа).
  bool _failed = false;

  /// Первый заход ещё идёт — рисуем пустую заглушку без иконки.
  bool _pending = true;

  /// Токен поколения: смена spec/размера/уход с экрана отменяет старые
  /// асинхронные заходы (они увидят чужой токен и молча выйдут).
  int _token = 0;

  /// Сколько раз ячейка начинала заход заново. Много — признак
  /// дрожания раскладки (размер приходит разный из кадра в кадр).
  int _restarts = 0; // ВРЕМЕННО

  double? _dpr;

  @override
  void initState() {
    super.initState();
    // ВРЕМЕННО: сколько ячеек создаётся (утечка/дрожание — видно)
    trace('thumb', 'init ${widget.spec.name}');
    // Обложку могли поставить заново, пока ячейка висела на экране.
    _previews.addListener(_onCustomPreviewChanged);
  }

  @override
  void dispose() {
    // Ячейка ушла с экрана — все незавершённые заходы теряют силу.
    trace('thumb', 'dispose ${widget.spec.name}'); // ВРЕМЕННО
    _previews.removeListener(_onCustomPreviewChanged);
    _token++;
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // dpr нужен для физической ширины запроса. Меняется при смене
    // экрана/масштаба Windows — пересчитываем корзину.
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    if (_dpr != dpr) {
      // ВРЕМЕННО: смена dpr перезапускает заход (корзина другая).
      if (_dpr != null) {
        trace('thumb', '${widget.spec.name} dpr $_dpr→$dpr — заново');
      }
      _dpr = dpr;
      _restart();
    }
  }

  @override
  void didUpdateWidget(MediaThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Другое хранилище обложек — слушаем новое.
    if (!identical(oldWidget.customPreviews, widget.customPreviews)) {
      (oldWidget.customPreviews ?? mediaCustomPreviews)
          .removeListener(_onCustomPreviewChanged);
      _previews.addListener(_onCustomPreviewChanged);
    }
    // Другой файл/кэш/путь — старый тумбнейл не годится, начинаем заново.
    if (oldWidget.spec != widget.spec ||
        !identical(oldWidget.cache, widget.cache) ||
        oldWidget.sourceAbsPath != widget.sourceAbsPath) {
      // ВРЕМЕННО: новый файл/путь/кэш — заход заново.
      trace('thumb', '${widget.spec.name} сменился spec/путь — заново');
      _restart();
      return;
    }
    if (oldWidget.targetWidth != widget.targetWidth) {
      // Ячейка уменьшилась (например, раскладка уточнила пропорции), а
      // показываем версию не мельче нужной — картинку не трогаем: иначе
      // она мигнёт пустотой и полезет генерировать меньшую корзину.
      final have = _bytesBucket;
      if (have == null || have < _bucket()) {
        // ВРЕМЕННО: ширина ячейки изменилась до готового тумбнейла —
        // именно здесь появляется повторная генерация того же файла.
        trace(
          'thumb',
          '${widget.spec.name} ширина ${oldWidget.targetWidth.toStringAsFixed(0)}'
              '→${widget.targetWidth.toStringAsFixed(0)} '
              'b=$have→${_bucket()} — заново',
        );
        _restart();
      }
    }
  }

  /// Начать заход заново. setState не нужен: вызов происходит либо из
  /// didChangeDependencies/didUpdateWidget (кадр и так перерисуется),
  /// либо из метода, который сам позовёт setState после await.
  ///
  /// [ignoreCache] — кэш тумбнейлов заведомо устарел (у файла поставили
  /// новую обложку): сразу генерация, без чтения старых кадров.
  void _restart({bool ignoreCache = false}) {
    final token = ++_token;
    _restarts++; // ВРЕМЕННО
    if (_restarts > 10) {
      // ВРЕМЕННО: ячейка перезапускается слишком часто — раскладка
      // «дрожит» или пересоздаётся виджет-родитель.
      trace(
        'thumb',
        'ЧАСТЫЕ ПЕРЕЗАПУСКИ ${widget.spec.name} #$_restarts '
            'cell=${widget.targetWidth.toStringAsFixed(1)} dpr=$_dpr',
      );
    }
    _bytes = null;
    _bytesBucket = null;
    _failed = false;
    _pending = true;
    _run(token, ignoreCache: ignoreCache);
  }

  /// Корзина ширины для этой ячейки.
  int _bucket() {
    final need = mediaThumbRequestedWidth(widget.targetWidth, _dpr ?? 1.0);
    return mediaThumbBucketFor(need);
  }

  /// Кадры видео/PDF: инъекция из теста или общий источник приложения.
  MediaFrameThumbSource get _frames =>
      widget.frames ?? mediaFrameThumbSource;

  /// Обложки видео: инъекция из теста или общее хранилище приложения.
  MediaCustomPreviews get _previews =>
      widget.customPreviews ?? mediaCustomPreviews;

  /// Обложку поставили заново. Перезапускаем только ячейку этого файла:
  /// чужой кадр от чужой обложки не меняется.
  void _onCustomPreviewChanged() {
    if (!mounted) return;
    if (widget.spec.kind != MediaKind.video) return;
    if (widget.sourceAbsPath.isEmpty) return;
    final changed = _previews.lastChangedKey;
    if (changed == null) return;
    if (changed != MediaCustomPreviews.keyOf(widget.sourceAbsPath)) return;
    _restart(ignoreCache: true);
  }

  Future<void> _run(int token, {bool ignoreCache = false}) async {
    final spec = widget.spec;
    // Готового кадра нет и не будет (аудио) — иконка типа. Поля ставим
    // напрямую, без setState: _run зовётся из _restart (то есть
    // из didChangeDependencies/didUpdateWidget) — кадр и так впереди,
    // а setState во время сборки запрещён.
    if (!mediaThumbPlanHasPicture(mediaThumbPlanOf(spec.kind))) {
      if (!_alive(token)) return;
      _pending = false;
      _failed = true;
      return;
    }

    final bucket = _bucket();

    // ВРЕМЕННО
    trace(
      'thumb',
      '${spec.name} kind=${spec.kind} b=$bucket '
          'cell=${widget.targetWidth.toStringAsFixed(0)} dpr=$_dpr '
          'size=${spec.size} mtime=${spec.mtimeMs}',
    );

    // ВРЕМЕННО: суммарное время «взять из кэша» — своя корзина и все
    // меньшие (по каждой корзине — отдельный stat/read; на miss это
    // тоже стоит времени и видно в строке cache read).
    final tCache = traceNowMs();
    var probes = 0;
    var lowerShown = false;

    // Кэш заведомо устарел (поставили новую обложку) — сразу генерация:
    // старый кадр читать незачем, его всё равно перезапишем.
    if (!ignoreCache) {
      // 1. Своя корзина.
      probes++;
      final exact = await _read(bucket);
      if (!_alive(token)) return;
      if (exact != null) {
        setState(() {
          _bytes = exact;
          _bytesBucket = bucket;
          _failed = false;
          _pending = false;
        });
        _reportAspect(exact);
        // ВРЕМЕННО
        trace(
          'thumb',
          '${spec.name} b=$bucket взято из кэша: ${traceNowMs() - tCache}мс',
        );
        return;
      }

      // 2. Ближайшая меньшая — чтобы не смотреть на пустую заглушку,
      // пока генерится нужная. Апскейла нет: меньшая версия рисуется в
      // том же размере ячейки, просто чуть мыльнее.
      for (final lower in smallerMediaThumbBuckets(bucket)) {
        probes++;
        final bytes = await _read(lower);
        if (!_alive(token)) return;
        if (bytes != null) {
          setState(() {
            _bytes = bytes;
            _bytesBucket = lower;
            _failed = false;
            _pending = false;
          });
          _reportAspect(bytes);
          lowerShown = true;
          break;
        }
      }
      // ВРЕМЕННО
      trace(
        'thumb',
        '${spec.name} b=$bucket кэш: '
            '${lowerShown ? 'показана меньшая' : 'пусто'}, '
            'проверено=$probes за ${traceNowMs() - tCache}мс',
      );
    }

    // 3. Нужную корзину догенерируем. Показывать нечего — ставим сразу;
    // уже видна меньшая версия — ставим следующим тиком event loop
    // (Timer.run): кадр/анимация текущего момента не ждут. Раньше здесь
    // был idle-приоритет планировщика — он мог не запускаться секундами,
    // пока жил хоть один frame-callback (наблюдали простой очереди 16 с).
    // В обоих случаях работа встаёт в ОБЩУЮ очередь: параллельная пачка
    // генераций съедает все ядра и душит UI-поток.
    if (_bytes == null) {
      _enqueueGeneration(() => _generate(token, bucket), spec, bucket);
    } else {
      _scheduleGenerate(token, bucket);
    }
  }

  Future<Uint8List?> _read(int bucket) {
    final s = widget.spec;
    return widget.cache.read(
      alias: s.alias,
      relPath: s.relPath,
      size: s.size,
      mtimeMs: s.mtimeMs,
      kind: s.kind,
      bucket: bucket,
    );
  }

  void _scheduleGenerate(int token, int bucket) {
    // ВРЕМЕННО
    trace(
      'thumb',
      '${widget.spec.name} b=$bucket в очередь генерации '
          '(ждут $_generationDepth)',
    );
    final schedule = widget.scheduleBackground ?? _scheduleNextEvent;
    schedule(() {
      _enqueueGeneration(() => _generate(token, bucket), widget.spec, bucket);
    });
  }

  /// Поставить работу на следующий тик event loop. В отличие от idle-задачи
  /// планировщика, выполняется независимо от того, рисуются ли сейчас кадры
  /// и жив ли frame-callback (именно этого не хватало: очередь стояла 16 с
  /// при анимации/остановленных кадрах). Разбор очереди и так по одной
  /// задаче — кадры не отбираются пачкой.
  static void _scheduleNextEvent(VoidCallback task) {
    final t0 = traceNowMs();
    Timer.run(() {
      final waitMs = traceNowMs() - t0;
      // ВРЕМЕННО: если событие само ждало долго — UI-поток был занят.
      if (waitMs > 100) {
        trace('gen', 'фоновый запуск ждал $waitMsмс');
      }
      task();
    });
  }

  Future<void> _generate(int token, int bucket) async {
    if (!_alive(token)) {
      // ВРЕМЕННО: задача дождалась очереди, но ячейку уже закрыли —
      // работа встала в очередь зря (видно после выхода из редактора).
      trace('gen', 'отмена ${widget.spec.name} b=$bucket — ячейки уже нет');
      return;
    }
    final t0 = traceNowMs(); // ВРЕМЕННО: только чтение+декод+код+запись
    try {
      final plan = mediaThumbPlanOf(widget.spec.kind);
      // Источник кадра инъектируется (в тестах — фейк без диска).
      final raw = await _sourceBytes(plan, bucket);
      if (!_alive(token)) {
        trace('gen', 'отмена ${widget.spec.name} b=$bucket после чтения');
        return;
      }
      if (raw == null) {
        // ВРЕМЕННО
        trace('thumb', '${widget.spec.name} b=$bucket кадр не получен');
        _finishFailed(token);
        return;
      }
      final tRead = traceNowMs(); // ВРЕМЕННО
      // Декодер тоже инъектируется: instantiateImageCodec — нативный
      // async, в testWidgets (FakeAsync) не завершается без runAsync.
      // Страницу PDF pdfx рендерит сразу в ширину корзины — второй раз
      // декодировать и кодировать её незачем.
      final encoder = widget.encodeThumb ?? _encodeThumb;
      final bytes = plan == MediaThumbPlan.pdfFirstPage
          ? raw
          : await encoder(raw, bucket);
      if (!_alive(token)) {
        trace('gen', 'отмена ${widget.spec.name} b=$bucket после кодирования');
        return;
      }
      if (bytes == null) {
        // ВРЕМЕННО
        trace('thumb', '${widget.spec.name} b=$bucket декод/кодирование = null');
        _finishFailed(token);
        return;
      }
      final tEnc = traceNowMs(); // ВРЕМЕННО
      final s = widget.spec;
      await widget.cache.save(
        alias: s.alias,
        relPath: s.relPath,
        size: s.size,
        mtimeMs: s.mtimeMs,
        kind: s.kind,
        bucket: bucket,
        bytes: bytes,
      );
      mediaTrace.genDone++;
      // ВРЕМЕННО
      trace(
        'thumb',
        '${s.name} b=$bucket готово: src=${raw.length}B '
            'read=${tRead - t0}мс encode=${tEnc - tRead}мс '
            'save=${traceNowMs() - tEnc}мс',
      );
      if (!_alive(token)) {
        trace('gen', '${s.name} b=$bucket записан, но ячейки уже нет');
        return;
      }
      // Лучшая версия подменила меньшую: тот же размер ячейки и
      // gaplessPlayback — без «прыжка».
      setState(() {
        _bytes = bytes;
        _bytesBucket = bucket;
        _failed = false;
        _pending = false;
      });
      _reportAspect(bytes);
    } catch (e) {
      // ВРЕМЕННО: раньше сбой глотался — печатаем причину.
      trace('gen', 'сбой ${widget.spec.name} b=$bucket: $e');
      _finishFailed(token);
    }
  }

  /// Исходные байты тумбнейла по плану превью:
  ///   • картинка — содержимое файла (как раньше);
  ///   • видео — обложка, выбранная человеком в плеере, иначе кадр с
  ///     media_kit размером исходного видео;
  ///   • PDF — первая страница, уже отрендеренная в ширину [bucket];
  ///   • иконка — сюда не доходит: генерацию для него не ставят.
  Future<Uint8List?> _sourceBytes(MediaThumbPlan plan, int bucket) async {
    switch (plan) {
      case MediaThumbPlan.icon:
        return null;
      case MediaThumbPlan.image:
        // Читатель инъектируется (в тестах — фейк без диска).
        final reader = widget.readFile ?? _readImageBytes;
        return reader(widget.sourceAbsPath);
      case MediaThumbPlan.videoFrame:
        // Кадр, выбранный человеком, важнее автоматического.
        final custom = await _previews.readFor(widget.sourceAbsPath);
        if (custom != null) return custom;
        return _frames.videoFrame(widget.sourceAbsPath);
      case MediaThumbPlan.pdfFirstPage:
        return _frames.pdfFirstPage(widget.sourceAbsPath, widthPx: bucket);
    }
  }

  /// Сообщить раскладке ФАКТИЧЕСКИЕ пропорции готового тумбнейла.
  /// Голова исходника может дать другую пропорцию (поворот EXIF,
  /// незнакомый формат) — тогда ячейка шире нарисованной картинки и
  /// зазоры «расползаются». Тумбнейл — это уже то, что видно, поэтому
  /// его размеры и есть правда для раскладки.
  void _reportAspect(Uint8List bytes) {
    final callback = widget.onMeasuredAspect;
    if (callback == null) return;
    final dimensions = mediaDimensionsFromHead(bytes);
    if (dimensions == null) return;
    callback(dimensions.aspect);
  }

  void _finishFailed(int token) {
    if (!_alive(token)) return;
    // Если уже показана меньшая корзина — её и оставляем: она рабочая.
    if (_bytes != null) return;
    setState(() {
      _pending = false;
      _failed = true;
    });
  }

  bool _alive(int token) => mounted && token == _token;

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ??
        BorderRadius.circular(AppAppearance.mediaThumbRadius);
    final bytes = _bytes;
    final Widget child;
    if (bytes != null) {
      child = Image.memory(
        bytes,
        fit: widget.fit,
        gaplessPlayback: true,
      );
    } else if (_failed || !_pending) {
      // Кадра нет (аудио / файл без превью / битый файл / рендер не
      // удался) — иконка типа; у файла подпись под ней.
      child = _placeholder(
        icon: _iconFor(widget.spec),
        label: widget.label,
      );
    } else {
      child = _placeholder(icon: null, label: null);
    }
    return GestureDetector(
      onTap: widget.onTap,
      // Вся ячейка — цель тапа, если у неё есть обработчик: у файла без
      // превью иконка стоит в углу, подпись не участвует в попадании, а
      // нажатие по пустому месту должно открывать файл. Без обработчика
      // не перехватываем тап у родителя (обложка папки в галерее).
      behavior: widget.onTap == null
          ? HitTestBehavior.deferToChild
          : HitTestBehavior.opaque,
      child: ClipRRect(
        borderRadius: radius,
        // Без рамки (превью строки списка) — никакого фона под картинкой:
        // в полях вписывания и вокруг иконки остаётся фон строки.
        child: widget.framed
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: AppAppearance.mediaThumbPlaceholder,
                  border: Border.all(
                    color: AppAppearance.textSecondary,
                    width: AppAppearance.mediaThumbBorderWidth,
                  ),
                  borderRadius: radius,
                ),
                child: child,
              )
            : child,
      ),
    );
  }

  /// Заглушка без картинки.
  ///
  /// Ячейка без превью (`MediaThumbPlan.icon`: аудио и файл): иконка типа
  /// в левом верхнем углу, чёрная, под ней — название. Кегль названия
  /// масштабируется от меньшей стороны ячейки (базовый размер — в
  /// AppAppearance).
  ///
  /// Остальные типы (битая картинка, видео или PDF без кадра): как
  /// раньше — крупная иконка по центру, подпись (если передана) слоем
  /// поверх неё.
  Widget _placeholder({required IconData? icon, required String? label}) {
    final text = label?.trim() ?? '';
    if (icon == null && text.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(constraints.maxWidth, constraints.maxHeight);
        final factor = widget.fallbackIconFactor;
        final iconSize = (factor == null || !side.isFinite || side <= 0)
            ? AppAppearance.mediaThumbIconSize
            : side * factor;
        final iconCell =
            !mediaThumbPlanHasPicture(mediaThumbPlanOf(widget.spec.kind));
        if (iconCell) {
          return _iconCellPlaceholder(
            icon: icon,
            text: text,
            iconSize: iconSize,
            side: side,
          );
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            if (icon != null)
              Center(
                child: Icon(
                  icon,
                  size: iconSize,
                  color: AppAppearance.textSecondary,
                ),
              ),
            if (text.isNotEmpty)
              Positioned(
                left: AppAppearance.mediaThumbFallbackLabelInset,
                top: AppAppearance.mediaThumbFallbackLabelInset,
                right: AppAppearance.mediaThumbFallbackLabelInset,
                bottom: AppAppearance.mediaThumbFallbackLabelInset,
                // Подпись — только показ: тап должен доходить до ячейки.
                child: IgnorePointer(
                  child: Text(
                    text,
                    style: AppAppearance.mediaThumbFallbackLabelStyle,
                    softWrap: true,
                    overflow: TextOverflow.clip,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Ячейка без превью (аудио, файл): иконка в левом верхнем углу,
  /// название — под ней.
  Widget _iconCellPlaceholder({
    required IconData? icon,
    required String text,
    required double iconSize,
    required double side,
  }) {
    final fontSize = AppAppearance.mediaThumbFallbackLabelFontSizeFor(side);
    return SizedBox.expand(
      child: Padding(
        padding: const EdgeInsets.all(
          AppAppearance.mediaThumbFallbackLabelInset,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null)
              Icon(
                icon,
                size: iconSize,
                color: AppAppearance.accent,
              ),
            if (icon != null && text.isNotEmpty)
              const SizedBox(
                height: AppAppearance.mediaThumbFallbackIconLabelGap,
              ),
            if (text.isNotEmpty)
              Expanded(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: IgnorePointer(
                    child: Text(
                      text,
                      style: AppAppearance.mediaThumbFallbackLabelStyle
                          .copyWith(fontSize: fontSize),
                      softWrap: true,
                      overflow: TextOverflow.clip,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Иконка типа для ячейки без кадра. У файла без превью: txt — книга,
  /// прочие — общий значок файла.
  static IconData? _iconFor(MediaThumbSpec spec) {
    switch (spec.kind) {
      case MediaKind.image:
        return Icons.broken_image_outlined;
      case MediaKind.video:
        return Icons.play_circle_outline;
      case MediaKind.audio:
        return Icons.music_note_outlined;
      case MediaKind.pdf:
        return Icons.picture_as_pdf_outlined;
      case MediaKind.file:
        return MediaTypes.extOf(spec.name) == '.txt'
            ? Icons.menu_book
            : Icons.insert_drive_file_outlined;
    }
  }
}

// ── Низкоуровневые хелперы ────────────────────────────────────────────────

/// Прочитать файл целиком. Отдельная функция — чтобы виджет не тянул
/// dart:io-вызовы в _generate.
Future<Uint8List?> _readImageBytes(String path) async {
  try {
    final f = File(path);
    if (!await f.exists()) {
      // ВРЕМЕННО: пустой путь/пропавший файл — частая причина «нет превью».
      trace('gen', 'файл не найден: "$path"');
      return null;
    }
    final t0 = traceNowMs();
    final bytes = await f.readAsBytes();
    trace(
      'gen',
      'прочитан исходник ${bytes.length}B за ${traceNowMs() - t0}мс '
          '(${_shortName(path)})',
    );
    return bytes;
  } catch (e) {
    // ВРЕМЕННО: причина, почему исходник не прочитался.
    trace('gen', 'чтение исходника не удалось: "$path" ($e)');
    return null;
  }
}

/// ВРЕМЕННО: имя файла без папок — лог не тонет в длинных путях.
String _shortName(String path) {
  final i = path.lastIndexOf(RegExp(r'[\\/]'));
  return i < 0 ? path : path.substring(i + 1);
}

/// Качество JPEG для тумбнейлов: 80 — глаз не видит разницы на превью,
/// а диск в разы дешевле PNG.
const int _jpegQuality = 80;

/// Декодировать картинку в ширину не больше [targetWidthPx] и отдать
/// JPEG. Шире натуральной не ресемплим (апскейл запрещён решением 2).
/// Возвращает null на любой сбой (битый файл, неподдерживаемый формат).
///
/// Декод и ресайз — dart:ui (нативно, быстро, как в согласованных
/// решениях). Кодирование JPEG — в ОТДЕЛЬНОМ изоляте: пакет image —
/// чистый Dart, и на UI-потоке кодирование тумбнейла (512–2048 px)
/// занимает секунды: окно перестаёт перерисовываться, пока оно идёт.
Future<Uint8List?> _encodeThumb(Uint8List raw, int targetWidthPx) async {
  final t0 = traceNowMs(); // ВРЕМЕННО
  final rgba = await _decodeRgba(raw, targetWidthPx);
  if (rgba == null) {
    trace('encode', 'decode fail ${traceNowMs() - t0}ms'); // ВРЕМЕННО
    return null;
  }
  final t1 = traceNowMs(); // ВРЕМЕННО
  final jpg = await _encodeJpegOffThread(rgba.width, rgba.height, rgba.bytes);
  // ВРЕМЕННО
  trace(
    'encode',
    'w=${rgba.width} h=${rgba.height} raw=${rgba.bytes.length}B '
        'decode=${t1 - t0}ms jpeg=${traceNowMs() - t1}ms',
  );
  return jpg;
}

/// Растр для кодирования: ширина, высота и RGBA-байты.
class _Rgba {
  const _Rgba(this.width, this.height, this.bytes);

  final int width;
  final int height;
  final Uint8List bytes;
}

/// Декод исходника в RGBA с шириной не больше нужной. Натуральный
/// размер берём из ImageDescriptor — без полного декода пикселей: на
/// нём и стоит ограничение «без апскейла».
Future<_Rgba?> _decodeRgba(Uint8List raw, int targetWidthPx) async {
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(raw);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        final width = mediaThumbWidthFor(
          naturalWidth: descriptor.width,
          requestedWidth: targetWidthPx,
        );
        final codec = await descriptor.instantiateCodec(targetWidth: width);
        try {
          final frame = await codec.getNextFrame();
          final image = frame.image;
          try {
            // rawRgba: каналы без премультипликации по альфе; для
            // фотографий (альфа = 255) это неважно.
            final data = await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            if (data == null) return null;
            return _Rgba(
              image.width,
              image.height,
              data.buffer.asUint8List(),
            );
          } finally {
            image.dispose();
          }
        } finally {
          codec.dispose();
        }
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  } catch (e) {
    // ВРЕМЕННО: причина, почему картинка не декодировалась.
    trace('encode', 'decode ошибка: $e');
    return null;
  }
}

/// Кодировать RGBA в JPEG в отдельном изоляте (image пакет — чистый
/// Dart, изоляту dart:ui не нужен). Copy-free не получится: байты
/// передаются копией, это миллисекунды против секунд кодирования.
Future<Uint8List?> _encodeJpegOffThread(
  int width,
  int height,
  Uint8List rgba,
) async {
  try {
    return await Isolate.run(() {
      final decoded = im.Image.fromBytes(
        width: width,
        height: height,
        bytes: rgba.buffer,
        bytesOffset: rgba.offsetInBytes,
        numChannels: 4,
        order: im.ChannelOrder.rgba,
      );
      return im.encodeJpg(
        decoded,
        quality: _jpegQuality,
        // yuv420 (прореживание цветности) — вдвое меньше работы и
        // файл меньше; на превью разницы не видно.
        chroma: im.JpegChroma.yuv420,
      );
    });
  } catch (e) {
    // ВРЕМЕННО: причина, почему кодирование JPEG не удалось.
    trace('encode', 'jpeg ошибка: $e');
    return null;
  }
}
