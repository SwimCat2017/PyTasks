// ─────────────────────────────────────────────────────────────────────────
// media_thumb_source.dart — откуда брать «первые N» тумбнейлов для строки
//
// Логика «что показать в превью» отделена от UI. Отвечает на вопрос:
//   «дай мне до N первых медиа-файлов этой задачи (галерея или
//    вложения), в порядке отображения».
//
// Правила:
//   • сперва закреплённые файлы задачи (код 24) — в порядке добавления;
//   • затем медиа папки-«Галереи» (код 23): корень = алиас+подпапка из
//     кода 21; берём первые N медиа-файлов уровня (папки в превью строки
//     НЕ раскрываем — это работа галереи в 1C). Если путь битый
//     или шлюз вернул null — галерея пропускается.
//   • превью рисуется по типу: у картинки — сам файл, у видео — кадр,
//     у PDF — первая страница, у аудио и закреплённого файла без превью
//     (txt, документ) — иконка типа (mediaThumbPlanOf). У таких ячеек
//     без превью иконка в левом верхнем углу, под ней — название из
//     свойств или имя файла (txt — книга, прочие — общий значок).
//   • N = cols * rows из merge(previewOverride, global).
//
// Рядом живёт выбор корзины ширины тумбнейла (kMediaThumbBuckets и
// mediaThumbBucketFor): это тоже чистая функция без UI и диска.
//
// Здесь же — ПРАВИЛА превью для типов без готовой картинки (что рисовать
// и с какой секунды брать кадр видео). Сами рендереры (media_kit, pdfx)
// живут отдельно — media_thumb_frames.dart: плагины сюда не тянем, чтобы
// этот файл оставался чистым и тестировался без платформы.
//
// Никакого кэша и никакого состояния — чистые функции над attrs,
// алиасами и шлюзом. Тестируется без UI.
// ─────────────────────────────────────────────────────────────────────────

import '../db/app_database.dart' show FieldCodes;
import '../external/external_gateway.dart' show ExternalFolderGateway;
import '../external/files_state_store.dart' show normalizeFileKey;
import 'media_gallery.dart' show attachmentsOf, isGalleryTask;
import 'media_preview.dart' show MediaPreviewOverride;
import 'media_types.dart' show MediaKind, MediaTypes;

/// Один элемент для тумбнейла в строке списка.
class MediaThumbSpec {
  const MediaThumbSpec({
    required this.alias,
    required this.relPath,
    required this.kind,
    required this.name,
    this.title,
    required this.size,
    required this.mtimeMs,
  });

  /// Алиас, к которому принадлежит файл.
  final String alias;

  /// Путь внутри алиаса ('/' как разделитель).
  final String relPath;

  /// Тип медиа: image/video/audio/pdf, у закреплённого файла без превью —
  /// file. Решает, какой тумбнейл рисовать.
  final MediaKind kind;

  /// Имя файла — для отладки, тултипа, отображения.
  final String name;

  /// Название из свойств файла (files_states.title). Пусто/null — в
  /// подписи показывается имя файла.
  final String? title;

  /// Размер и mtime (мс) — часть ключа кэша. Для вложений мы их
  /// узнаем по stat; для галереи — из ExternalEntry.modified.
  final int size;
  final int mtimeMs;

  /// Подпись ячейки без превью: название из свойств, иначе имя файла
  /// (с расширением, как его видит пользователь).
  String get displayName {
    final t = title?.trim();
    return (t == null || t.isEmpty) ? name : t;
  }

  /// Копия с названием из свойств. Сравнение spec название не учитывает:
  /// для кэша и раскладки это тот же файл.
  MediaThumbSpec withTitle(String? title) => MediaThumbSpec(
        alias: alias,
        relPath: relPath,
        kind: kind,
        name: name,
        title: title,
        size: size,
        mtimeMs: mtimeMs,
      );

  @override
  bool operator ==(Object other) =>
      other is MediaThumbSpec &&
      other.alias == alias &&
      other.relPath == relPath &&
      other.size == size &&
      other.mtimeMs == mtimeMs;

  @override
  int get hashCode => Object.hash(alias, relPath, size, mtimeMs);
}

/// Ключ files_states для файла: «алиас/подпуть/имя». Одна функция на всех
/// потребителей (строка списка, полноэкранный просмотр, свойства, панель,
/// блок «Закреплено») — ключи не разъедутся.
String fileKeyOf(String alias, String relPath) {
  final i = relPath.lastIndexOf('/');
  final sub = i < 0 ? '' : relPath.substring(0, i);
  final name = i < 0 ? relPath : relPath.substring(i + 1);
  return normalizeFileKey(alias, sub, name);
}

/// Ключ files_states для spec.
String fileKeyOfSpec(MediaThumbSpec spec) =>
    fileKeyOf(spec.alias, spec.relPath);

/// Разрешить алиас в абсолютный путь. Отдельный тип, чтобы логика
/// 1B не зависела от того, как алиасы хранятся в базе: тест передаёт
/// простую функцию, продакшн — обёртку над folder_alias_repository.
typedef AliasPathResolver = Future<String?> Function(String alias);

// ── Корзины ширины тумбнейла ──────────────────────────────────────────────
//
// Кэш хранит тумбнейл не «на любой размер», а по корзинам — степеням
// двойки. Ячейка 60 px просит 64, ячейка 300 px — 512. Так один и тот
// же файл не мылится на большом экране (первая сгенерированная мелкая
// версия раньше отдавалась всем размерам) и не плодит файлы на каждый
// пиксель ширины.

/// Корзины ширины тумбнейла, физические px. Степени двойки.
const List<int> kMediaThumbBuckets = <int>[64, 128, 256, 512, 1024, 2048];

/// Самая мелкая корзина.
int get kMediaThumbMinBucket => kMediaThumbBuckets.first;

/// Самая крупная корзина. Она же предел запроса ширины: больше не
/// генерим даже на 4K-экране.
int get kMediaThumbMaxBucket => kMediaThumbBuckets.last;

/// Корзина для нужной ширины [targetWidthPx]: ближайшая корзина
/// **не меньше** нужной (вверх, а не вниз — вниз значит мыло), но не
/// меньше минимальной и не больше максимальной.
int mediaThumbBucketFor(double targetWidthPx) {
  if (targetWidthPx.isNaN) return kMediaThumbMinBucket;
  if (targetWidthPx <= kMediaThumbMinBucket) return kMediaThumbMinBucket;
  for (final b in kMediaThumbBuckets) {
    if (b >= targetWidthPx) return b;
  }
  return kMediaThumbMaxBucket;
}

/// Требуемая физическая ширина тумбнейла: логическая ширина ячейки ×
/// devicePixelRatio, но не больше максимальной корзины (решение плана
/// «не больше 2048»). Некорректные размеры (0/NaN/∞) — минимальная
/// корзина: показать хоть что-то лучше, чем ничего.
double mediaThumbRequestedWidth(double logicalWidth, double devicePixelRatio) {
  if (logicalWidth.isNaN || devicePixelRatio.isNaN) return 0;
  if (logicalWidth <= 0 || devicePixelRatio <= 0) return 0;
  final px = logicalWidth * devicePixelRatio;
  if (px.isInfinite) return kMediaThumbMaxBucket.toDouble();
  return px > kMediaThumbMaxBucket ? kMediaThumbMaxBucket.toDouble() : px;
}

/// Ширина, с которой реально генерим тумбнейл: не больше натуральной.
/// Растягивать картинку запрещено (решение 2 «не увеличивать»), поэтому
/// маленький файл в большой ячейке кодируется в своём размере.
int mediaThumbWidthFor({
  required int naturalWidth,
  required int requestedWidth,
}) {
  if (naturalWidth <= 0) return requestedWidth <= 0 ? 1 : requestedWidth;
  if (requestedWidth <= 0) return naturalWidth;
  return naturalWidth < requestedWidth ? naturalWidth : requestedWidth;
}

/// Корзины меньше [bucket] — от крупной к мелкой. По ним ищем «что уже
/// есть», пока нужная корзина генерируется: показать чуть мыльную
/// версию лучше, чем пустую заглушку.
List<int> smallerMediaThumbBuckets(int bucket) {
  final out = <int>[];
  for (final b in kMediaThumbBuckets) {
    if (b < bucket) out.add(b);
  }
  return out.reversed.toList();
}

/// Взять «первые [limit]» тумбнейлов для задачи. Порядок показа в
/// строке списка (согласован):
///   1. закреплённые файлы задачи (код 24) — в порядке добавления;
///   2. медиа папки-«Галереи» (код 23) — добирают остаток лимита.
/// Раньше галерея вытесняла вложения целиком: закреплённые файлы
/// «терялись» в строке задачи-папки. Один и тот же файл, попавший и в
/// закреплённые, и в листинг галереи, показывается один раз.
///
/// [limit] — общее число тумбнейлов (cols * rows). [resolver] нужен
/// только для галереи: чтобы узнать абсолютный путь алиаса и листить
/// его через шлюз. Для вложений не зовётся.
///
/// [includeAttachments] / [includeGallery] — источники, включённые
/// настройкой вида задачи («Закреплено» и «Медиа»). false — источник
/// не запрашивается вовсе (в том числе не листится папка галереи).
Future<List<MediaThumbSpec>> firstThumbsOfTask({
  required Map<int, String> attrs,
  required int limit,
  required ExternalFolderGateway gateway,
  required AliasPathResolver resolver,
  required MediaPreviewOverride globalPreview,
  bool includeAttachments = true,
  bool includeGallery = true,
}) async {
  if (limit <= 0) return const [];

  final out = <MediaThumbSpec>[];
  // Ключи уже показанных файлов: «алиас\0путь». Дубликат из галереи
  // не должен занимать вторую ячейку.
  final seen = <String>{};

  // 1. Закреплённые файлы (код 24) — первыми и ЛЮБОГО типа: если кадра
  // у файла нет (txt, документ, архив), ячейка всё равно нужна — в ней
  // имя файла (или название из свойств) и иконка типа.
  if (includeAttachments) {
    for (final a in attachmentsOf(attrs)) {
      if (out.length >= limit) break;
      final kind = MediaTypes.kindOf(a.relPath) ?? MediaKind.file;
      // Размер/mtime для вложений дорого брать через stat каждого файла
      // на этом шаге (и шлюз не отдаёт их без листинга папки). Кладём
      // нули: ключ кэша будет (alias, relPath, 0, 0). Если файл
      // изменится — вложения пользователь правит вручную, кэш переживёт.
      final spec = MediaThumbSpec(
        alias: a.alias,
        relPath: a.relPath,
        kind: kind,
        name: _basename(a.relPath),
        size: 0,
        mtimeMs: 0,
      );
      if (!seen.add(_specKey(spec))) continue;
      out.add(spec);
    }
  }

  // 2. Медиа из папки-«Галереи» — остаток лимита.
  if (!includeGallery) return out;
  if (out.length >= limit) return out;
  if (!isGalleryTask(attrs)) return out;
  final ref = attrs[FieldCodes.externalFolder];
  if (ref == null || ref.isEmpty) return out;
  // Резолвер (в проде — обёртка над ExternalTree.resolveRoot) сам
  // разбирает «алиас» / «алиас/подпапка» и возвращает полный путь.
  // Своё склеивание не нужно — и не должно быть: правило разрешения
  // живёт в одном месте (external_tree.dart).
  final fullPath = await resolver(ref);
  if (fullPath == null || fullPath.isEmpty) return out;
  final entries = await gateway.listDirectory(fullPath);
  if (entries == null) return out;

  // Алиас и подпапка — только для формирования relPath в кэше
  // (уникальность ключа тумбнейла). Имя алиаса — до первого '/',
  // подпапка — после.
  final split = _splitAliasAndSub(ref);
  if (split == null) return out;
  final aliasName = split.$1;
  final sub = split.$2;

  // Шлюз уже отдаёт канонический порядок (папки → файлы, по имени).
  for (final e in entries) {
    if (out.length >= limit) break;
    if (e.isFolder) continue; // в превью строки папки не раскрываем
    final kind = MediaTypes.kindOf(e.name);
    if (kind == null) continue;
    final spec = MediaThumbSpec(
      alias: aliasName,
      relPath: sub.isEmpty ? e.name : '$sub/${e.name}',
      kind: kind,
      name: e.name,
      size: e.size,
      mtimeMs: e.modified.millisecondsSinceEpoch,
    );
    if (!seen.add(_specKey(spec))) continue;
    out.add(spec);
  }
  return out;
}

/// Ключ «тот же файл»: алиас + путь внутри него.
String _specKey(MediaThumbSpec s) => '${s.alias}\u0000${s.relPath}';

/// Разбить «алиас» или «алиас/подпапка» на (алиас, подпапка).
/// Пусто или одна '/' — null. Пустая подпапка допустима ('alias').
(String, String)? _splitAliasAndSub(String ref) {
  final i = ref.indexOf('/');
  if (i < 0) {
    return ref.isEmpty ? null : (ref, '');
  }
  final alias = ref.substring(0, i);
  if (alias.isEmpty) return null;
  final sub = ref.substring(i + 1);
  return (alias, sub);
}

String _basename(String relPath) {
  final i = relPath.lastIndexOf('/');
  return i < 0 ? relPath : relPath.substring(i + 1);
}

// ── Правила превью по типу ────────────────────────────────────────────────
//
// Кэш и корзины ширины общие для всех типов (media_cache.dart), разница
// только в том, ОТКУДА берётся кадр. Решение — чистая функция: UI его
// спрашивает, тест проверяет без диска и плагинов.

/// Откуда берётся превью файла этого типа.
enum MediaThumbPlan {
  /// Кадр лежит в самом файле — читаем и ужимаем до корзины (как раньше).
  image,

  /// Кадра нет — снимаем с проигрывателя (media_kit, кадр на N-й секунде).
  videoFrame,

  /// Кадра нет — рендерим первую страницу (pdfx) сразу в JPEG корзины.
  pdfFirstPage,

  /// Картинки нет вовсе (аудио, файл без превью): в ячейке остаётся
  /// иконка типа и подпись под ней (если передана). Обложку из метаданных
  /// не берём — в этой итерации её взять нечем.
  icon,
}

/// Чем рисовать превью файла этого типа.
MediaThumbPlan mediaThumbPlanOf(MediaKind kind) {
  switch (kind) {
    case MediaKind.image:
      return MediaThumbPlan.image;
    case MediaKind.video:
      return MediaThumbPlan.videoFrame;
    case MediaKind.pdf:
      return MediaThumbPlan.pdfFirstPage;
    case MediaKind.audio:
      return MediaThumbPlan.icon;
    case MediaKind.file:
      // Файл без кадра: показываем имя (название) и иконку типа.
      return MediaThumbPlan.icon;
  }
}

/// Есть ли у типа превью-картинка (а не только иконка). По ней решается,
/// спрашивать ли кэш и ставить ли генерацию в очередь.
bool mediaThumbPlanHasPicture(MediaThumbPlan plan) =>
    plan != MediaThumbPlan.icon;

/// С какой секунды видео брать кадр-обложку.
///
/// Первый кадр часто чёрный (заставка/фейд), поэтому берём секунду
/// [seconds] (mediaVideoThumbSeconds из core/config.dart), но не ДАЛЬШЕ
/// середины: у трёхсекундного ролика «первая секунда» ещё осмысленна, а у
/// трёхсот миллисекунд — уже за концом, и mpv отдал бы последний кадр на
/// границе. Нулевая или неизвестная длительность — запрошенная секунда
/// как есть.
Duration videoThumbPositionOf(Duration duration, {required int seconds}) {
  final wanted = Duration(seconds: seconds < 0 ? 0 : seconds);
  if (duration <= Duration.zero) return wanted;
  final half = duration ~/ 2;
  return wanted <= half ? wanted : half;
}