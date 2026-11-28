import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:markdraw/markdraw.dart'
    hide Element, SelectionOverlay, TextAlign;

import '../state/app_state.dart';
import 'drawing_tools.dart';

/// Полноэкранный редактор рисунка заметки (холст markdraw).
///
/// Открывается по тапу на превью или «добавить рисунок» в редакторе
/// задачи. Выход — стрелка «Вернуться к задаче (сохранить)» или
/// системный «назад» (PopScope) — сохраняет сцену сам: serializeScene
/// → AppState.setDrawing (код 22, один Ctrl+Z; превьюшка — фоном,
/// без журнала). Сохранение живёт здесь, а не в вызывающем экране:
/// экран существует и без редактора (тест поднимает его standalone).
class DrawingScreen extends ConsumerStatefulWidget {
  const DrawingScreen({
    super.key,
    required this.noteId,
    this.initialContent,
  });

  /// Идентификатор заметки, к которой привязан рисунок.
  final int noteId;

  /// Текущее содержимое рисунка в сериализованном формате markdraw.
  /// `null` — рисунка ещё нет, холст стартует пустым.
  final String? initialContent;

  @override
  ConsumerState<DrawingScreen> createState() => _DrawingScreenState();
}

class _DrawingScreenState extends ConsumerState<DrawingScreen> {
  late final MarkdrawController _controller;

  @override
  void initState() {
    super.initState();
    _controller = MarkdrawController(config: _editorConfig);
    // _controller = MarkdrawController(
    //   config: MarkdrawEditorConfig(
    //     tools: drawingDefaultTools,
    //     showHelpButton: false,
    //     showLibraryPanel: false,
    //     showMarkdownButton: false,
    //     showMenu: false,
    //   ),
    // );
    final initial = widget.initialContent;
    if (initial != null && initial.isNotEmpty) {
      _controller.loadFromContent(initial, 'note.markdraw');
    }
  }

  /// Выход: сцена — параметром заметки (один Ctrl+Z); превьюшка PNG —
  /// фоном, без журнала. Экспорт не удался (null) — setDrawing уберёт
  /// устаревший кэш сам. Затем экран закрывается.
  Future<void> _finish() async {
    final scene = _controller.serializeScene();
    final png = await _controller.exportPng(selectedOnly: false);
    await ref
        .read(appStateProvider.notifier)
        .setDrawing(widget.noteId, scene, png);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _finish();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Вернуться к задаче (сохранить)',
            icon: const Icon(Icons.arrow_back),
            onPressed: _finish,
          ),
          title: const Text('Рисунок'),
        ),
        // Обернуто в SafeArea (top: false), чтобы нижние панели 
        // инструментов markdraw не залезали под системные кнопки Android. 
        // AppBar уже обрабатывает верхний отступ.
        body: SafeArea(
          top: false,
          child: MarkdrawEditor(controller: _controller, config: _editorConfig),
        ),      ),
    );
  }
}

const _editorConfig = MarkdrawEditorConfig(
  tools: drawingDefaultTools,
  showHelpButton: false,
  showLibraryPanel: false,
  showMarkdownButton: false,
  // showMenu: false,
);