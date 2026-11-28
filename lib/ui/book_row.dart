// ─────────────────────────────────────────────────────────────────────────
// book_row.dart — строка-книга в списке: txt-файл внешней папки
//
// Файл — НЕ задача: не перетаскивается, не сворачивается, чекбокса нет.
// Содержимое строки: слева кольцо прочитанного с иконкой книги в центре
// (дорожка видна ВСЕГДА — 0% это пустая серая дорожка, как кольцо силы
// привычки; тап по кольцу — сразу в читалку), название — правленное из
// files_states (нет — имя файла без расширения), справа — оценка
// звёздами: ТОЛЬКО залитые, как в старом проекте; ставится в панели
// читалки.
//
// Выделение строки, тап по «остальной» строке и отступ слева (глубина ×
// indentPerDepth) — забота списка (external_row.dart): строка рисует
// только своё содержимое и сообщает только о тапе по кольцу.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import 'appearance.dart';
import 'common_controls.dart';

class BookRow extends StatelessWidget {
  const BookRow({
    super.key,
    required this.fileName,
    this.title,
    required this.rating,
    required this.progress,
    required this.onRingTap,
  });

  /// Имя файла («война и мир.txt») — запасное название.
  final String fileName;

  /// Правленное название (files_states.title); null — показываем имя
  /// файла без расширения.
  final String? title;

  /// Оценка звёздами 0–5 (0 — не оценена: звёзд нет вовсе).
  final int rating;

  /// Доля прочитанного 0..1 — кэш из files_states (stateJson.frac).
  /// 0 — не читали: кольцо всё равно рисуем — пустая дорожка (как у
  /// привычек): сразу видно, что это книга и сколько прочитано.
  final double progress;

  /// Тап по кольцу: сразу в читалку (с сохранённой позицией), выделение
  /// не трогает. Тап по остальной строке обрабатывает список
  /// (external_row.dart).
  final VoidCallback onRingTap;

  @override
  Widget build(BuildContext context) {
    var p = progress;
    if (p < 0) p = 0;
    if (p > 1) p = 1;

    // Только содержимое: фон выделения, отступы и тап по «остальной»
    // строке — забота списка (external_row.dart), вставляющего строку.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ring(p),
        const SizedBox(width: AppAppearance.bookRowGap),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              _displayName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppAppearance.titleStyle(),
            ),
          ),
        ),
        // Оценка — только залитые (как в старом проекте), только показ:
        // правка — в панели читалки и на экране свойств файла.
        if (rating > 0) ...[
          const SizedBox(width: AppAppearance.bookRowGap),
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: StarRating(value: rating),
          ),
        ],
      ],
    );
  }

  /// Кольцо прочитанного с иконкой книги в центре. Дорожка видна ВСЕГДА
  /// (0% — пустая серая дорожка, как кольцо силы привычки): нечитанная
  /// книга тоже носит кольцо, а иконка в центре отличает строку-книгу от
  /// задач (чекбокс) и привычек (кольцо без иконки). Зона тапа — 26×26,
  /// щедрее кольца 22 (зона попадания ≠ визуальный размер, как у
  /// звёзд): тап — сразу в читалку, выделение не трогает.
  Widget _ring(double p) {
    final size = AppAppearance.bookRingSize;
    return InkWell(
      onTap: onRingTap,
      child: SizedBox(
        width: 26,
        height: 26,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: CircularProgressIndicator(
                value: p,
                strokeWidth: AppAppearance.bookRingStroke,
                color: AppAppearance.bookRingFill,
                backgroundColor: AppAppearance.bookRingTrack,
              ),
            ),
            Icon(
              Icons.menu_book,
              size: AppAppearance.bookRingIconSize,
              color: AppAppearance.textPrimary,
            ),
          ],
        ),
      ),
    );
  }

  String get _displayName {
    final t = title;
    if (t != null && t.isNotEmpty) return t;
    final n = fileName;
    return n.toLowerCase().endsWith('.txt')
        ? n.substring(0, n.length - 4)
        : n;
  }
}
