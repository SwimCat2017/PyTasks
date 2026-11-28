// ─────────────────────────────────────────────────────────────────────────
// drawing_preview_row.dart — превью закреплённого рисунка в строке списка
//
// Рисунок задачи — сцена markdraw (код 22); PNG — производный кэш
// (drawing_previews). Строка списка показывает рисунок ПЕРВЫМ, раньше
// закреплённых файлов и медиа галереи, но только если он закреплён
// скрепкой (код 28).
//
// Кэш PNG может отсутствовать: рисунок нарисован на другом устройстве,
// отмена/повтор стёрли его как устаревший, или он ещё не сохранялся.
// Поэтому превьюшка восстанавливается ЗДЕСЬ ЖЕ из сцены — без входа в
// редактор задачи. Это и убирает баг «рисунок виден только после
// редактирования».
//
// Высота — как у медиа-превью (AppAppearance.drawingRowPreviewHeight):
// строка списка не разрастается, картинка вписывается без обрезки.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:typed_data' show Uint8List;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:markdraw/markdraw.dart'
    hide Element, SelectionOverlay, TextAlign;

import '../../state/app_state.dart' show drawingPreviewStoreProvider;
import '../appearance.dart';
import '../drawing_tools.dart';

/// Пересоздать PNG превьюшки из сцены markdraw — без экрана.
/// Контроллер одноразовый: loadFromContent → exportPng и всё. null —
/// экспорт не удался (пустая сцена/сбой): превьюшки не будет, это
/// штатная деградация, а не ошибка.
Future<Uint8List?> regenerateDrawingPreviewPng(String scene) async {
  try {
    final controller = MarkdrawController(
      config: MarkdrawEditorConfig(
        tools: drawingDefaultTools,
        showHelpButton: false,
        showLibraryPanel: false,
        showMarkdownButton: false,
        showMenu: false,
      ),
    );
    controller.loadFromContent(scene, 'note.markdraw');
    return await controller.exportPng(selectedOnly: false);
  } catch (_) {
    return null; // толерантно: превьюшка — производное
  }
}

/// Превьюшка закреплённого рисунка в строке списка. Нет картинки —
/// нулевая высота (строка не меняется).
class DrawingPreviewRow extends ConsumerStatefulWidget {
  const DrawingPreviewRow({
    super.key,
    required this.noteUuid,
    required this.scene,
  });

  /// UUID заметки — ключ кэша превьюшек (переживает перенос базы).
  final Uint8List noteUuid;

  /// Сцена рисунка (код 22). Пустая — превьюшку не восстановить.
  final String scene;

  @override
  ConsumerState<DrawingPreviewRow> createState() => _DrawingPreviewRowState();
}

class _DrawingPreviewRowState extends ConsumerState<DrawingPreviewRow> {
  Uint8List? _png;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(DrawingPreviewRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.noteUuid, widget.noteUuid) ||
        oldWidget.scene != widget.scene) {
      _load();
    }
  }

  Future<void> _load() async {
    final uuid = widget.noteUuid;
    final scene = widget.scene;
    final store = ref.read(drawingPreviewStoreProvider);
    var png = await store.previewOf(uuid);
    if (png == null && scene.isNotEmpty) {
      png = await regenerateDrawingPreviewPng(scene);
      if (png != null) {
        // Перегенерированное — тоже производное: в кэш, без журнала.
        await store.savePreview(uuid, png);
      }
    }
    if (!mounted) return;
    // Пока читали/рисовали, задачу перерисовали с другой сценой —
    // старый результат не должен её затереть.
    if (!listEquals(widget.noteUuid, uuid) || widget.scene != scene) return;
    setState(() => _png = png);
  }

  @override
  Widget build(BuildContext context) {
    final png = _png;
    if (png == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppAppearance.mediaPreviewTopGap),
      child: Align(
        // Рисунок — по центру строки (как отдельная картинка, а не
        // прижатая влево к тексту).
        alignment: Alignment.center,
        child: Image.memory(
          png,
          height: AppAppearance.drawingRowPreviewHeight,
          fit: BoxFit.contain,
          gaplessPlayback: true,
        ),
      ),
    );
  }
}
