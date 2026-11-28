import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/db/app_database.dart' show FieldCodes;
import 'package:py_tasks2/core/external/external_gateway.dart'
    show ExternalEntry, FakeFolderGateway;
import 'package:py_tasks2/core/media/media_preview.dart';
import 'package:py_tasks2/core/media/media_thumb_source.dart';
import 'package:py_tasks2/core/media/media_types.dart';

ExternalEntry _file(String name, {int size = 10, int mtimeMs = 1000}) =>
    ExternalEntry(
      name: name, isFolder: false, size: size,
      modified: DateTime.fromMillisecondsSinceEpoch(mtimeMs),
    );
ExternalEntry _dir(String name) => ExternalEntry(
      name: name, isFolder: true, size: 0,
      modified: DateTime.fromMillisecondsSinceEpoch(0),
    );

/// Резолвер для тестов: map ключей — «алиас» или «алиас/подпапка»
/// (как реальное значение кода 21) → абсолютный путь.
AliasPathResolver _resolver(Map<String, String> map) =>
    (ref) async => map[ref];

void main() {
  group('firstThumbsOfTask — обычные вложения (код 24)', () {
    test('limit=0 — пусто, шлюз не зовётся', () async {
      final r = await firstThumbsOfTask(
        attrs: const {},
        limit: 0,
        gateway: FakeFolderGateway(),
        resolver: _resolver(const {}),
        globalPreview: const MediaPreviewOverride(),
      );
      expect(r, isEmpty);
    });

    test('пустые attrs — пусто', () async {
      final r = await firstThumbsOfTask(
        attrs: const {},
        limit: 2,
        gateway: FakeFolderGateway(),
        resolver: _resolver(const {}),
        globalPreview: const MediaPreviewOverride(),
      );
      expect(r, isEmpty);
    });

    test('вложения: файлы любого типа, лимит режет по порядку', () async {
      final attrs = {
        FieldCodes.mediaAttachments:
            '[{"alias":"a","relPath":"x.jpg"},'
            '{"alias":"a","relPath":"readme.txt"},'
            '{"alias":"a","relPath":"y.mp4"},'
            '{"alias":"a","relPath":"z.png"}]',
      };
      final r = await firstThumbsOfTask(
        attrs: attrs,
        limit: 2,
        gateway: FakeFolderGateway(),
        resolver: _resolver(const {'a': '/abs/a'}),
        globalPreview: const MediaPreviewOverride(),
      );
      expect(r.length, 2);
      expect(r[0].name, 'x.jpg');
      expect(r[0].kind, MediaKind.image);
      // txt — не медиа, но закреплённый файл показывается всегда.
      expect(r[1].name, 'readme.txt');
      expect(r[1].kind, MediaKind.file);
    });

    test('вложения: файл без превью получает тип file и имя с расширением',
        () async {
      final attrs = {
        FieldCodes.mediaAttachments:
            '[{"alias":"a","relPath":"readme.txt"},'
            '{"alias":"a","relPath":"docs/report.docx"}]',
      };
      final r = await firstThumbsOfTask(
        attrs: attrs,
        limit: 4,
        gateway: FakeFolderGateway(),
        resolver: _resolver(const {'a': '/abs/a'}),
        globalPreview: const MediaPreviewOverride(),
      );
      expect(r.map((s) => s.name).toList(), ['readme.txt', 'report.docx']);
      expect(r.map((s) => s.kind).toList(), [MediaKind.file, MediaKind.file]);
      expect(r.map((s) => s.displayName).toList(),
          ['readme.txt', 'report.docx']);
    });

    test('displayName: непустое название из свойств важнее имени файла', () {
      const spec = MediaThumbSpec(
        alias: 'a',
        relPath: 'readme.txt',
        kind: MediaKind.file,
        name: 'readme.txt',
        size: 0,
        mtimeMs: 0,
      );
      expect(spec.withTitle('Моя книга').displayName, 'Моя книга');
      expect(spec.withTitle('   ').displayName, 'readme.txt');
      expect(spec.withTitle(null).displayName, 'readme.txt');
    });

    test('fileKeyOf: алиас + подпуть + имя файла', () {
      expect(fileKeyOf('a', 'readme.txt'), 'a/readme.txt');
      expect(fileKeyOf('a', 'docs/report.docx'), 'a/docs/report.docx');
    });

    test('вложения: лимит больше, чем есть — все', () async {
      final attrs = {
        FieldCodes.mediaAttachments:
            '[{"alias":"a","relPath":"x.jpg"}]',
      };
      final r = await firstThumbsOfTask(
        attrs: attrs,
        limit: 4,
        gateway: FakeFolderGateway(),
        resolver: _resolver(const {'a': '/abs/a'}),
        globalPreview: const MediaPreviewOverride(),
      );
      expect(r.length, 1);
    });
  });

  group('firstThumbsOfTask — галерея (код 23)', () {
    test('берёт первые N image-файлов уровня; папки и не-медиа мимо',
        () async {
      final gateway = FakeFolderGateway(folders: {
        '/abs/photos': [
          _dir('sub'), // папка — мимо
          _file('a.jpg'),
          _file('readme.txt'), // не медиа — мимо
          _file('b.png'),
          _file('c.mp4'), // видео тоже медиа — но лимит 2 уже исчерпан
          _file('d.webp'),
        ],
      });
      final r = await firstThumbsOfTask(
        attrs: {
          FieldCodes.mediaGallery: '1',
          FieldCodes.externalFolder: 'photos',
        },
        limit: 2,
        gateway: gateway,
        resolver: _resolver(const {'photos': '/abs/photos'}),
        globalPreview: const MediaPreviewOverride(),
      );
      expect(r.length, 2);
      expect(r[0].name, 'a.jpg');
      expect(r[1].name, 'b.png');
      expect(r[0].alias, 'photos');
      expect(r[0].relPath, 'a.jpg');
    });

    test('подпапка в коде 21: путь резолвится целиком', () async {
      final gateway = FakeFolderGateway(folders: {
        '/abs/photos/2026': [_file('x.jpg')],
      });
      final r = await firstThumbsOfTask(
        attrs: {
          FieldCodes.mediaGallery: '1',
          FieldCodes.externalFolder: 'photos/2026',
        },
        limit: 4,
        gateway: gateway,
        // Резолвер получает «photos/2026» целиком — как в проде.
        resolver: _resolver(const {'photos/2026': '/abs/photos/2026'}),
        globalPreview: const MediaPreviewOverride(),
      );
      expect(r.length, 1);
      expect(r[0].relPath, '2026/x.jpg');
    });

    test('алиас не разрешается — пусто', () async {
      final r = await firstThumbsOfTask(
        attrs: {
          FieldCodes.mediaGallery: '1',
          FieldCodes.externalFolder: 'unknown',
        },
        limit: 4,
        gateway: FakeFolderGateway(),
        resolver: _resolver(const {}),
        globalPreview: const MediaPreviewOverride(),
      );
      expect(r, isEmpty);
    });

    test('папка не читается (шлюз вернул null) — пусто', () async {
      final r = await firstThumbsOfTask(
        attrs: {
          FieldCodes.mediaGallery: '1',
          FieldCodes.externalFolder: 'photos',
        },
        limit: 4,
        gateway: FakeFolderGateway(), // нет folders['/abs/photos']
        resolver: _resolver(const {'photos': '/abs/photos'}),
        globalPreview: const MediaPreviewOverride(),
      );
      expect(r, isEmpty);
    });

    test('нет кода 21 — пусто (папка не задана)', () async {
      final r = await firstThumbsOfTask(
        attrs: {FieldCodes.mediaGallery: '1'},
        limit: 4,
        gateway: FakeFolderGateway(),
        resolver: _resolver(const {}),
        globalPreview: const MediaPreviewOverride(),
      );
      expect(r, isEmpty);
    });
  });

  group('firstThumbsOfTask — порядок: файлы, затем галерея', () {
    test('сначала закреплённые файлы, затем медиа папки-«Галереи»',
        () async {
      final gateway = FakeFolderGateway(folders: {
        '/abs/photos': [_file('a.png'), _file('b.png')],
      });
      final r = await firstThumbsOfTask(
        attrs: {
          FieldCodes.mediaGallery: '1',
          FieldCodes.externalFolder: 'photos',
          FieldCodes.mediaAttachments:
              '[{"alias":"photos","relPath":"pinned.jpg"}]',
        },
        limit: 2,
        gateway: gateway,
        resolver: _resolver(const {'photos': '/abs/photos'}),
        globalPreview: const MediaPreviewOverride(),
      );
      expect(r.map((s) => s.name).toList(), ['pinned.jpg', 'a.png']);
    });

    test('файл и в закреплённых, и в листинге — одна ячейка', () async {
      final gateway = FakeFolderGateway(folders: {
        '/abs/photos': [_file('a.png'), _file('b.png')],
      });
      final r = await firstThumbsOfTask(
        attrs: {
          FieldCodes.mediaGallery: '1',
          FieldCodes.externalFolder: 'photos',
          FieldCodes.mediaAttachments:
              '[{"alias":"photos","relPath":"a.png"}]',
        },
        limit: 5,
        gateway: gateway,
        resolver: _resolver(const {'photos': '/abs/photos'}),
        globalPreview: const MediaPreviewOverride(),
      );
      expect(r.map((s) => s.name).toList(), ['a.png', 'b.png']);
    });

    test('лимит исчерпан закреплёнными — галерея не добавляется', () async {
      final gateway = FakeFolderGateway(folders: {
        '/abs/photos': [_file('a.png')],
      });
      final r = await firstThumbsOfTask(
        attrs: {
          FieldCodes.mediaGallery: '1',
          FieldCodes.externalFolder: 'photos',
          FieldCodes.mediaAttachments:
              '[{"alias":"photos","relPath":"pinned.jpg"}]',
        },
        limit: 1,
        gateway: gateway,
        resolver: _resolver(const {'photos': '/abs/photos'}),
        globalPreview: const MediaPreviewOverride(),
      );
      expect(r.map((s) => s.name).toList(), ['pinned.jpg']);
    });
  });

  group('firstThumbsOfTask — источники скрыты настройкой вида', () {
    const attrs = {
      FieldCodes.mediaGallery: '1',
      FieldCodes.externalFolder: 'photos',
      FieldCodes.mediaAttachments:
          '[{"alias":"photos","relPath":"pinned.jpg"}]',
    };

    test('«Закреплено» скрыто — остаётся только галерея', () async {
      final gateway = FakeFolderGateway(folders: {
        '/abs/photos': [_file('a.png')],
      });
      final r = await firstThumbsOfTask(
        attrs: attrs,
        limit: 5,
        gateway: gateway,
        resolver: _resolver(const {'photos': '/abs/photos'}),
        globalPreview: const MediaPreviewOverride(),
        includeAttachments: false,
      );
      expect(r.map((s) => s.name).toList(), ['a.png']);
    });

    test('«Медиа» скрыто — закреплённые файлы остаются, папка не листится',
        () async {
      final r = await firstThumbsOfTask(
        attrs: attrs,
        limit: 5,
        gateway: FakeFolderGateway(),
        // Резолвер галереи не должен зваться вовсе.
        resolver: (ref) async => throw StateError('галерея скрыта: $ref'),
        globalPreview: const MediaPreviewOverride(),
        includeGallery: false,
      );
      expect(r.map((s) => s.name).toList(), ['pinned.jpg']);
    });

    test('скрыты оба источника — пусто', () async {
      final r = await firstThumbsOfTask(
        attrs: attrs,
        limit: 5,
        gateway: FakeFolderGateway(),
        resolver: (ref) async => throw StateError('галерея скрыта: $ref'),
        globalPreview: const MediaPreviewOverride(),
        includeAttachments: false,
        includeGallery: false,
      );
      expect(r, isEmpty);
    });
  });

  // ── Корзины ширины тумбнейла (фаза 2) ────────────────────────────────
  group('mediaThumbBucketFor', () {
    test('степени двойки — сами себе корзина', () {
      for (final b in kMediaThumbBuckets) {
        expect(mediaThumbBucketFor(b.toDouble()), b, reason: 'bucket $b');
      }
    });

    test('между корзинами — берём вверх (не мылим даунскейлом)', () {
      expect(mediaThumbBucketFor(1), 64);
      expect(mediaThumbBucketFor(63), 64);
      expect(mediaThumbBucketFor(65), 128);
      expect(mediaThumbBucketFor(300), 512);
      expect(mediaThumbBucketFor(1025), 2048);
    });

    test('края: меньше минимума и больше максимума', () {
      expect(mediaThumbBucketFor(0), kMediaThumbMinBucket);
      expect(mediaThumbBucketFor(-100), kMediaThumbMinBucket);
      expect(mediaThumbBucketFor(5000), kMediaThumbMaxBucket);
      expect(mediaThumbBucketFor(2049), kMediaThumbMaxBucket);
      expect(mediaThumbBucketFor(double.nan), kMediaThumbMinBucket);
    });

    test('границы ровно на значении корзины — та же корзина (не выше)', () {
      expect(mediaThumbBucketFor(64), 64);
      expect(mediaThumbBucketFor(64.0001), 128);
      expect(mediaThumbBucketFor(2048), 2048);
    });
  });

  group('mediaThumbRequestedWidth', () {
    test('логическая ширина × dpr', () {
      expect(mediaThumbRequestedWidth(60, 2), 120);
      expect(mediaThumbRequestedWidth(100, 1), 100);
    });

    test('не больше максимальной корзины (2048)', () {
      expect(mediaThumbRequestedWidth(1200, 2), kMediaThumbMaxBucket.toDouble());
      expect(mediaThumbRequestedWidth(600, 3), 1800);
    });

    test('некорректные размеры — 0 (уйдёт в минимальную корзину)', () {
      expect(mediaThumbRequestedWidth(0, 2), 0);
      expect(mediaThumbRequestedWidth(100, 0), 0);
      expect(mediaThumbRequestedWidth(double.nan, 2), 0);
    });
  });

  group('mediaThumbWidthFor — без апскейла', () {
    test('нужно меньше натуральной — берём нужную', () {
      expect(
        mediaThumbWidthFor(naturalWidth: 4000, requestedWidth: 256),
        256,
      );
    });

    test('нужно больше натуральной — берём натуральную', () {
      expect(
        mediaThumbWidthFor(naturalWidth: 300, requestedWidth: 2048),
        300,
      );
    });

    test('нужно ровно натуральную — она и есть', () {
      expect(
        mediaThumbWidthFor(naturalWidth: 512, requestedWidth: 512),
        512,
      );
    });

    test('мусорные входы не дают нуля или отрицательного', () {
      expect(mediaThumbWidthFor(naturalWidth: 0, requestedWidth: 128), 128);
      expect(mediaThumbWidthFor(naturalWidth: 100, requestedWidth: 0), 100);
      expect(mediaThumbWidthFor(naturalWidth: 0, requestedWidth: 0), 1);
    });
  });

  group('smallerMediaThumbBuckets', () {
    test('только меньшие, от крупной к мелкой', () {
      expect(smallerMediaThumbBuckets(256), [128, 64]);
      expect(smallerMediaThumbBuckets(2048), [1024, 512, 256, 128, 64]);
    });

    test('у минимальной меньших нет; неизвестная корзина — все меньше неё',
        () {
      expect(smallerMediaThumbBuckets(64), isEmpty);
      expect(smallerMediaThumbBuckets(100), [64]);
    });
  });

  group('mediaThumbPlanOf — откуда брать превью', () {
    test('картинка — из файла', () {
      expect(mediaThumbPlanOf(MediaKind.image), MediaThumbPlan.image);
      expect(mediaThumbPlanHasPicture(MediaThumbPlan.image), isTrue);
    });

    test('видео — кадр с проигрывателя', () {
      expect(mediaThumbPlanOf(MediaKind.video), MediaThumbPlan.videoFrame);
      expect(mediaThumbPlanHasPicture(MediaThumbPlan.videoFrame), isTrue);
    });

    test('PDF — первая страница', () {
      expect(mediaThumbPlanOf(MediaKind.pdf), MediaThumbPlan.pdfFirstPage);
      expect(mediaThumbPlanHasPicture(MediaThumbPlan.pdfFirstPage), isTrue);
    });

    test('аудио — только иконка, генерацию не ставим', () {
      expect(mediaThumbPlanOf(MediaKind.audio), MediaThumbPlan.icon);
      expect(mediaThumbPlanHasPicture(MediaThumbPlan.icon), isFalse);
    });

    test('файл без превью — тоже только иконка/подпись', () {
      expect(mediaThumbPlanOf(MediaKind.file), MediaThumbPlan.icon);
      expect(mediaThumbPlanHasPicture(MediaThumbPlan.icon), isFalse);
    });
  });

  group('videoThumbPositionOf — секунда кадра-обложки', () {
    test('обычный ролик — запрошенная секунда', () {
      expect(
        videoThumbPositionOf(const Duration(seconds: 30), seconds: 1),
        const Duration(seconds: 1),
      );
    });

    test('короткий ролик — не дальше середины', () {
      // 1.4 с: середина 0.7 с — кадр берём до неё, а не «за концом».
      expect(
        videoThumbPositionOf(const Duration(milliseconds: 1400), seconds: 1),
        const Duration(milliseconds: 700),
      );
      expect(
        videoThumbPositionOf(const Duration(milliseconds: 1400), seconds: 5),
        const Duration(milliseconds: 700),
      );
    });

    test('ровно два запрошенных отрезка — ещё запрошенная', () {
      expect(
        videoThumbPositionOf(const Duration(seconds: 2), seconds: 1),
        const Duration(seconds: 1),
      );
    });

    test('неизвестная длительность — запрошенная секунда как есть', () {
      expect(
        videoThumbPositionOf(Duration.zero, seconds: 1),
        const Duration(seconds: 1),
      );
    });

    test('мусорная секунда (отрицательная) — начало ролика', () {
      expect(
        videoThumbPositionOf(const Duration(seconds: 10), seconds: -3),
        Duration.zero,
      );
    });
  });
}