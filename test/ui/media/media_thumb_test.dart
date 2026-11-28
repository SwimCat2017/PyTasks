import 'dart:typed_data' show Uint8List;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as im;
import 'package:py_tasks2/core/media/media_cache.dart';
import 'package:py_tasks2/core/media/media_custom_previews.dart';
import 'package:py_tasks2/core/media/media_thumb_frames.dart';
import 'package:py_tasks2/core/media/media_thumb_source.dart';
import 'package:py_tasks2/core/media/media_types.dart';
import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/media/media_thumb.dart';
import 'dart:io' show Directory;

/// Крошечный настоящий PNG (1×1, белый) — чтобы отрисовка шла на реальных
/// байтах, а не на мусоре.
final Uint8List _tinyPng = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53, 0xDE,
  0x00, 0x00, 0x00, 0x0C, 0x49, 0x44, 0x41, 0x54,
  0x08, 0xD7, 0x63, 0xF8, 0xCF, 0xC0, 0x00, 0x00,
  0x00, 0x03, 0x00, 0x01, 0x8E, 0x4F, 0x1E, 0x7D,
  0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44,
  0xAE, 0x42, 0x60, 0x82,
]);

/// Настоящий PNG нужных размеров — «тумбнейл» с заданными пропорциями.
Uint8List _pngOf(int width, int height) =>
    Uint8List.fromList(im.encodePng(im.Image(width: width, height: height)));

/// Кэш-заглушка по корзинам: read → что положили, save → запоминаем.
/// Диск не трогает, поэтому testWidgets (FakeAsync) не зависает.
class _MapCache extends MediaCache {
  _MapCache([Map<int, Uint8List>? byBucket])
      : byBucket = byBucket ?? <int, Uint8List>{},
        super(root: Directory('.'));

  final Map<int, Uint8List> byBucket;

  /// Корзины, запрошенные read (в порядке обращений).
  final List<int> readBuckets = [];

  /// Корзины, записанные save.
  final List<int> savedBuckets = [];

  @override
  Future<Uint8List?> read({
    required String alias,
    required String relPath,
    required int size,
    required int mtimeMs,
    required MediaKind kind,
    required int bucket,
  }) async {
    readBuckets.add(bucket);
    return byBucket[bucket];
  }

  @override
  Future<void> save({
    required String alias,
    required String relPath,
    required int size,
    required int mtimeMs,
    required MediaKind kind,
    required int bucket,
    required Uint8List bytes,
  }) async {
    savedBuckets.add(bucket);
    byBucket[bucket] = bytes;
  }
}

/// Фейк кадров: mpv и pdfium в тестовом окружении не поднимаются.
/// Запоминает, что просили, и отдаёт заданные байты (null — «не вышло»).
class _FakeFrames implements MediaFrameThumbSource {  _FakeFrames({this.video, this.pdf});

  final Uint8List? video;
  final Uint8List? pdf;

  /// Что просили: 'video:/путь' и 'pdf:/путь'.
  final List<String> calls = <String>[];

  /// Ширины, в которые просили отрендерить страницу PDF.
  final List<int> pdfWidths = <int>[];

  @override
  Future<Uint8List?> videoFrame(String absPath) async {
    calls.add('video:$absPath');
    return video;
  }

  @override
  Future<Uint8List?> pdfFirstPage(String absPath, {required int widthPx}) async {
    calls.add('pdf:$absPath');
    pdfWidths.add(widthPx);
    return pdf;
  }

  @override
  Future<void> dispose() async {}
}

/// Фейк обложек видео: диск не трогает, поэтому testWidgets не зависает.
class _FakePreviews extends MediaCustomPreviews {
  _FakePreviews({this.jpg});

  /// Обложка, которую «выбрал человек»; null — обложки нет.
  final Uint8List? jpg;

  /// Пути, у которых спрашивали обложку.
  final List<String> reads = <String>[];

  /// Ключ обложки, которую «поставили» через [pushChange].
  String? _changedKey;

  @override
  String? get lastChangedKey => _changedKey;

  @override
  Future<Uint8List?> readFor(String absPath) async {
    reads.add(absPath);
    return jpg;
  }

  /// Сымитировать «обложку поставили заново»: уведомить подписчиков.
  void pushChange(String absPath) {
    _changedKey = MediaCustomPreviews.keyOf(absPath);
    notifyListeners();
  }
}

void main() {
  late _MapCache cache;

  setUp(() {
    cache = _MapCache();
  });

  MediaThumbSpec _spec(String rel, {MediaKind kind = MediaKind.image}) =>
      MediaThumbSpec(
        alias: 'a',
        relPath: rel,
        kind: kind,
        name: rel,
        size: 4,
        mtimeMs: 100,
      );

  Widget _host(Widget child, {double side = 60}) => MaterialApp(
        home: Center(
          child: SizedBox(width: side, height: side, child: child),
        ),
      );

  testWidgets('видео: кадра нет (источник вернул null) — иконка типа',
      (tester) async {
    final frames = _FakeFrames();
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('v.mp4', kind: MediaKind.video),
      cache: cache,
      sourceAbsPath: '/nonexistent',
      frames: frames,
      customPreviews: _FakePreviews(),
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);
    expect(frames.calls, ['video:/nonexistent']); // кадр просили
    expect(cache.savedBuckets, isEmpty); // а записывать нечего
  });

  testWidgets('видео: кадр снят — Image и запись в кэш', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    final frames = _FakeFrames(video: _tinyPng);
    var encodedWidth = 0;
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('v.mp4', kind: MediaKind.video),
      cache: cache,
      sourceAbsPath: '/fake/v.mp4',
      targetWidth: 30, // → корзина 64
      frames: frames,
      customPreviews: _FakePreviews(),
      encodeThumb: (raw, width) async {
        encodedWidth = width;
        return _tinyPng;
      },
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(frames.calls, ['video:/fake/v.mp4']);
    expect(encodedWidth, 64); // кадр ужимаем до корзины, как и картинку
    expect(cache.savedBuckets, [64]);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('видео: обложка от человека важнее автоматического кадра',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    final frames = _FakeFrames(video: _tinyPng);
    final previews = _FakePreviews(jpg: _pngOf(4, 3));
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('v.mp4', kind: MediaKind.video),
      cache: cache,
      sourceAbsPath: '/fake/v.mp4',
      targetWidth: 30, // → корзина 64
      frames: frames,
      customPreviews: previews,
      encodeThumb: (_, __) async => _tinyPng,
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    // Обложку спросили, кадр с проигрывателя не снимали.
    expect(previews.reads, ['/fake/v.mp4']);
    expect(frames.calls, isEmpty);
    expect(cache.savedBuckets, [64]);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('новую обложку того же файла ячейка подхватывает сама',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    final previews = _FakePreviews();
    final frames = _FakeFrames(video: _tinyPng);
    var encodes = 0;
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('v.mp4', kind: MediaKind.video),
      cache: cache,
      sourceAbsPath: '/fake/v.mp4',
      targetWidth: 30, // → корзина 64
      frames: frames,
      customPreviews: previews,
      encodeThumb: (_, __) async {
        encodes++;
        return _tinyPng;
      },
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(encodes, 1);

    // Обложку поставили заново: кэш устарел, кадр берём снова.
    previews.pushChange('/fake/v.mp4');
    await tester.pumpAndSettle();
    expect(encodes, 2);
  });

  testWidgets('чужая обложка ячейку не трогает', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    final previews = _FakePreviews();
    final frames = _FakeFrames(video: _tinyPng);
    var encodes = 0;
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('v.mp4', kind: MediaKind.video),
      cache: cache,
      sourceAbsPath: '/fake/v.mp4',
      targetWidth: 30, // → корзина 64
      frames: frames,
      customPreviews: previews,
      encodeThumb: (_, __) async {
        encodes++;
        return _tinyPng;
      },
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(encodes, 1);

    previews.pushChange('/fake/other.mp4');
    await tester.pumpAndSettle();
    expect(encodes, 1);
  });

  testWidgets('PDF: страница рендерится сразу в корзину и не кодируется второй '
      'раз', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    final frames = _FakeFrames(pdf: _pngOf(20, 30));
    var encodes = 0;
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('doc.pdf', kind: MediaKind.pdf),
      cache: cache,
      sourceAbsPath: '/fake/doc.pdf',
      targetWidth: 30, // → корзина 64
      frames: frames,
      encodeThumb: (_, __) async {
        encodes++;
        return _tinyPng;
      },
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(frames.pdfWidths, [64]);
    expect(encodes, 0); // pdfx отдал JPEG нужной ширины
    expect(cache.savedBuckets, [64]);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('PDF: страница не отрендерилась — иконка PDF', (tester) async {
    final frames = _FakeFrames();
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('broken.pdf', kind: MediaKind.pdf),
      cache: cache,
      sourceAbsPath: '/nonexistent',
      frames: frames,
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.picture_as_pdf_outlined), findsOneWidget);
    expect(frames.calls, ['pdf:/nonexistent']);
  });

  testWidgets('аудио: placeholder-иконка music', (tester) async {
    // Источник кадров не нужен: у аудио кадра нет, генерацию не ставим.
    final frames = _FakeFrames();
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('a.mp3', kind: MediaKind.audio),
      cache: cache,
      sourceAbsPath: '/nonexistent',
      frames: frames,
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.music_note_outlined), findsOneWidget);
    expect(frames.calls, isEmpty);
  });

  testWidgets('аудио: оформление как у файлов — музыка слева сверху, имя под ней',
      (tester) async {
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('song.mp3', kind: MediaKind.audio),
      cache: cache,
      sourceAbsPath: '/nonexistent',
      label: 'song.mp3',
      fallbackIconFactor: 0.33,
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(find.text('song.mp3'), findsOneWidget);
    final iconFinder = find.byIcon(Icons.music_note_outlined);
    final icon = tester.widget<Icon>(iconFinder);
    // Иконка музыки осталась прежней, но стала чёрной.
    expect(icon.color, AppAppearance.accent);
    // Как у файла: иконка в левом верхнем углу, название — под ней.
    final cell = tester.getTopLeft(find.byType(MediaThumb));
    expect(
      tester.getTopLeft(iconFinder).dx - cell.dx,
      moreOrLessEquals(
        AppAppearance.mediaThumbFallbackLabelInset,
        epsilon: 0.01,
      ),
    );
    final labelTopLeft = tester.getTopLeft(find.text('song.mp3'));
    expect(
      labelTopLeft.dy,
      greaterThanOrEqualTo(tester.getBottomLeft(iconFinder).dy),
    );
    // Кегль — по формуле AppAppearance (ячейка 60).
    final text = tester.widget<Text>(find.text('song.mp3'));
    expect(
      text.style?.fontSize,
      moreOrLessEquals(
        AppAppearance.mediaThumbFallbackLabelFontSizeFor(60),
        epsilon: 0.01,
      ),
    );
  });

  testWidgets('txt без превью: книга слева сверху, имя под ней',
      (tester) async {
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('readme.txt', kind: MediaKind.file),
      cache: cache,
      sourceAbsPath: '/nonexistent',
      label: 'readme.txt',
      fallbackIconFactor: 0.33,
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(find.text('readme.txt'), findsOneWidget);
    final cell = tester.getTopLeft(find.byType(MediaThumb));
    final iconFinder = find.byIcon(Icons.menu_book);
    final icon = tester.widget<Icon>(iconFinder);
    expect(icon.color, AppAppearance.accent);
    // Ячейка 60×60 → иконка почти треть стороны.
    expect(icon.size, moreOrLessEquals(60 * 0.33, epsilon: 0.01));
    // Иконка — в левом верхнем углу, с полем подписи.
    final iconTopLeft = tester.getTopLeft(iconFinder);
    expect(
      iconTopLeft.dx - cell.dx,
      moreOrLessEquals(
        AppAppearance.mediaThumbFallbackLabelInset,
        epsilon: 0.01,
      ),
    );
    expect(
      iconTopLeft.dy - cell.dy,
      moreOrLessEquals(
        AppAppearance.mediaThumbFallbackLabelInset,
        epsilon: 0.01,
      ),
    );
    // Название — под иконкой, с тем же левым полем.
    final labelTopLeft = tester.getTopLeft(find.text('readme.txt'));
    expect(
      labelTopLeft.dy,
      greaterThanOrEqualTo(tester.getBottomLeft(iconFinder).dy),
    );
    expect(
      labelTopLeft.dx - cell.dx,
      moreOrLessEquals(
        AppAppearance.mediaThumbFallbackLabelInset,
        epsilon: 0.01,
      ),
    );
    // Кегль — базовый для ячейки 60 (формула в AppAppearance).
    final text = tester.widget<Text>(find.text('readme.txt'));
    expect(
      text.style?.fontSize,
      moreOrLessEquals(
        AppAppearance.mediaThumbFallbackLabelFontSizeFor(60),
        epsilon: 0.01,
      ),
    );
  });

  testWidgets('прочий файл без превью: общий значок файла и имя',
      (tester) async {
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('report.docx', kind: MediaKind.file),
      cache: cache,
      sourceAbsPath: '/nonexistent',
      label: 'report.docx',
      fallbackIconFactor: 0.33,
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(find.text('report.docx'), findsOneWidget);
    final iconFinder = find.byIcon(Icons.insert_drive_file_outlined);
    expect(iconFinder, findsOneWidget);
    final icon = tester.widget<Icon>(iconFinder);
    expect(icon.color, AppAppearance.accent);
    // Имя — под иконкой, а не поверх неё.
    expect(
      tester.getTopLeft(find.text('report.docx')).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(iconFinder).dy),
    );
  });

  testWidgets('кегль подписи растёт с размером ячейки', (tester) async {
    MediaThumb thumb() => MediaThumb(
          spec: _spec('readme.txt', kind: MediaKind.file),
          cache: cache,
          sourceAbsPath: '/nonexistent',
          label: 'readme.txt',
          fallbackIconFactor: 0.33,
          scheduleBackground: (task) => task(),
        );

    await tester.pumpWidget(_host(thumb(), side: 60));
    await tester.pumpAndSettle();
    final small =
        tester.widget<Text>(find.text('readme.txt')).style!.fontSize!;

    await tester.pumpWidget(_host(thumb(), side: 120));
    await tester.pumpAndSettle();
    final large =
        tester.widget<Text>(find.text('readme.txt')).style!.fontSize!;

    expect(
      small,
      moreOrLessEquals(
        AppAppearance.mediaThumbFallbackLabelFontSizeFor(60),
        epsilon: 0.01,
      ),
    );
    expect(
      large,
      moreOrLessEquals(
        AppAppearance.mediaThumbFallbackLabelFontSizeFor(120),
        epsilon: 0.01,
      ),
    );
    expect(large, greaterThan(small));
  });

  testWidgets('длинная подпись обрезается без ошибки переполнения',
      (tester) async {
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('very-long-file-name.txt', kind: MediaKind.file),
      cache: cache,
      sourceAbsPath: '/nonexistent',
      label: 'Очень длинное название файла из свойств, которое не влезает',
      fallbackIconFactor: 0.33,
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      find.text('Очень длинное название файла из свойств, которое не влезает'),
      findsOneWidget,
    );
  });

  testWidgets('у картинки с готовым тумбнейлом подписи нет', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('real.png'),
      cache: cache,
      sourceAbsPath: '/fake/real.png',
      label: 'real.png',
      fallbackIconFactor: 0.33,
      readFile: (_) async => _tinyPng,
      encodeThumb: (_, __) async => _tinyPng,
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('real.png'), findsNothing);
  });

  testWidgets('картинка: файла нет — broken_image', (tester) async {
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('missing.png'),
      cache: cache,
      sourceAbsPath: '/nonexistent',
      readFile: (_) async => null, // инъекция: файла нет
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
  });

  testWidgets('картинка: файл есть — рендерится Image и пишется в кэш',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    var encodedWidth = 0;
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('real.png'),
      cache: cache,
      sourceAbsPath: '/fake/real.png',
      targetWidth: 30, // → корзина 64
      readFile: (_) async => _tinyPng,
      encodeThumb: (raw, width) async {
        encodedWidth = width;
        return _tinyPng;
      },
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(encodedWidth, 64); // генерация идёт в корзине, не «в пиксель»
    expect(cache.savedBuckets, [64]);
  });

  testWidgets('картинка: hit в своей корзине — Image без чтения файла',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    final hitCache = _MapCache({64: _tinyPng});
    var readerCalls = 0;
    final tasks = <VoidCallback>[];
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('hit.png'),
      cache: hitCache,
      sourceAbsPath: '/nonexistent',
      targetWidth: 40, // → корзина 64
      readFile: (_) async {
        readerCalls++;
        return null;
      },
      scheduleBackground: tasks.add,
    )));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(readerCalls, 0); // кэш ответил — читатель не тронут
    expect(tasks, isEmpty); // генерировать нечего
  });

  testWidgets('нет своей корзины — сразу показывает меньшую, нужную генерит '
      'в фоне', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    // Есть только 128, нужна 256.
    final lowerCache = _MapCache({128: _tinyPng});
    final tasks = <VoidCallback>[];
    var encodedWidth = 0;
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('lower.png'),
      cache: lowerCache,
      sourceAbsPath: '/fake/lower.png',
      targetWidth: 200,
      readFile: (_) async => _tinyPng,
      encodeThumb: (raw, width) async {
        encodedWidth = width;
        return _tinyPng;
      },
      scheduleBackground: tasks.add,
    )));
    await tester.pumpAndSettle();
    // Меньшая версия уже на экране, а нужная ещё не сгенерирована.
    expect(find.byType(Image), findsOneWidget);
    expect(tasks, hasLength(1));
    expect(lowerCache.savedBuckets, isEmpty);
    // Фоновая задача догенерирует нужную корзину и положит её в кэш.
    tasks.single();
    await tester.pumpAndSettle();
    expect(encodedWidth, 256);
    expect(lowerCache.savedBuckets, [256]);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('без scheduleBackground догенерация идёт сама — не ждёт idle',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    // Есть только 128, нужна 256; планировщик не инжектируется —
    // работает штатный путь (Timer.run, а не Priority.idle).
    final lowerCache = _MapCache({128: _tinyPng});
    var encodedWidth = 0;
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('auto.png'),
      cache: lowerCache,
      sourceAbsPath: '/fake/auto.png',
      targetWidth: 200,
      readFile: (_) async => _tinyPng,
      encodeThumb: (raw, width) async {
        encodedWidth = width;
        return _tinyPng;
      },
    )));
    await tester.pumpAndSettle();
    expect(encodedWidth, 256);
    expect(lowerCache.savedBuckets, [256]);
  });

  testWidgets('сообщает фактические пропорции готового тумбнейла',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    // Тумбнейл получился 2:3 — раскладке нужна именно эта пропорция,
    // а не та, что в голове исходника (пример: поворот EXIF).
    final thumb = _pngOf(20, 30);
    final aspects = <double>[];
    await tester.pumpWidget(_host(MediaThumb(
      spec: _spec('rot.png'),
      cache: cache,
      sourceAbsPath: '/fake/rot.png',
      targetWidth: 60,
      readFile: (_) async => _tinyPng,
      encodeThumb: (_, __) async => thumb,
      onMeasuredAspect: aspects.add,
      scheduleBackground: (task) => task(),
    )));
    await tester.pumpAndSettle();
    expect(aspects, isNotEmpty);
    expect(aspects.last, closeTo(2 / 3, 1e-9));
  });

  testWidgets('уменьшение ячейки не перечитывает и не мигает', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    var encodes = 0;
    Widget build(double width) => _host(MediaThumb(
          spec: _spec('shrink.png'),
          cache: cache,
          sourceAbsPath: '/fake/shrink.png',
          targetWidth: width,
          readFile: (_) async => _tinyPng,
          encodeThumb: (_, __) async {
            encodes++;
            return _pngOf(20, 30);
          },
          scheduleBackground: (task) => task(),
        ));
    await tester.pumpWidget(build(300)); // корзина 512
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(encodes, 1);

    // Ячейка стала уже: версия 512 крупнее нужной — картинку не трогаем.
    await tester.pumpWidget(build(30)); // корзина 64
    await tester.pumpAndSettle();
    expect(encodes, 1);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('смена targetWidth пересчитывает корзину', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    Widget build(double width) => _host(MediaThumb(
          spec: _spec('resize.png'),
          cache: cache,
          sourceAbsPath: '/fake/resize.png',
          targetWidth: width,
          readFile: (_) async => null,
          scheduleBackground: (task) => task(),
        ));
    await tester.pumpWidget(build(30)); // 64
    await tester.pumpAndSettle();
    await tester.pumpWidget(build(300)); // 512
    await tester.pumpAndSettle();
    expect(cache.readBuckets.first, 64);
    expect(cache.readBuckets.contains(512), isTrue);
  });
}
