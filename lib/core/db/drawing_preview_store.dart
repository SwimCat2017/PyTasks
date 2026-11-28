// ─────────────────────────────────────────────────────────────────────────
// drawing_preview_store.dart — превьюшки рисунков (PNG-кэш)
//
// Сам рисунок — сцена markdraw — хранится параметром заметки
// (note_attributes, код 22): путешествует с базой, отменяется и
// синхронизируется через дневник, как любое свойство задачи.
// Превьюшка (PNG) — ПРОИЗВОДНОЕ от сцены: пересоздаётся из неё в любой
// момент. Поэтому живёт отдельно (таблица drawing_previews) и пишется
// ФОНОМ, без дневника и без отмены — ровно как позиция чтения книги
// (files_state_store). Строка списка показывает превьюшку
// закреплённого рисунка (media/drawing_preview_row.dart) и
// восстанавливает её из сцены, если кэш пуст.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:typed_data';

import 'package:drift/drift.dart';

import 'app_database.dart';

class DrawingPreviewStore {
  DrawingPreviewStore(this._db);

  final AppDatabase _db;

  /// Превьюшка заметки или null — рисунка нет (или ещё не сохраняли).
  Future<Uint8List?> previewOf(Uint8List noteUuid) async {
    final row = await (_db.select(_db.drawingPreviews)
          ..where((p) => p.noteUuid.equals(noteUuid)))
        .getSingleOrNull();
    return row?.png;
  }

  /// Записать/обновить превьюшку (ключ — uuid заметки: конфликт по нему
  /// = обновление). Фоновая запись: без дневника (кэш не отменяют),
  /// без подъёма версии заметки (заметка не менялась).
  Future<void> savePreview(Uint8List noteUuid, Uint8List png) {
    return _db.into(_db.drawingPreviews).insertOnConflictUpdate(
          DrawingPreviewsCompanion.insert(
            noteUuid: noteUuid,
            png: png,
            updatedAt: DateTime.now(),
          ),
        );
  }

  /// Убрать превьюшку: рисунок стёрли — кэш не нужен.
  Future<void> removePreview(Uint8List noteUuid) {
    return (_db.delete(_db.drawingPreviews)
          ..where((p) => p.noteUuid.equals(noteUuid)))
        .go();
  }
}