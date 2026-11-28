// Виджет-тесты MediaGalleryScreen — галерея на весь экран.
//
// Покрываем:
//   • виртуализация: каталог на 10 тыс. картинок строится не целиком —
//     MediaThumb создаются только для видимых ячеек;
//   • папки — плитками (как в прежней галерее редактора): обложка —
//     первая картинка внутри, тап входит внутрь; не-медиа — мимо;
//   • путь в шапке: кликабельные сегменты (переход к папке уровня),
//     значок якоря у папки-«Галереи» и кнопка якоря справа;
//   • скрепка: тап зовёт хозяина и сразу рисует «закреплено»;
//     закреплённый файл при открытии уже повёрнут и «Открепить»;
//   • тап по ячейке ведёт в просмотр (onTap задан у тумбнейла);
//   • выход кнопкой «Назад» возвращает папку галереи (системный «назад»
//     идёт тем же путём — PopScope зовёт тот же _exit);
//   • недоступная и пустая папка — сообщения.
//
// Диска нет: FakeFolderGateway + кэш-заглушка.

import 'dart:io' show Directory;
import 'dart:typed_data' show Uint8List;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/external/external_gateway.dart'
    show ExternalEntry, FakeFolderGateway;
import 'package:py_tasks2/core/files/favorites.dart' show FavoriteItem;
import 'package:py_tasks2/core/media/media_cache.dart';
import 'package:py_tasks2/core/media/media_types.dart' show MediaKind;
import 'package:py_tasks2/state/app_state.dart' show externalGatewayProvider;
import 'package:py_tasks2/state/media_providers.dart'
    show aliasPathResolverProvider, mediaCacheProvider;
import 'package:py_tasks2/ui/appearance.dart' show AppAppearance;
import 'package:py_tasks2/ui/media/media_gallery_screen.dart';
import 'package:py_tasks2/ui/media/media_thumb.dart';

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

ExternalEntry _file(String name, {int size = 4}) => ExternalEntry(
      name: name,
      isFolder: false,
      size: size,
      modified: DateTime.fromMillisecondsSinceEpoch(100),
    );
ExternalEntry _dir(String name) => ExternalEntry(
      name: name,
      isFolder: true,
      size: 0,
      modified: DateTime.fromMillisecondsSinceEpoch(100),
    );

/// Значки скрепки В ПУТИ (у кнопок размер другой).
int _anchorMarks(WidgetTester tester) => tester
    .widgetList<Icon>(find.byIcon(Icons.attach_file))
    .where((i) => i.size == AppAppearance.anchorPathIconSize)
    .length;

void main() {
  late FakeFolderGateway gateway;
  late MediaCache cache;
  late ProviderContainer container;

  void recreate() {
    container.dispose();
    container = ProviderContainer(
      overrides: [
        mediaCacheProvider.overrideWith((ref) async => cache),
        externalGatewayProvider.overrideWithValue(gateway),
        aliasPathResolverProvider.overrideWithValue(
          (aliasOrRef) async => '/abs/$aliasOrRef',
        ),
      ],
    );
  }

  setUp(() {
    gateway = FakeFolderGateway();
    cache = _NoopCache();
    container = ProviderContainer(
      overrides: [
        mediaCacheProvider.overrideWith((ref) async => cache),
        externalGatewayProvider.overrideWithValue(gateway),
        aliasPathResolverProvider.overrideWithValue(
          (aliasOrRef) async => '/abs/$aliasOrRef',
        ),
      ],
    );
  });

  tearDown(() {
    container.dispose();
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    String? folderRef = 'photos',
    String? anchor,
    List<FavoriteItem> pinned = const [],
    List<FavoriteItem> Function()? pinsOf,
    void Function(String alias, String relPath)? onTogglePin,
    void Function(String alias, String folderRel)? onToggleAnchor,
  }) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: MediaGalleryScreen(
            folderRef: folderRef,
            anchor: anchor,
            pinned: pinned,
            pinsOf: pinsOf,
            onTogglePin: onTogglePin,
            onToggleAnchor: onToggleAnchor,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Открыть галерею отдельным маршрутом (как из блока «Файлы») и вернуть
  /// функцию чтения результата — папки, в которой галерею закрыли.
  Future<String? Function()> openViaRoute(
    WidgetTester tester, {
    String? folderRef = 'photos',
    String? anchor,
    void Function(String alias, String folderRel)? onToggleAnchor,
  }) async {
    String? result;
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    result = await openMediaGalleryScreen(
                      context: context,
                      folderRef: folderRef,
                      anchor: anchor,
                      onToggleAnchor: onToggleAnchor,
                    );
                  },
                  child: const Text('открыть'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();
    return () => result;
  }

  testWidgets('10 тыс. картинок: строятся только видимые ячейки',
      (tester) async {
    gateway = FakeFolderGateway(folders: {
      '/abs/photos': [
        for (var i = 0; i < 10000; i++) _file('p$i.png'),
      ],
    });
    recreate();
    await pumpScreen(tester);

    // Счётчик в шапке — весь каталог.
    expect(find.text('10000'), findsOneWidget);
    // А тумбнейлы созданы только для видимой области, не на весь каталог.
    final built = tester.widgetList<MediaThumb>(find.byType(MediaThumb)).length;
    expect(built, greaterThan(0));
    expect(built, lessThan(200));
  });

  testWidgets('папки — плитками, не-медиа отфильтрованы', (tester) async {
    gateway = FakeFolderGateway(folders: {
      '/abs/photos': [
        _dir('2026'),
        _file('a.png'),
        _file('readme.txt'),
      ],
    });
    recreate();
    await pumpScreen(tester);

    expect(find.byType(MediaThumb), findsOneWidget); // только a.png
    expect(find.text('2026'), findsOneWidget); // плитка папки
    expect(find.text('1'), findsOneWidget); // счётчик медиа
  });

  testWidgets('папка: обложка — первая картинка внутри, тап входит',
      (tester) async {
    gateway = FakeFolderGateway(folders: {
      '/abs/photos': [_dir('2026'), _file('a.png')],
      '/abs/photos/2026': [_file('inside.png')],
    });
    recreate();
    await pumpScreen(tester);

    // Обложка папки + a.png.
    expect(find.byType(MediaThumb), findsNWidgets(2));

    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();

    // Внутри: путь photos / 2026 и один файл (имён на плитках нет —
    // смотрим, что за тумбнейл построен).
    expect(find.text('photos'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget); // сегмент пути
    final thumbs =
        tester.widgetList<MediaThumb>(find.byType(MediaThumb)).toList();
    expect(thumbs.length, 1);
    expect(thumbs.first.spec.name, 'inside.png');
  });

  testWidgets('путь: сегменты кликабельны — переход к алиасу', (tester) async {
    gateway = FakeFolderGateway(folders: {
      '/abs/photos': [_dir('2026'), _file('root.png')],
      '/abs/photos/2026': [_file('inside.png')],
    });
    recreate();
    await pumpScreen(tester, folderRef: 'photos/2026');

    expect(find.text('photos'), findsOneWidget);
    expect(
      tester
          .widgetList<MediaThumb>(find.byType(MediaThumb))
          .map((t) => t.spec.name)
          .toList(),
      ['inside.png'],
    );

    await tester.tap(find.text('photos'));
    await tester.pumpAndSettle();

    // Уровень алиаса: папка «2026» (с обложкой) и root.png.
    final thumbs = tester
        .widgetList<MediaThumb>(find.byType(MediaThumb))
        .map((t) => t.spec.name)
        .toList();
    expect(thumbs.contains('root.png'), isTrue);
    expect(thumbs.contains('inside.png'), isTrue); // обложка папки 2026
    expect(find.text('2026'), findsOneWidget); // плитка папки
  });

  testWidgets('якорь: кнопка в шапке ставит и снимает признак',
      (tester) async {
    gateway = FakeFolderGateway(folders: {
      '/abs/photos': [_file('a.png')],
    });
    recreate();
    final calls = <(String, String)>[];
    await pumpScreen(
      tester,
      onToggleAnchor: (a, f) => calls.add((a, f)),
    );

    expect(find.byTooltip('Сделать «Галереей»'), findsOneWidget);
    expect(_anchorMarks(tester), 0);

    await tester.tap(find.byTooltip('Сделать «Галереей»'));
    await tester.pumpAndSettle();

    expect(calls, [('photos', '')]);
    expect(find.byTooltip('Снять «Галерею»'), findsOneWidget);
    expect(_anchorMarks(tester), 1);

    await tester.tap(find.byTooltip('Снять «Галерею»'));
    await tester.pumpAndSettle();

    expect(calls.length, 2);
    expect(find.byTooltip('Сделать «Галереей»'), findsOneWidget);
    expect(_anchorMarks(tester), 0);
  });

  testWidgets('якорь при открытии: значок в пути и «Снять»', (tester) async {
    gateway = FakeFolderGateway(folders: {
      '/abs/photos/2026': [_file('a.png')],
    });
    recreate();
    await pumpScreen(tester, folderRef: 'photos/2026', anchor: 'photos/2026');

    expect(find.byTooltip('Снять «Галерею»'), findsOneWidget);
    expect(_anchorMarks(tester), 1);
  });

  testWidgets('скрепка: тап зовёт хозяина и сразу «закреплено»',
      (tester) async {
    gateway = FakeFolderGateway(folders: {
      '/abs/photos': [_file('a.png'), _file('b.jpg')],
    });
    recreate();
    final calls = <(String, String)>[];
    await pumpScreen(
      tester,
      onTogglePin: (alias, relPath) => calls.add((alias, relPath)),
      pinsOf: () => const [],
    );

    expect(find.byTooltip('Закрепить'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Закрепить').first);
    await tester.pumpAndSettle();

    expect(calls, [('photos', 'a.png')]);
    expect(find.byTooltip('Открепить'), findsOneWidget);
    expect(find.byTooltip('Закрепить'), findsOneWidget);
  });

  testWidgets('закреплённый файл при открытии уже закреплён', (tester) async {
    gateway = FakeFolderGateway(folders: {
      '/abs/photos': [_file('a.png'), _file('b.jpg')],
    });
    recreate();
    await pumpScreen(
      tester,
      pinned: const [FavoriteItem(alias: 'photos', relPath: 'b.jpg')],
      onTogglePin: (_, __) {},
    );

    expect(find.byTooltip('Открепить'), findsOneWidget);
    expect(find.byTooltip('Закрепить'), findsOneWidget);
  });

  testWidgets('тап по ячейке ведёт в полноэкранный просмотр',
      (tester) async {
    gateway = FakeFolderGateway(folders: {
      '/abs/photos': [_file('a.png'), _file('b.jpg')],
    });
    recreate();
    await pumpScreen(tester);

    final thumbs = tester.widgetList<MediaThumb>(find.byType(MediaThumb));
    expect(thumbs.length, 2);
    expect(thumbs.every((t) => t.onTap != null), isTrue);
  });

  testWidgets('выход кнопкой возвращает папку галереи', (tester) async {
    gateway = FakeFolderGateway(folders: {
      '/abs/photos': [_dir('2026'), _file('root.png')],
      '/abs/photos/2026': [_file('inside.png')],
    });
    recreate();
    final result = await openViaRoute(tester);

    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();

    expect(result(), 'photos/2026');
  });

  testWidgets('папка недоступна — сообщение', (tester) async {
    // gateway пуст: '/abs/photos' нет → listDirectory вернёт null.
    await pumpScreen(tester);
    expect(find.text('Папка недоступна'), findsOneWidget);
  });

  testWidgets('пустая папка — «пусто»', (tester) async {
    gateway = FakeFolderGateway(folders: {'/abs/photos': const []});
    recreate();
    await pumpScreen(tester);
    expect(find.text('пусто'), findsOneWidget);
  });

  testWidgets('без папки (folderRef = null) — «Папка не задана»',
      (tester) async {
    await pumpScreen(tester, folderRef: null);
    expect(find.text('Папка не задана'), findsOneWidget);
  });
}
