// ─────────────────────────────────────────────────────────────────────────
// review_preview.dart — содержимое карточки обзора в списке
//
// В карточку попадают только блоки с отметкой «выделен». Блоки делятся на
// разделы по ближайшему заголовку ВЫШЕ: заголовок рисуется один раз над
// своей группой, поэтому несколько выделенных блоков с одним заголовком
// дают одну подпись. Нет заголовка выше (или его название неизвестно) —
// группа без подписи.
//
// Блоки без содержимого не рисуются: пустой текст и оценка 0 (в редакторе
// они занимают строку, в карточке были бы пустыми дырами).
//
// Вид блока тот же, что в редакторе (текст, звёзды и «Прогноз» теми же
// размерами), но без кружка «выделен» слева и без возможности изменить.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../core/db/review_repository.dart'
    show ReviewBlockKinds, reviewRatingMin;
import '../core/review/review_forecast.dart' show ReviewForecast;
import 'appearance.dart';
import 'common_controls.dart';
import 'review_forecast_block.dart';

/// Блок обзора для содержимого карточки: вид, значение и признак
/// «выделен». Заголовки тоже приходят сюда — они задают границы разделов.
class ReviewPreviewBlock {
  const ReviewPreviewBlock({
    required this.kind,
    required this.value,
    this.selected = false,
  });

  final String kind;
  final String value;

  /// Признак «Выделен / Не выделен». У заголовков не используется.
  final bool selected;

  bool get isHeading => kind == ReviewBlockKinds.heading;

  bool get isRating => kind == ReviewBlockKinds.rating;

  bool get isForecast => kind == ReviewBlockKinds.forecast;

  /// Блок «Прогноз» как модель; у остальных типов — null.
  ReviewForecast? get forecast =>
      isForecast ? ReviewForecast.fromValue(value) : null;

  /// Оценка блока: 0 — «без звёзд» (и мусор в значении — тоже 0).
  int get rating => isRating
      ? (int.tryParse(value.trim()) ?? reviewRatingMin)
      : reviewRatingMin;
}

/// Раздел содержимого карточки: название заголовка (null — заголовка над
/// блоками нет) и выделенные блоки под ним по порядку.
class ReviewPreviewSection {
  const ReviewPreviewSection({this.heading, required this.blocks});

  final String? heading;
  final List<ReviewPreviewBlock> blocks;
}

/// Собрать содержимое карточки из блоков обзора в порядке отображения.
/// [headingOf] отдаёт название заголовка по его uuid; null — название
/// неизвестно, тогда раздел рисуется без подписи.
List<ReviewPreviewSection> reviewPreviewSections({
  required Iterable<ReviewPreviewBlock> blocks,
  String? Function(String headingUuid)? headingOf,
}) {
  final sections = <ReviewPreviewSection>[];
  var current = <ReviewPreviewBlock>[];
  var headingUuid = '';

  void flush() {
    if (current.isEmpty) return;
    final name = headingUuid.isEmpty
        ? null
        : headingOf?.call(headingUuid)?.trim();
    sections.add(
      ReviewPreviewSection(
        heading: name == null || name.isEmpty ? null : name,
        blocks: List.unmodifiable(current),
      ),
    );
    current = <ReviewPreviewBlock>[];
  }

  for (final block in blocks) {
    if (block.isHeading) {
      // Новый заголовок закрывает предыдущий раздел. Заголовок без
      // выделенных блоков под ним в карточку не попадёт (flush пустой).
      flush();
      headingUuid = block.value.trim();
      continue;
    }
    if (!block.selected) continue;
    if (!_hasContent(block)) continue;
    current.add(block);
  }
  flush();
  return sections;
}

/// Есть ли у блока что рисовать: пустой текст и оценка 0 — нет. У
/// «Прогноза» содержимым считаются тексты или срок; пустой блок (его
/// только добавили и не заполнили) в карточку не попадает.
bool _hasContent(ReviewPreviewBlock block) {
  if (block.isRating) return block.rating > reviewRatingMin;
  final forecast = block.forecast;
  if (forecast != null) return forecast.hasContent;
  return block.value.trim().isNotEmpty;
}

/// Содержимое карточки списка: разделы с заголовками и блоками ровно в том
/// виде, что в редакторе, только без кружков и без правки.
class ReviewPreviewContent extends StatelessWidget {
  const ReviewPreviewContent({super.key, required this.sections});

  final List<ReviewPreviewSection> sections;

  @override
  Widget build(BuildContext context) {
    if (sections.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < sections.length; i++)
          Padding(
            padding: EdgeInsets.only(
              top: i == 0
                  ? AppAppearance.reviewCardContentGap
                  : AppAppearance.reviewCardSectionGap,
            ),
            child: _buildSection(sections[i]),
          ),
      ],
    );
  }

  Widget _buildSection(ReviewPreviewSection section) {
    final heading = section.heading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (heading != null) ...[
          Text(heading, style: AppAppearance.reviewHeadingStyle()),
          const SizedBox(height: 1),
        ],
        for (final block in section.blocks) _buildBlock(block),
      ],
    );
  }

  Widget _buildBlock(ReviewPreviewBlock block) {
    if (block.isRating) {
      // Без onTap звёзды только показываются (как в редакторе).
      return StarRating(
        value: block.rating,
        showEmpty: true,
        size: AppAppearance.starSizePanel,
      );
    }
    final forecast = block.forecast;
    if (forecast != null) {
      // Тот же вид, что в редакторе: слева срок с датой и «Сделано, N %»,
      // за ними — тексты, между частями линия; просроченный срок —
      // коралловый.
      return ReviewForecastView(forecast: forecast);
    }
    return Text(block.value, style: AppAppearance.reviewBodyStyle());
  }
}
