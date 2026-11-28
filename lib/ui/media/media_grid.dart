// ─────────────────────────────────────────────────────────────────────────
// media_grid.dart — сетка тумбнейлов N×M, единая для строки списка,
// превью галереи и блока вложений
//
// Принимает готовый список MediaThumbSpec и параметры сетки. Никакой
// логики «откуда файлы»: источник собирает вызывающий
// (media_thumb_source.dart для строки, галерея сама листит в 1C).
//
// Размер ячейки считается от ширины контейнера: cols ячеек + (cols-1)
// зазор. Высота ячейки — фиксированная (height из настроек): строки
// сетки получаются ровными, а сами тумбнейлы внутри — cover.
//
// Пустой список — пустой SizedBox (никаких «нет медиа» на белом).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../../core/debug_trace.dart'; // ВРЕМЕННО: трассировка
import '../../core/media/media_cache.dart';
import '../../core/media/media_thumb_source.dart';
import '../appearance.dart';
import 'media_thumb.dart';

/// Сетка тумбнейлов. Раскладка — по столбцам и строкам, все ячейки
/// одинаковые. Тап по ячейке — [onTapAt] (индекс в [specs]) для
/// полноэкранного просмотра (Phase 1D).
class MediaGrid extends StatelessWidget {
  const MediaGrid({
    super.key,
    required this.specs,
    required this.cache,
    required this.cols,
    required this.rows,
    required this.height,
    required this.pathFor,
    this.onTapAt,
  });

  /// Что показывать (в порядке отображения).
  final List<MediaThumbSpec> specs;

  /// Кэш тумбнейлов.
  final MediaCache cache;

  /// Колонок (1..6). Если specs меньше — рисуем сколько есть.
  final int cols;

  /// Строк (1..4). Ограничивает число элементов: рисуем максимум
  /// cols * rows.
  final int rows;

  /// Высота одной строки сетки, px.
  final double height;

  /// Абсолютный путь к исходнику по spec (для чтения и генерации).
  final String Function(MediaThumbSpec spec) pathFor;

  /// Тап по i-й ячейке. null — сетка пассивна.
  final void Function(int i)? onTapAt;

  int get _capacity => cols * rows;

  @override
  Widget build(BuildContext context) {
    if (specs.isEmpty) return const SizedBox.shrink();
    final visible = specs.length > _capacity ? specs.sublist(0, _capacity) : specs;
    final safeCols = cols <= 0 ? 1 : cols;

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalGap = AppAppearance.mediaPreviewGap * (safeCols - 1);
        final cellW = (constraints.maxWidth - totalGap) / safeCols;
        final effectiveCellW = cellW.isFinite && cellW > 0 ? cellW : 40.0;
        final cellH = height > 0 ? height : 40.0;
        // ВРЕМЕННО
        trace(
          'grid',
          'build cells=${visible.length}/$_capacity cols=$safeCols '
              'w=${constraints.maxWidth.toStringAsFixed(0)} '
              'cellW=${effectiveCellW.toStringAsFixed(0)} h=$cellH',
        );

        return Wrap(
          spacing: AppAppearance.mediaPreviewGap,
          runSpacing: AppAppearance.mediaPreviewGap,
          children: [
            for (var i = 0; i < visible.length; i++)
              SizedBox(
                width: effectiveCellW,
                height: cellH,
                child: MediaThumb(
                  spec: visible[i],
                  cache: cache,
                  sourceAbsPath: pathFor(visible[i]),
                  targetWidth: effectiveCellW,
                  onTap: onTapAt == null ? null : () => onTapAt!(i),
                ),
              ),
          ],
        );
      },
    );
  }
}