// ─────────────────────────────────────────────────────────────────────────
// justified_preview.dart — превью строки списка по пропорциям картинок
//
// MediaGrid рисует равные ячейки с обрезкой — это правильно для галерей,
// но в строке списка картинка должна быть видна целиком, а строки —
// получаться разной высоты, как в фотоальбомах. Здесь именно это:
// «прижатая» раскладка (justified), без обрезки.
//
// Решения:
//   • строка собирается жадно: добавляем картинки, пока сумма пропорций
//     ≤ X/Y; картинка, после которой сумма стала больше X/Y, строку и
//     закрывает; cols — максимум в строке, null — без ограничения;
//   • зазоры между картинками по горизонтали — НЕ МЕНЬШЕ [gap] (2 px,
//     иначе картинки сливаются): g = (X - Σw) / n ≥ gap, поля по краям
//     g/2; на столько же ужимается высота строки, если по ширине
//     картинки не помещаются с зазорами;
//   • между строками — НЕ МЕНЬШЕ [rowGap] (2 px);
//   • «высотная» строка: h = min(Y, минимум натуральных высот строки);
//     «ширинная»: h задаёт ширина (натуральная высота маленькой картинки
//     строку не ужимает); в обоих случаях h не больше, чем позволяет
//     ширина с зазорами; w_i = aspect_i * h; картинка ниже натуральной
//     высоты — по центру своей ячейки, без растягивания;
//   • одна картинка — всегда без «ширинного» растяжения: высота
//     = min(Y, натуральная), по бокам равные поля;
//   • ширины ячеек — по ФАКТИЧЕСКИМ пропорциям нарисованного тумбнейла
//     (голова файла врёт при повороте EXIF и на незнакомых форматах):
//     разошлись — строка пересчитывается один раз на файл, и зазоры у
//     всех картинок становятся одинаковыми;
//   • пока пропорции не пришли — плейсхолдеры той же геометрии, после
//     прихода — ОДИН пересчёт (не мигание на каждый кадр).
//
// Сам алгоритм — чистая функция над числами (layoutJustified): его и
// проверяют тесты, без дерева виджетов. Виджет только меряет ширину,
// спрашивает пропорции (MediaDimensionsReader) и расставляет ячейки.
//
// Серого фона и рамочки у ячеек здесь нет (framed: false у MediaThumb):
// в строке списка — только изображение.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:typed_data' show Uint8List;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../core/debug_trace.dart'; // ВРЕМЕННО: трассировка
import '../../core/media/media_cache.dart';
import '../../core/media/media_dimensions.dart' show MediaDimensions;
import '../../core/media/media_thumb_source.dart' show MediaThumbSpec;
import '../../core/media/media_types.dart' show MediaKind;
import '../appearance.dart';
import 'media_thumb.dart';

// ── Модель раскладки (чистая, без Flutter-дерева) ────────────────────────

/// Пропорции одного элемента: [aspect] — ширина/высота, [naturalHeight] —
/// натуральная высота в пикселях. null в [aspect] — пропорции ещё не
/// пришли (или файл не картинка): элемент рисуется квадратной заглушкой.
class JustifiedAspect {
  const JustifiedAspect({this.aspect, this.naturalHeight});

  final double? aspect;
  final double? naturalHeight;
}

/// Прямоугольник одного превью. Координаты — от левого верхнего угла
/// блока превью, в логических пикселях.
class JustifiedBox {
  const JustifiedBox({
    required this.index,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  /// Индекс spec в исходном списке (тап → правильный элемент).
  final int index;

  final double left;
  final double top;
  final double width;
  final double height;

  @override
  String toString() =>
      'JustifiedBox(#$index ${width.toStringAsFixed(1)}x'
      '${height.toStringAsFixed(1)} @${left.toStringAsFixed(1)},'
      '${top.toStringAsFixed(1)})';
}

/// Одна строка раскладки.
class JustifiedRow {
  const JustifiedRow({
    required this.top,
    required this.height,
    required this.boxes,
  });

  final double top;
  final double height;
  final List<JustifiedBox> boxes;
}

/// Раскладка целиком: строки сверху вниз, с зазором между ними.
class JustifiedLayout {
  const JustifiedLayout(this.rows);

  static const JustifiedLayout empty = JustifiedLayout(<JustifiedRow>[]);

  final List<JustifiedRow> rows;

  bool get isEmpty => rows.isEmpty;

  /// Высота блока — от верха первой до низа последней строки.
  double get height => rows.isEmpty ? 0.0 : rows.last.top + rows.last.height;

  /// Все прямоугольники подряд (порядок — как на экране).
  List<JustifiedBox> get boxes =>
      <JustifiedBox>[for (final row in rows) ...row.boxes];
}

/// Построить раскладку. [width] — доступная ширина X, [maxRowHeight] —
/// максимум высоты строки Y, [cols] — максимум картинок в строке
/// (null или ≤ 0 — без ограничения: сколько поместится по ширине),
/// [rows] — максимум строк. [gap] — минимальный зазор между картинками
/// по горизонтали, [rowGap] — минимальный зазор между строками.
JustifiedLayout layoutJustified({
  required List<JustifiedAspect> items,
  required double width,
  required double maxRowHeight,
  required int? cols,
  required int rows,
  required double gap,
  required double rowGap,
}) {
  if (items.isEmpty ||
      !width.isFinite ||
      width <= 0 ||
      !maxRowHeight.isFinite ||
      maxRowHeight <= 0 ||
      rows <= 0) {
    return JustifiedLayout.empty;
  }

  final gapMin = (gap.isFinite && gap > 0) ? gap : 0.0;
  final rowGapMin = (rowGap.isFinite && rowGap > 0) ? rowGap : 0.0;
  final maxPerRow = (cols == null || cols <= 0) ? items.length : cols;
  // Порог «уложились по высоте»: Σaspect ≤ X/Y.
  final threshold = width / maxRowHeight;

  final out = <JustifiedRow>[];
  var i = 0;
  var top = 0.0;
  while (i < items.length && out.length < rows) {
    final start = i;
    var sum = 0.0;
    while (i < items.length && (i - start) < maxPerRow) {
      sum += _aspectOrOne(items[i].aspect);
      i++;
      // Картинка, переполнившая ширину, закрывает строку.
      if (sum > threshold) break;
    }

    final row = _layoutRow(
      group: items.sublist(start, i),
      start: start,
      sum: sum,
      width: width,
      maxRowHeight: maxRowHeight,
      gap: gapMin,
      top: top,
    );
    out.add(row);
    top += row.height + rowGapMin;
  }
  return JustifiedLayout(out);
}

/// Одна строка: высота ограничена настройкой, натуральными высотами и
/// шириной с обязательными зазорами; картинки расставлены с равными
/// зазорами и полями по краям.
JustifiedRow _layoutRow({
  required List<JustifiedAspect> group,
  required int start,
  required double sum,
  required double width,
  required double maxRowHeight,
  required double gap,
  required double top,
}) {
  final n = group.length;

  var naturalMin = double.infinity;
  for (final item in group) {
    final natural = item.naturalHeight;
    if (natural != null && natural > 0 && natural < naturalMin) {
      naturalMin = natural;
    }
  }

  // «Высотная» строка: рост до Y, но не выше натуральной высоты.
  // «Ширинная» (не уложилась по высоте): высоту задаёт ширина, иначе
  // маленькая по высоте картинка оставила бы пустые поля у всей строки —
  // она встанет по центру своей ячейки ниже. Одиночная картинка — всегда
  // «высотная»: выше натуральной не растягиваем.
  final widthRow = n > 1 && sum > width / maxRowHeight;
  var height = widthRow
      ? maxRowHeight
      : (naturalMin < maxRowHeight ? naturalMin : maxRowHeight);

  if (sum > 0 && n > 0) {
    // Зазоры съедают ширину: (n-1) внутренних + две половины по краям =
    // ровно n долей по g. Для одной картинки зазор не нужен. Совсем узко
    // (зазоры физически не влезают) — отдаём ширину картинкам.
    final gapTotal = (n > 1 && width - n * gap > 0) ? n * gap : 0.0;
    final budget = width - gapTotal;
    final byWidth = budget > 0 ? budget / sum : 0.0;
    if (byWidth < height) height = byWidth;
  }
  if (height < 0) height = 0;

  // Зазор по факту: больше минимума, если высота строки ограничена Y или
  // натуральными высотами (ширинная строка — ровно минимум).
  final gapActual = n == 0 ? 0.0 : (width - sum * height) / n;
  final safeGap = gapActual < 0 ? 0.0 : gapActual;

  final boxes = <JustifiedBox>[];
  var left = safeGap / 2;
  for (var k = 0; k < n; k++) {
    final aspect = _aspectOrOne(group[k].aspect);
    final cellWidth = aspect * height;
    final natural = group[k].naturalHeight;
    // Не растягивать выше натуральной высоты: маленькая картинка стоит
    // по центру своей ячейки (решение «не увеличивать»).
    final imageHeight =
        (natural != null && natural > 0 && natural < height) ? natural : height;
    final imageWidth = aspect * imageHeight;
    boxes.add(JustifiedBox(
      index: start + k,
      left: left + (cellWidth - imageWidth) / 2,
      top: top + (height - imageHeight) / 2,
      width: imageWidth,
      height: imageHeight,
    ));
    left += cellWidth + safeGap;
  }
  return JustifiedRow(top: top, height: height, boxes: boxes);
}

/// Пропорция с защитой от мусора: null/NaN/0/∞ — квадрат.
double _aspectOrOne(double? aspect) {
  if (aspect == null || aspect.isNaN || aspect.isInfinite || aspect <= 0) {
    return 1.0;
  }
  return aspect;
}

// ── Виджет ────────────────────────────────────────────────────────────────

/// Как узнать пропорции файла по абсолютному пути (реализация —
/// MediaDimensionsReader; в тестах — фейковая функция).
typedef MediaDimensionsResolver = Future<MediaDimensions?> Function(
  String absPath,
);

// ── Пропорции, замеренные по готовому тумбнейлу (общие на сеанс) ─────────
//
// Голова исходника может дать НЕ ту пропорцию, с которой картинка рисуется:
// JPEG с поворотом EXIF (ширина и высота меняются местами), формат, который
// мы не разбираем, — и тогда ячейка шире картинки, а зазоры вокруг неё
// больше, чем у соседей. Тумбнейл — это уже готовое изображение, его
// пропорции и есть правда для раскладки: как только он появился, строка
// пересчитывается ОДИН раз (один файл — один пересчёт).
//
// Кэш общий на сеанс: строки списка пересоздаются при прокрутке, и без
// него «кривая» ячейка мигала бы снова и снова.
final Map<String, double> _measuredAspects = <String, double>{};

/// Сбросить замеренные пропорции (тесты).
void clearMeasuredAspects() => _measuredAspects.clear();

/// Превью строки списка: картинки без обрезки, строки разной высоты,
/// зазоры не меньше 2 px по горизонтали и между строками. Пустой
/// список — нулевая высота.
class JustifiedPreview extends StatefulWidget {
  const JustifiedPreview({
    super.key,
    required this.specs,
    required this.cache,
    required this.maxRowHeight,
    required this.cols,
    required this.rows,
    required this.pathFor,
    required this.dimensionsOf,
    this.onTapAt,
    this.readFile,
    this.encodeThumb,
  });

  /// Что показывать (порядок отображения = порядок в списке).
  final List<MediaThumbSpec> specs;

  /// Кэш тумбнейлов.
  final MediaCache cache;

  /// Максимальная высота строки, px (Y).
  final double maxRowHeight;

  /// Максимум картинок в строке. null — без ограничения (сколько
  /// поместится по ширине).
  final int? cols;

  /// Максимум строк.
  final int rows;

  /// Абсолютный путь к исходнику по spec.
  final String Function(MediaThumbSpec spec) pathFor;

  /// Пропорции по абсолютному пути (кэш — на стороне резолвера).
  final MediaDimensionsResolver dimensionsOf;

  /// Тап по видимой ячейке: [spec] — нажатая картинка, [visible] — все
  /// показанные (в порядке отображения). Полноэкранный просмотр открывают
  /// по [visible]: листать невидимое незачем.
  final void Function(MediaThumbSpec spec, List<MediaThumbSpec> visible)?
      onTapAt;

  /// Прокидываются в MediaThumb как тестовые хуки (реальные чтение и
  /// декод в widget-тестах не проходят). null — настоящие реализации.
  final Future<Uint8List?> Function(String path)? readFile;
  final Future<Uint8List?> Function(Uint8List raw, int targetWidth)?
      encodeThumb;

  @override
  State<JustifiedPreview> createState() => _JustifiedPreviewState();
}

class _JustifiedPreviewState extends State<JustifiedPreview> {
  /// Пропорции по абсолютному пути. Нет ключа — ещё не пришли (или файл
  /// не картинка): элемент рисуется заглушкой.
  final Map<String, MediaDimensions?> _dimensions = {};

  /// Поколение загрузки: смена набора specs отменяет старые ответы.
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _loadDimensions();
  }

  @override
  void didUpdateWidget(JustifiedPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.specs, widget.specs) ||
        !identical(oldWidget.cache, widget.cache)) {
      // ВРЕМЕННО: набор картинок сменился — раскладка и тумбнейлы заново.
      trace(
        'preview',
        'specs сменились: было=${oldWidget.specs.length} '
            'стало=${widget.specs.length}',
      );
      _dimensions.clear();
      _loadDimensions();
    }
  }

  /// Спросить пропорции всех картинок ОДИН раз и перестроить один раз.
  /// Видео/аудио и пустые пути не спрашиваем: у них пропорций нет.
  void _loadDimensions() {
    final token = ++_token;
    final specs = widget.specs;
    if (specs.isEmpty) return;

    final paths = <String>[for (final spec in specs) widget.pathFor(spec)];
    final futures = <Future<MediaDimensions?>>[];
    for (var i = 0; i < specs.length; i++) {
      final spec = specs[i];
      final path = paths[i];
      if (spec.kind != MediaKind.image || path.isEmpty) {
        futures.add(Future<MediaDimensions?>.value(null));
      } else {
        futures.add(widget.dimensionsOf(path));
      }
    }

    // ВРЕМЕННО: сколько занял сбор пропорций (чтение голов файлов).
    final t0 = traceNowMs();
    Future.wait(futures).then((results) {
      if (!mounted || token != _token) return;
      // ВРЕМЕННО
      trace(
        'preview',
        'пропорции готовы: ${results.length} шт за ${traceNowMs() - t0}мс',
      );
      setState(() {
        for (var i = 0; i < results.length; i++) {
          _dimensions[paths[i]] = results[i];
        }
      });
    }, onError: (Object _) {
      // Пропорции — удобство раскладки, не повод ронять строку: остаёмся
      // на заглушках.
    });
  }

  @override
  Widget build(BuildContext context) {
    final specs = widget.specs;
    if (specs.isEmpty) return const SizedBox.shrink();

    final paths = <String>[for (final spec in specs) widget.pathFor(spec)];
    final items = <JustifiedAspect>[
      for (var i = 0; i < specs.length; i++) _aspectOf(paths[i]),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = layoutJustified(
          items: items,
          width: constraints.maxWidth,
          maxRowHeight: widget.maxRowHeight,
          cols: widget.cols,
          rows: widget.rows,
          gap: AppAppearance.mediaPreviewGap,
          rowGap: AppAppearance.mediaPreviewGap,
        );
        if (layout.isEmpty) return const SizedBox.shrink();

        final onTapAt = widget.onTapAt;
        final visible = <MediaThumbSpec>[
          for (final box in layout.boxes) specs[box.index],
        ];
        return SizedBox(
          height: layout.height,
          width: constraints.maxWidth,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (final box in layout.boxes)
                Positioned(
                  left: box.left,
                  top: box.top,
                  width: box.width,
                  height: box.height,
                  child: MediaThumb(
                    spec: specs[box.index],
                    cache: widget.cache,
                    sourceAbsPath: paths[box.index],
                    targetWidth: box.width,
                    fit: BoxFit.contain,
                    // В строке списка — только изображение, без серого
                    // фона и рамочки.
                    framed: false,
                    // Подпись показывается, только если картинки нет:
                    // название из свойств или имя файла.
                    label: specs[box.index].displayName,
                    // Крупная иконка файла без превью — почти треть
                    // меньшей стороны ячейки.
                    fallbackIconFactor:
                        AppAppearance.mediaThumbFallbackIconFactor,
                    // Реальные пропорции показанного тумбнейла — для
                    // честных зазоров (голова файла может врать).
                    onMeasuredAspect: (aspect) =>
                        _onMeasuredAspect(paths[box.index], aspect),
                    readFile: widget.readFile,
                    encodeThumb: widget.encodeThumb,
                    onTap: onTapAt == null
                        ? null
                        : () => onTapAt(specs[box.index], visible),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  JustifiedAspect _aspectOf(String path) {
    // Замер по тумбнейлу главнее головы файла: ячейка должна совпадать с
    // тем, что реально рисуется, иначе вокруг картинки лишнее место.
    final measured = _measuredAspects[path];
    final dimensions = _dimensions[path];
    if (measured != null) {
      return JustifiedAspect(
        aspect: measured,
        naturalHeight: dimensions?.height.toDouble(),
      );
    }
    if (dimensions == null) return const JustifiedAspect();
    return JustifiedAspect(
      aspect: dimensions.aspect,
      naturalHeight: dimensions.height.toDouble(),
    );
  }

  /// Тумбнейл показан — знаем его настоящие пропорции. Если они отличаются
  /// от того, по чему раскладка посчитала ячейку, пересчитываем строку
  /// ОДИН раз; дальше значение берётся из кэша сеанса.
  void _onMeasuredAspect(String path, double aspect) {
    if (!aspect.isFinite || aspect <= 0) return;
    if (_measuredAspects.containsKey(path)) return;
    _measuredAspects[path] = aspect;
    // Для раскладки неизвестная пропорция — квадрат; сравниваем с этим.
    final used = _dimensions[path]?.aspect ?? 1.0;
    if (((used / aspect) - 1).abs() < 0.02) return; // пересчитывать нечего
    if (!mounted) return;
    // ВРЕМЕННО: пересчёт раскладки по фактической пропорции тумбнейла.
    trace(
      'preview',
      'пересчёт строки: $path измерено=$aspect было=$used',
    );
    setState(() {});
  }
}
