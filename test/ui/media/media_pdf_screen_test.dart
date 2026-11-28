// ─────────────────────────────────────────────────────────────────────────
// media_pdf_screen_test.dart — просмотр PDF (этап 6 плана медиа)
//
// Покрываем:
//   • плейлист: только PDF текущего набора, стартовый индекс;
//   • экран открывает нужный файл и заказывает рендер видимых страниц;
//   • подпись «стр. X / Y» и имя файла;
//   • кнопки зума: шаг, «по ширине», недоступность на границах;
//   • переключение файлов набора и границы списка;
//   • битый файл — сообщение вместо страниц;
//   • уход с экрана закрывает источник.
//
// Источник страниц подменён фейком: pdfium на тестовом хосте не
// поднимается. Картинка страницы — тоже фейковая (pageImageBuilder): PNG из
// фейка декодеру не подсунуть.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:typed_data' show Uint8List;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/media/media_pdf_source.dart'
    show MediaPdfDocument, MediaPdfPageSize, MediaPdfSource;
import 'package:py_tasks2/core/media/media_thumb_source.dart' show MediaThumbSpec;
import 'package:py_tasks2/core/media/media_types.dart' show MediaKind;
import 'package:py_tasks2/ui/media/media_pdf_screen.dart';

/// Источник-заглушка: помнит запросы, отдаёт документ заданного размера.
class _FakePdfSource implements MediaPdfSource {
  _FakePdfSource({this.pagesCount = 3});

  /// Сколько страниц в «документе».
  final int pagesCount;

  /// Следующий open вернёт null — файл не открылся.
  bool fail = false;

  /// Открытые файлы по порядку.
  final List<String> opens = <String>[];

  /// Заказанные страницы (1-based) и ширины рендера.
  final List<int> pages = <int>[];
  final List<double> widths = <double>[];

  /// Сколько раз закрывали источник.
  int closes = 0;

  @override
  Future<MediaPdfDocument?> open(String absPath) async {
    opens.add(absPath);
    if (fail) return null;
    final doc = MediaPdfDocument(absPath: absPath, pagesCount: pagesCount);
    doc.rememberFallback(const MediaPdfPageSize(widthPt: 595, heightPt: 842));
    return doc;
  }

  @override
  Future<Uint8List?> renderPage(int pageNumber, {required double widthPx}) async {
    pages.add(pageNumber);
    widths.add(widthPx);
    return Uint8List.fromList(const <int>[0]);
  }

  @override
  Future<void> close() async {
    closes++;
  }
}

MediaThumbSpec _spec(String name, MediaKind kind) => MediaThumbSpec(
      alias: 'a',
      relPath: name,
      kind: kind,
      name: name,
      size: 10,
      mtimeMs: 1,
    );

MediaThumbSpec _pdf(String name) => _spec(name, MediaKind.pdf);

/// Собрать экран с фейковым источником и заглушкой картинки страницы.
MediaPdfScreen _screen({
  required List<MediaThumbSpec> specs,
  required _FakePdfSource source,
  int initialIndex = 0,
}) {
  return MediaPdfScreen(
    specs: specs,
    initialIndex: initialIndex,
    pathFor: (spec) => '/root/${spec.relPath}',
    source: source,
    pageImageBuilder: (context, bytes, width) =>
        SizedBox(width: width, height: 20),
  );
}

/// Показать экран и дать отработать открытию и заказу страниц.
///
/// Экран 800×600 при dpr 1: ширина страницы ~784 px попадает в корзину
/// 1024, а после трёх шагов зума — уже в 2048. Так видно, что при
/// увеличении страница действительно перерисовывается крупнее.
Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(800, 600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.pump(); // ответ источника открытия документа
  await tester.pump(); // post-frame заказ рендера страниц
  await tester.pump(); // картинки встали на место
}

/// Закрыть экран: источник должен освободиться.
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

void main() {
  group('плейлист', () {
    test('только PDF набора, стартовый индекс — в отфильтрованном списке', () {
      final specs = [
        _spec('a.png', MediaKind.image),
        _pdf('b.pdf'),
        _spec('c.mp4', MediaKind.video),
        _pdf('d.pdf'),
      ];
      final playlist = mediaPdfPlaylist(
        specs: specs,
        initialIndex: 3,
        pathFor: (spec) => '/root/${spec.relPath}',
      );
      expect(playlist.tracks.map((track) => track.name), ['b.pdf', 'd.pdf']);
      expect(playlist.start, 1);
      expect(playlist.tracks.first.absPath, '/root/b.pdf');
    });

    test('в наборе нет PDF — плейлист пуст', () {
      final playlist = mediaPdfPlaylist(
        specs: [_spec('a.png', MediaKind.image)],
        initialIndex: 0,
        pathFor: (spec) => '/root/${spec.relPath}',
      );
      expect(playlist.tracks, isEmpty);
      expect(playlist.start, 0);
    });
  });

  late _FakePdfSource source;

  setUp(() {
    source = _FakePdfSource();
  });

  testWidgets('открывает нужный PDF и рендерит видимую страницу',
      (tester) async {
    await _pump(
      tester,
      _screen(
        specs: [
          _spec('a.png', MediaKind.image),
          _pdf('b.pdf'),
          _pdf('c.pdf'),
        ],
        initialIndex: 1,
        source: source,
      ),
    );

    expect(source.opens, ['/root/b.pdf']);
    expect(source.pages, isNotEmpty);
    expect(source.pages.first, 1); // начинаем с первой страницы
    expect(source.widths.first, greaterThan(0));
    expect(find.text('b.pdf'), findsOneWidget);
    expect(find.text('стр. 1 / 3'), findsOneWidget);
    expect(find.byKey(MediaPdfScreen.pagesKey), findsOneWidget);
    await _close(tester);
  });

  testWidgets('зум: шаг, «по ширине» и границы кнопок', (tester) async {
    await _pump(
      tester,
      _screen(specs: [_pdf('a.pdf')], source: source),
    );

    Text zoomLabel() => tester.widget<Text>(
          find.descendant(
            of: find.byKey(MediaPdfScreen.zoomLabelKey),
            matching: find.byType(Text),
          ),
        );

    expect(zoomLabel().data, '100%');
    // На «вписано по ширине» уменьшать и сбрасывать нечего.
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.remove))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.fit_screen))
          .onPressed,
      isNull,
    );

    await tester.tap(find.byTooltip('Увеличить'));
    await tester.pump();
    await tester.pump();
    expect(zoomLabel().data, '125%');

    // Два шага дальше: ширина страницы перешла в следующую корзину, и
    // страница перерисована в большем разрешении — не растянута из мелкой.
    await tester.tap(find.byTooltip('Увеличить'));
    await tester.pump();
    await tester.tap(find.byTooltip('Увеличить'));
    await tester.pump();
    await tester.pump();
    expect(zoomLabel().data, '195%');
    expect(source.widths.last, greaterThan(source.widths.first));

    await tester.tap(find.byTooltip('По ширине'));
    await tester.pump();
    await tester.pump();
    expect(zoomLabel().data, '100%');
    await _close(tester);
  });

  testWidgets('переключение файлов набора и границы списка', (tester) async {
    await _pump(
      tester,
      _screen(
        specs: [_pdf('a.pdf'), _spec('b.png', MediaKind.image), _pdf('c.pdf')],
        source: source,
      ),
    );

    // В начале списка «предыдущий» недоступен.
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.skip_previous),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.byTooltip('Следующий файл'));
    await tester.pump();
    await tester.pump();
    expect(source.opens, ['/root/a.pdf', '/root/c.pdf']);
    expect(find.text('c.pdf'), findsOneWidget);
    // В конце списка «следующий» недоступен.
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.skip_next))
          .onPressed,
      isNull,
    );
    await _close(tester);
  });

  testWidgets('битый файл: сообщение вместо страниц', (tester) async {
    source.fail = true;
    await _pump(
      tester,
      _screen(specs: [_pdf('bad.pdf')], source: source),
    );

    expect(
      find.textContaining('не удалось открыть PDF'),
      findsOneWidget,
    );
    expect(find.byKey(MediaPdfScreen.pagesKey), findsNothing);
    expect(source.pages, isEmpty);
    await _close(tester);
  });

  testWidgets('уход с экрана закрывает источник', (tester) async {
    await _pump(
      tester,
      _screen(specs: [_pdf('a.pdf')], source: source),
    );
    expect(source.closes, 0);
    await _close(tester);
    expect(source.closes, 1);
  });
}
