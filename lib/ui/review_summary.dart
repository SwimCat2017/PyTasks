// ─────────────────────────────────────────────────────────────────────────
// review_summary.dart — чистая сборка блоков «Саммари» (без UI и базы)
//
// «Саммари» собирает ВЫДЕЛЕННЫЕ блоки чужих обзоров и вставляет их в
// текущий черновик по правилам (ТЗ):
//   • источники идут от старых дат к новым, в рамках одной даты — в
//     порядке типов из настроек, в рамках обзора — в порядке заголовков
//     из настроек; блоки без заголовка — отдельной группой;
//   • у текстового блока в начале текста появляется дата обзора-источника
//     'ДД.ММ.ГГГГ' (оценки копируются без даты);
//   • заголовок уже есть в текущем обзоре — блок дописывается в конец его
//     раздела; заголовка нет — сперва вставляется блок-заголовок;
//   • блоки без заголовка встают сразу после уже имеющихся блоков без
//     заголовка (перед первым заголовком);
//   • импортированные блоки не получают отметку «выделен»: её ставит
//     человек. Пустой текст и оценка 0 не переносятся. Блок «Прогноз» в
//     «Саммари» не участвует (согласовано): переносятся только текст и
//     оценка.
//
// Здесь нет ни Drift, ни Flutter: правила проверяются обычными тестами.
// ─────────────────────────────────────────────────────────────────────────

import '../core/calendar/date_key.dart' show dateTextRuFromKey;
import '../core/db/review_repository.dart'
    show ReviewBlockKinds, reviewRatingMin;

/// Блок черновика для «Саммари». Для оценки значение — число строкой,
/// для текста — сам текст, для заголовка — uuid заголовка.
class ReviewSummaryBlock {
  const ReviewSummaryBlock({
    this.uuid,
    required this.kind,
    required this.value,
    this.selected = false,
  });

  /// uuid существующего блока: текущие блоки сохраняют его, у
  /// импортированных его нет.
  final String? uuid;
  final String kind;
  final String value;
  final bool selected;
}

/// Обзор-источник: дата, тип и блоки в порядке отображения.
class ReviewSummarySource {
  const ReviewSummarySource({
    required this.dateKey,
    required this.typeUuid,
    required this.blocks,
    this.sortId = 0,
  });

  /// Ключ даты 'ГГГГ-ММ-ДД' самого обзора (не блока).
  final String dateKey;

  /// uuid типа строкой — по нему берётся место типа в настройках.
  final String typeUuid;
  final List<ReviewSummaryBlock> blocks;

  /// Устойчивый порядок при равных дате и типе (внутренний id обзора).
  /// Dart-сортировка нестабильна, поэтому нужен явный третий ключ.
  final int sortId;
}

/// Результат сборки: полный новый список блоков черновика и сколько
/// блоков в него добавлено.
class ReviewSummaryResult {
  const ReviewSummaryResult({required this.blocks, required this.imported});

  final List<ReviewSummaryBlock> blocks;
  final int imported;

  bool get isEmpty => imported == 0;
}

/// Группа блоков одного источника: [headingUuid] == '' — без заголовка.
class _SourceGroup {
  const _SourceGroup({required this.headingUuid, required this.blocks});

  final String headingUuid;
  final List<ReviewSummaryBlock> blocks;
}

/// Вставить выделенные блоки источников в [current] по правилам «Саммари».
/// Исходные списки не меняются.
ReviewSummaryResult applyReviewSummary({
  required List<ReviewSummaryBlock> current,
  required List<ReviewSummarySource> sources,
  required List<String> typeOrder,
  required List<String> headingOrder,
}) {
  final blocks = <ReviewSummaryBlock>[...current];
  var imported = 0;

  final orderedSources = _orderSources(sources, typeOrder);
  for (final source in orderedSources) {
    final groups = _groupSourceBlocks(source, headingOrder);
    for (final group in groups) {
      if (group.headingUuid.isEmpty) {
        // Блоки без заголовка — после уже имеющихся «безголовых», перед
        // первым заголовком.
        var at = _firstHeadingIndex(blocks);
        for (final block in group.blocks) {
          blocks.insert(at, _importBlock(block, source.dateKey));
          at++;
          imported++;
        }
        continue;
      }

      final uuid = group.headingUuid;
      var headingIndex = _headingIndex(blocks, uuid);
      if (headingIndex < 0) {
        blocks.add(
          ReviewSummaryBlock(
            kind: ReviewBlockKinds.heading,
            value: uuid,
          ),
        );
        headingIndex = blocks.length - 1;
      }
      // Конец раздела этого заголовка — до следующего заголовка (или
      // конец обзора).
      var at = _nextHeadingIndex(blocks, headingIndex + 1);
      for (final block in group.blocks) {
        blocks.insert(at, _importBlock(block, source.dateKey));
        at++;
        imported++;
      }
    }
  }

  return ReviewSummaryResult(blocks: blocks, imported: imported);
}

/// Порядок источников: дата по возрастанию, затем место типа в настройках,
/// затем внутренний id обзора. Неизвестный тип — после известных.
List<ReviewSummarySource> _orderSources(
  List<ReviewSummarySource> sources,
  List<String> typeOrder,
) {
  final typeRank = <String, int>{
    for (var i = 0; i < typeOrder.length; i++) typeOrder[i]: i,
  };
  final indexed = <(int, ReviewSummarySource)>[
    for (var i = 0; i < sources.length; i++) (i, sources[i]),
  ];
  indexed.sort((a, b) {
    final byDate = a.$2.dateKey.compareTo(b.$2.dateKey);
    if (byDate != 0) return byDate;
    final rankA = typeRank[a.$2.typeUuid] ?? typeOrder.length;
    final rankB = typeRank[b.$2.typeUuid] ?? typeOrder.length;
    if (rankA != rankB) return rankA.compareTo(rankB);
    return a.$2.sortId.compareTo(b.$2.sortId);
  });
  return [for (final item in indexed) item.$2];
}

/// Разложить источник на группы: сперва блоки без заголовка, затем
/// заголовки в порядке настроек. Внутри группы — порядок обзора.
List<_SourceGroup> _groupSourceBlocks(
  ReviewSummarySource source,
  List<String> headingOrder,
) {
  final unheaded = <ReviewSummaryBlock>[];
  final byHeading = <String, List<ReviewSummaryBlock>>{};
  var currentHeading = '';

  for (final block in source.blocks) {
    if (block.kind == ReviewBlockKinds.heading) {
      currentHeading = block.value.trim();
      continue;
    }
    if (!block.selected) continue;
    if (!_hasImportContent(block)) continue;
    if (currentHeading.isEmpty) {
      unheaded.add(block);
    } else {
      byHeading.putIfAbsent(currentHeading, () => []).add(block);
    }
  }

  final rank = <String, int>{
    for (var i = 0; i < headingOrder.length; i++) headingOrder[i]: i,
  };
  var unknownRank = headingOrder.length;
  final headingRanks = <String, int>{};
  for (final uuid in byHeading.keys) {
    headingRanks[uuid] = rank[uuid] ?? unknownRank++;
  }
  // Ранги уникальны: неизвестный заголовок получает следующий номер в
  // порядке появления в обзоре.
  final headings = byHeading.keys.toList()
    ..sort((a, b) => headingRanks[a]!.compareTo(headingRanks[b]!));

  return [
    if (unheaded.isNotEmpty)
      _SourceGroup(headingUuid: '', blocks: unheaded),
    for (final uuid in headings)
      _SourceGroup(headingUuid: uuid, blocks: byHeading[uuid]!),
  ];
}

/// Есть ли у блока что переносить: пустой текст и оценка 0 — нет.
bool _hasImportContent(ReviewSummaryBlock block) {
  if (block.kind == ReviewBlockKinds.rating) {
    final stars = int.tryParse(block.value.trim());
    return stars != null && stars > reviewRatingMin;
  }
  if (block.kind == ReviewBlockKinds.text) {
    return block.value.trim().isNotEmpty;
  }
  return false;
}

/// Блок для вставки: дата обзора у текста, отметки «выделен» нет.
ReviewSummaryBlock _importBlock(ReviewSummaryBlock block, String dateKey) {
  final date = dateTextRuFromKey(dateKey);
  final value = block.kind == ReviewBlockKinds.text && date.isNotEmpty
      ? '$date ${block.value}'
      : block.value;
  return ReviewSummaryBlock(kind: block.kind, value: value);
}

/// Индекс первого блока-заголовка; нет заголовков — длина списка.
int _firstHeadingIndex(List<ReviewSummaryBlock> blocks) {
  final index = blocks.indexWhere(
    (b) => b.kind == ReviewBlockKinds.heading,
  );
  return index < 0 ? blocks.length : index;
}

/// Индекс блока-заголовка с uuid [uuid]; -1 — нет такого.
int _headingIndex(List<ReviewSummaryBlock> blocks, String uuid) {
  return blocks.indexWhere(
    (b) => b.kind == ReviewBlockKinds.heading && b.value.trim() == uuid,
  );
}

/// Индекс ближайшего заголовка начиная с [from]; нет — длина списка.
int _nextHeadingIndex(List<ReviewSummaryBlock> blocks, int from) {
  for (var i = from; i < blocks.length; i++) {
    if (blocks[i].kind == ReviewBlockKinds.heading) return i;
  }
  return blocks.length;
}
