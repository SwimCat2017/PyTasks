// ─────────────────────────────────────────────────────────────────────────
// justified_preview_test.dart — раскладка превью строки списка (фаза 3)
//
// Первая часть — чистый алгоритм layoutJustified: зазоры (не меньше 2 px
// по горизонтали и между строками), края, границы X/Y, одна картинка,
// узкие картинки, cols/rows, «без ограничения по колонкам». Вторая —
// виджет: он расставляет MediaThumb по этой геометрии, без рамки, и
// отдаёт тапу показанный набор.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async' show Completer;
import 'dart:io' show Directory;
import 'dart:typed_data' show Uint8List;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as im;
import 'package:py_tasks2/core/media/media_cache.dart';
import 'package:py_tasks2/core/media/media_dimensions.dart'
    show MediaDimensions;
import 'package:py_tasks2/core/media/media_thumb_source.dart'
    show MediaThumbSpec;
import 'package:py_tasks2/core/media/media_types.dart' show MediaKind;
import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/media/justified_preview.dart';
import 'package:py_tasks2/ui/media/media_thumb.dart';

/// Пропорции элемента: aspect + (необязательно) натуральная высота.
JustifiedAspect a(double aspect, {double? naturalHeight}) =>
    JustifiedAspect(aspect: aspect, naturalHeight: naturalHeight);

/// Пропорции ещё не пришли (картинка не распознана / видео-аудио).
const JustifiedAspect unknown = JustifiedAspect();

/// Минимальные зазоры превью строки: 2 px по горизонтали и 2 px между
/// строками (AppAppearance.mediaPreviewGap).
JustifiedLayout layout(
  List<JustifiedAspect> items, {
  double width = 300,
  double maxRowHeight = 60,
  int? cols = 2,
  int rows = 1,
  double gap = 2,
  double rowGap = 2,
}) =>
    layoutJustified(
      items: items,
      width: width,
      maxRowHeight: maxRowHeight,
      cols: cols,
      rows: rows,
      gap: gap,
      rowGap: rowGap,
    );

/// Левое поле первой картинки в строке (оно же g/2).
double leftOf(JustifiedRow row) => row.boxes.first.left;

/// Настоящий PNG нужных размеров — MediaThumb подсовывается как «готовый
/// тумбнейл» с определёнными пропорциями.
Uint8List _pngOf(int width, int height) =>
    Uint8List.fromList(im.encodePng(im.Image(width: width, height: height)));

void main() {
  group('layoutJustified: высотная строка', () {
    test('одна квадратная картинка — равные поля по краям', () {
      final l = layout([a(1, naturalHeight: 1000)]);
      expect(l.rows, hasLength(1));
      final row = l.rows.single;
      expect(row.height, 60);
      expect(row.boxes.single.width, 60);
      // g = (300 - 60) / 1 = 240, поле g/2 = 120 с каждой стороны.
      expect(leftOf(row), 120);
      expect(row.boxes.single.left + row.boxes.single.width, 180);
      expect(l.height, 60);
    });

    test('одна маленькая картинка — не растягивается выше натуральной', () {
      final l = layout([a(1, naturalHeight: 20)]);
      final row = l.rows.single;
      expect(row.height, 20);
      expect(row.boxes.single.width, 20);
      expect(leftOf(row), 140);
    });

    test('одна широкая картинка — не выше настроенной высоты', () {
      final l = layout([a(3, naturalHeight: 500)]);
      final row = l.rows.single;
      expect(row.height, 60);
      expect(row.boxes.single.width, 180);
      expect(leftOf(row), 60);
    });

    test('две картинки — зазоры равные, по краям половина зазора', () {
      final l = layout([a(1, naturalHeight: 1000), a(1, naturalHeight: 1000)]);
      final row = l.rows.single;
      final boxes = row.boxes;
      expect(boxes, hasLength(2));
      // w = 60+60, g = (300-120)/2 = 90.
      expect(leftOf(row), 45);
      expect(boxes[1].left - (boxes[0].left + boxes[0].width), 90);
      expect(300 - (boxes[1].left + boxes[1].width), 45);
    });

    test('4 горизонтальные + 1 вертикальная — зазоры у всех одинаковые', () {
      // Альбомные 1.5, портретная 0.75; X=600, Y=60 → высотная строка:
      // h=60, ширины 90×4 + 45, зазор g = (600-405)/5 = 39.
      final l = layout([
        a(1.5),
        a(1.5),
        a(1.5),
        a(1.5),
        a(0.75),
      ], width: 600, cols: null);
      final row = l.rows.single;
      expect(row.height, 60);
      final boxes = row.boxes;
      expect(boxes, hasLength(5));
      for (var i = 1; i < boxes.length; i++) {
        expect(
          boxes[i].left - (boxes[i - 1].left + boxes[i - 1].width),
          closeTo(39, 1e-9),
        );
      }
      // По краям — половина зазора.
      expect(boxes.first.left, closeTo(19.5, 1e-9));
      expect(600 - (boxes.last.left + boxes.last.width), closeTo(19.5, 1e-9));
      // Вертикальная — своей пропорции, а не «как соседи».
      expect(boxes.last.width, closeTo(45, 1e-9));
    });

    test('ровно X/Y — строка высотная, но зазор всё равно 2 px', () {
      // 2.5 + 2.5 = 5 = 300/60 — ровно на границе. С обязательными
      // зазорами картинки чуть ниже Y: h = (300 - 2*2) / 5 = 59.2.
      final l = layout([a(2.5), a(2.5)]);
      final row = l.rows.single;
      expect(row.height, closeTo(59.2, 1e-9));
      expect(row.boxes.first.width, closeTo(148, 1e-9));
      expect(row.boxes.last.width, closeTo(148, 1e-9));
      expect(leftOf(row), closeTo(1, 1e-9)); // поле g/2
      expect(row.boxes[1].left - (row.boxes[0].left + row.boxes[0].width),
          closeTo(2, 1e-9));
      expect(300 - (row.boxes[1].left + row.boxes[1].width),
          closeTo(1, 1e-9));
    });

    test('естественная высота строки — минимум по строке', () {
      final l = layout([
        a(1, naturalHeight: 100),
        a(1, naturalHeight: 40),
      ]);
      final row = l.rows.single;
      expect(row.height, 40);
      expect(row.boxes.first.width, 40);
      expect(leftOf(row), 55); // g = (300-80)/2 = 110, поле 55
    });
  });

  group('layoutJustified: ширинная строка', () {
    test('переполнила ширину — зазор ровно 2, h = (X - 2g) / Σaspect', () {
      // Σaspect = 6 > 300/60 = 5. h = (300 - 2*2) / 6 = 49.33.
      final l = layout([a(3), a(3)]);
      final row = l.rows.single;
      expect(row.height, closeTo(296 / 6, 1e-9));
      expect(row.boxes, hasLength(2));
      expect(row.boxes[0].left, closeTo(1, 1e-9));
      expect(row.boxes[0].width, closeTo(148, 1e-9));
      expect(row.boxes[1].left, closeTo(151, 1e-9));
      expect(row.boxes[1].width, closeTo(148, 1e-9));
      // Между картинками — ровно минимальный зазор.
      expect(row.boxes[1].left - (row.boxes[0].left + row.boxes[0].width),
          closeTo(2, 1e-9));
    });

    test('маленькая по высоте картинка — по центру строки, без растяжки', () {
      // Σaspect = 8 > 1000/200 = 5 → h = (1000-4)/8 = 124.5, ячейка 498.
      final l = layout(
        [a(4, naturalHeight: 2000), a(4, naturalHeight: 100)],
        width: 1000,
        maxRowHeight: 200,
      );
      final row = l.rows.single;
      expect(row.height, closeTo(124.5, 1e-9));
      final small = row.boxes[1];
      expect(small.height, 100); // натуральная, не 124.5
      expect(small.width, 400);
      expect(small.top, 12.25); // центрирование по вертикали
      expect(small.left, 550); // центрирование в своей ячейке
    });
  });

  group('layoutJustified: ограничения и границы', () {
    test('cols — не больше картинок в строке', () {
      final l = layout([
        a(1),
        a(1),
        a(1),
      ], width: 1000, cols: 2, rows: 2);
      expect(l.rows, hasLength(2));
      expect(l.rows[0].boxes, hasLength(2));
      expect(l.rows[1].boxes, hasLength(1));
      // Первая строка: w = 60+60, g = (1000-120)/2 = 440.
      expect(l.rows[0].boxes[0].left, 220);
      expect(l.rows[0].boxes[1].left, 720);
      // Вторая (последняя, недобрая) — высотная, по центру, через 2 px.
      expect(l.rows[1].height, 60);
      expect(l.rows[1].top, 62);
      expect(l.rows[1].boxes[0].left, 470);
      expect(l.height, 122);
    });

    test('rows — не больше строк', () {
      final l = layout([
        a(1),
        a(1),
        a(1),
      ], width: 300, cols: 1, rows: 2);
      expect(l.rows, hasLength(2));
      expect(l.boxes, hasLength(2));
      expect(l.rows[1].top, 62); // зазор между строками
    });

    test('много узких картинок — поля по краям равные', () {
      final l = layout([
        for (var i = 0; i < 6; i++) a(0.2),
      ], cols: 6);
      final row = l.rows.single;
      expect(row.boxes, hasLength(6));
      // w = 0.2*60 = 12, g = (300-72)/6 = 38, поле 19.
      expect(leftOf(row), 19);
      final last = row.boxes.last;
      expect(300 - (last.left + last.width), 19);
    });

    test('широкая картинка в узкой колонке ужимается по ширине', () {
      // X = 40, aspect 3: высотная строка не влезает — h = X / aspect.
      final l = layout([a(3, naturalHeight: 1000)],
          width: 40, maxRowHeight: 60);
      final row = l.rows.single;
      expect(row.height, closeTo(40 / 3, 1e-9));
      expect(row.boxes.single.width, 40);
      expect(leftOf(row), 0);
    });

    test('без ограничения по колонкам — сколько влезет по ширине', () {
      // 6 квадратов, cols = null: все в одну строку, высота ужалась
      // зазорами: h = (300 - 6*2) / 6 = 48, между картинками ровно 2.
      final l = layout([
        for (var i = 0; i < 6; i++) a(1),
      ], cols: null);
      final row = l.rows.single;
      expect(row.boxes, hasLength(6));
      expect(row.height, 48);
      expect(leftOf(row), 1);
      expect(row.boxes[1].left, 51);
      expect(row.boxes[1].left - (row.boxes[0].left + row.boxes[0].width), 2);
      expect(300 - (row.boxes.last.left + row.boxes.last.width), 1);
    });

    test('пока пропорций нет — заглушки той же геометрии', () {
      final l = layout([unknown, unknown, unknown], rows: 2);
      expect(l.rows, hasLength(2));
      expect(l.rows[0].height, 60);
      expect(l.rows[0].boxes, hasLength(2));
      expect(l.rows[0].boxes[0].left, 45);
      expect(l.rows[0].boxes[1].left, 195);
      expect(l.rows[1].height, 60);
      expect(l.height, 122); // 60 + зазор 2 + 60
      expect(l.rows[1].top, 62);
    });

    test('строки разной высоты — высота блока = сумма + зазоры', () {
      // [3, 3] переполняют ширину → h = 296/6; [1] — высотная → h = 60.
      final l = layout([a(3), a(3), a(1)], rows: 2);
      expect(l.rows, hasLength(2));
      expect(l.rows[0].height, closeTo(296 / 6, 1e-9));
      expect(l.rows[1].height, 60);
      expect(l.rows[1].top, closeTo(296 / 6 + 2, 1e-9));
      expect(l.height, closeTo(296 / 6 + 2 + 60, 1e-9));
    });

    test('пусто и мусорные размеры — пустая раскладка', () {
      expect(layout(const []).isEmpty, isTrue);
      expect(layout([a(1)], width: 0).isEmpty, isTrue);
      expect(layout([a(1)], maxRowHeight: 0).isEmpty, isTrue);
      expect(layout([a(1)], rows: 0).isEmpty, isTrue);
      // Мусорная пропорция считается квадратом, а не роняет раскладку.
      expect(layout([a(0), a(double.nan)]).rows.single.boxes, hasLength(2));
    });
  });

  group('JustifiedPreview (виджет)', () {
    late MediaCache cache;

    setUp(() {
      cache = _NoopCache();
      clearMeasuredAspects();
    });

    MediaThumbSpec spec(String name, {MediaKind kind = MediaKind.video}) =>
        MediaThumbSpec(
          alias: 'a',
          relPath: name,
          kind: kind,
          name: name,
          size: 0,
          mtimeMs: 0,
        );

    Future<void> pump(
      WidgetTester tester, {
      required List<MediaThumbSpec> specs,
      required MediaDimensionsResolver dimensionsOf,
      int? cols = 2,
      int rows = 1,
      double maxRowHeight = 60,
      double width = 300,
      void Function(MediaThumbSpec spec, List<MediaThumbSpec> visible)? onTapAt,
      Future<Uint8List?> Function(String path)? readFile,
      Future<Uint8List?> Function(Uint8List raw, int targetWidth)? encodeThumb,
    }) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: JustifiedPreview(
                specs: specs,
                cache: cache,
                maxRowHeight: maxRowHeight,
                cols: cols,
                rows: rows,
                pathFor: (s) => '/files/${s.relPath}',
                dimensionsOf: dimensionsOf,
                onTapAt: onTapAt,
                readFile: readFile,
                encodeThumb: encodeThumb,
              ),
            ),
          ),
        ),
      ));
    }

    testWidgets('пустой список — ни одной ячейки', (tester) async {
      await pump(tester, specs: const [], dimensionsOf: (_) async => null);
      expect(find.byType(MediaThumb), findsNothing);
    });

    testWidgets('две картинки — геометрия высотной строки', (tester) async {
      await pump(
        tester,
        specs: [
          spec('a.png', kind: MediaKind.image),
          spec('b.png', kind: MediaKind.image),
        ],
        dimensionsOf: (_) async =>
            const MediaDimensions(width: 1000, height: 1000),
        // Генерация должна завершиться: очередь тумбнейлов общая на
        // изолят, и незавершённое чтение файла заклинило бы следующие
        // тесты (FakeAsync не пропускает настоящий I/O).
        readFile: (_) async => null,
      );
      await tester.pumpAndSettle();

      final origin = tester.getTopLeft(find.byType(JustifiedPreview));
      final rects = [
        for (var i = 0; i < 2; i++)
          tester.getRect(find.byType(MediaThumb).at(i)),
      ];
      expect(rects, hasLength(2));
      // w = 60, g = (300-120)/2 = 90: левые поля 45, 195.
      expect(rects[0].left - origin.dx, moreOrLessEquals(45, epsilon: 0.01));
      expect(rects[0].top - origin.dy, moreOrLessEquals(0, epsilon: 0.01));
      expect(rects[0].width, moreOrLessEquals(60, epsilon: 0.01));
      expect(rects[1].left - origin.dx, moreOrLessEquals(195, epsilon: 0.01));
      // В строке списка — только изображение: без обрезки и без рамки.
      final thumb = tester.widget<MediaThumb>(find.byType(MediaThumb).first);
      expect(thumb.fit, BoxFit.contain);
      expect(thumb.framed, isFalse);
      expect(
        tester.getSize(find.byType(JustifiedPreview)).height,
        moreOrLessEquals(60, epsilon: 0.01),
      );
    });

    testWidgets('пропорции пришли — один пересчёт (плейсхолдер → финал)',
        (tester) async {
      final completer = Completer<MediaDimensions?>();
      var calls = 0;
      await pump(
        tester,
        specs: [spec('wide.png', kind: MediaKind.image)],
        dimensionsOf: (_) {
          calls++;
          return completer.future;
        },
        // См. выше: настоящее чтение в FakeAsync не завершится и
        // остановит общую очередь генерации.
        readFile: (_) async => null,
      );

      // Пока пропорций нет — квадратная заглушка высотой Y.
      var rect = tester.getRect(find.byType(MediaThumb));
      expect(rect.width, moreOrLessEquals(60, epsilon: 0.01));
      expect(calls, 1);

      completer.complete(const MediaDimensions(width: 2000, height: 500));
      await tester.pumpAndSettle();

      // aspect 4 → h = 60, w = 240, поля по (300-240)/2 = 30.
      final origin = tester.getTopLeft(find.byType(JustifiedPreview));
      rect = tester.getRect(find.byType(MediaThumb));
      expect(rect.left - origin.dx, moreOrLessEquals(30, epsilon: 0.01));
      expect(rect.width, moreOrLessEquals(240, epsilon: 0.01));
      expect(rect.height, moreOrLessEquals(60, epsilon: 0.01));
      // Один запрос пропорций на файл — пересчёт не мигает по кадрам.
      expect(calls, 1);
    });

    testWidgets('видео без пропорций — квадратные заглушки, тап по spec',
        (tester) async {
      MediaThumbSpec? tapped;
      List<MediaThumbSpec>? tappedVisible;
      await pump(
        tester,
        specs: [spec('a.mp4'), spec('b.mp4'), spec('c.mp4')],
        dimensionsOf: (_) async => null,
        onTapAt: (s, visible) {
          tapped = s;
          tappedVisible = visible;
        },
      );
      await tester.pumpAndSettle();

      expect(find.byType(MediaThumb), findsNWidgets(2));
      await tester.tap(find.byType(MediaThumb).at(1));
      expect(tapped?.name, 'b.mp4');
      // Тап открывает просмотр только по показанным.
      expect(tappedVisible, hasLength(2));
      expect(tappedVisible!.map((s) => s.name), ['a.mp4', 'b.mp4']);
    });

    testWidgets('файл без превью: подпись и крупная иконка в ячейке',
        (tester) async {
      await pump(
        tester,
        specs: [spec('readme.txt', kind: MediaKind.file)],
        dimensionsOf: (_) async => null,
      );
      await tester.pumpAndSettle();

      final thumb = tester.widget<MediaThumb>(find.byType(MediaThumb));
      expect(thumb.label, 'readme.txt');
      expect(
        thumb.fallbackIconFactor,
        AppAppearance.mediaThumbFallbackIconFactor,
      );
      expect(find.text('readme.txt'), findsOneWidget);
      expect(find.byIcon(Icons.menu_book), findsOneWidget);
    });

    testWidgets('без ограничения по колонкам — сколько влезет по ширине',
        (tester) async {      await pump(
        tester,
        specs: [for (var i = 0; i < 5; i++) spec('v$i.mp4')],
        dimensionsOf: (_) async => null,
        cols: null,
      );
      await tester.pumpAndSettle();

      // 5 квадратов с зазором 2: h = (300 - 5*2) / 5 = 58.
      expect(find.byType(MediaThumb), findsNWidgets(5));
      final origin = tester.getTopLeft(find.byType(JustifiedPreview));
      final rects = [
        for (var i = 0; i < 5; i++)
          tester.getRect(find.byType(MediaThumb).at(i)),
      ];
      expect(rects[0].left - origin.dx, moreOrLessEquals(1, epsilon: 0.01));
      expect(rects[0].width, moreOrLessEquals(58, epsilon: 0.01));
      expect(rects[1].left - origin.dx, moreOrLessEquals(61, epsilon: 0.01));
      expect(
        tester.getSize(find.byType(JustifiedPreview)).height,
        moreOrLessEquals(58, epsilon: 0.01),
      );
    });

    testWidgets('пропорции тумбнейла главнее головы файла', (tester) async {
      // Голова файла говорит «горизонтальная 1.5», а тумбнейл реально
      // вертикальный 2:3 (поворот EXIF). После показа тумбнейла ячейки
      // должны стать узкими, а зазоры — такими же, как у соседей.
      final thumb = _pngOf(20, 30);
      await pump(
        tester,
        specs: [
          spec('a.png', kind: MediaKind.image),
          spec('b.png', kind: MediaKind.image),
        ],
        dimensionsOf: (_) async =>
            const MediaDimensions(width: 1500, height: 1000),
        readFile: (_) async => thumb,
        encodeThumb: (_, __) async => thumb,
      );
      await tester.pumpAndSettle();

      final origin = tester.getTopLeft(find.byType(JustifiedPreview));
      final rects = [
        for (var i = 0; i < 2; i++)
          tester.getRect(find.byType(MediaThumb).at(i)),
      ];
      // aspect 2/3 → w = 40; g = (300 - 80) / 2 = 110, поля g/2 = 55.
      expect(rects[0].left - origin.dx, moreOrLessEquals(55, epsilon: 0.01));
      expect(rects[0].width, moreOrLessEquals(40, epsilon: 0.01));
      expect(rects[1].left - origin.dx, moreOrLessEquals(205, epsilon: 0.01));
      expect(rects[1].left - (rects[0].left + rects[0].width),
          moreOrLessEquals(110, epsilon: 0.01));
      expect(300 - (rects[1].left + rects[1].width - origin.dx),
          moreOrLessEquals(55, epsilon: 0.01));
    });

    testWidgets('две строки — между ними ровно 2 px', (tester) async {
      await pump(
        tester,
        specs: [spec('a.mp4'), spec('b.mp4'), spec('c.mp4')],
        dimensionsOf: (_) async => null,
        cols: 2,
        rows: 2,
      );
      await tester.pumpAndSettle();

      final origin = tester.getTopLeft(find.byType(JustifiedPreview));
      final rects = [
        for (var i = 0; i < 3; i++)
          tester.getRect(find.byType(MediaThumb).at(i)),
      ];
      expect(rects, hasLength(3));
      // Вторая строка начинается через 2 px после первой.
      final secondRow = rects[2];
      expect(secondRow.top - origin.dy, moreOrLessEquals(62, epsilon: 0.01));
      expect(
        tester.getSize(find.byType(JustifiedPreview)).height,
        moreOrLessEquals(122, epsilon: 0.01),
      );
    });
  });
}

/// Кэш-заглушка: диск не трогает (как в остальных media-тестах).
class _NoopCache extends MediaCache {
  _NoopCache() : super(root: Directory('.'));

  @override
  Future<Uint8List?> read({
    required String alias,
    required String relPath,
    required int size,
    required int mtimeMs,
    required MediaKind kind,
    required int bucket,
  }) async => null;

  @override
  Future<void> save({
    required String alias,
    required String relPath,
    required int size,
    required int mtimeMs,
    required MediaKind kind,
    required int bucket,
    required Uint8List bytes,
  }) async {}
}
