library;

import 'package:flutter/material.dart';

import '../../markdraw.dart' hide TextAlign;

/// Compact bottom toolbar for mobile layout.
class CompactToolbar extends StatelessWidget {
  final MarkdrawController controller;

  const CompactToolbar({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final activeType = controller.editorState.activeToolType;
    return FocusTraversalGroup(
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
        decoration: BoxDecoration(
          color: cs.surface,
          border: Border(
            top: BorderSide(
              color: Theme.of(context).dividerColor,
              width: 0.5,
            ),
          ),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _compactButton(
                cs: cs,
                icon: controller.toolLocked ? Icons.lock : Icons.lock_open,
                tooltip: 'Оставить инструмент активным',
                onPressed: controller.toggleToolLocked,
                isActive: controller.toolLocked,
              ),
              const SizedBox(width: 6),
              _compactButton(
                cs: cs,
                icon: Icons.undo,
                tooltip: 'Отменить',
                onPressed: controller.undo,
              ),
              const SizedBox(width: 6),
              _compactButton(
                cs: cs,
                icon: Icons.redo,
                tooltip: 'Повторить',
                onPressed: controller.redo,
              ),
              const SizedBox(width: 6),
              for (final type in (controller.config.tools ??
                  ToolType.values.where((t) => t != ToolType.frame))) ...[
                _compactButton(
                    cs: cs,
                    iconWidget: iconWidgetFor(
                      type,
                      color: activeType == type
                          ? cs.surface
                          : cs.onSurface,
                      size: 18,
                      isActive: activeType == type,
                    ),
                    tooltip: toolDisplayName(type),
                    onPressed: () => controller.switchTool(type),
                    isActive: activeType == type,
                  ),
                const SizedBox(width: 6),
              ]
            ],
          ),
        ),
      ),
    );
  }

  Widget _compactButton({
    required ColorScheme cs,
    IconData? icon,
    Widget? iconWidget,
    required String tooltip,
    required VoidCallback onPressed,
    bool isActive = false,
  }) {
    return Semantics(
      label: tooltip,
      button: true,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onPressed,
          child: Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isActive ? cs.primary : cs.surface,
              border: Border.all(color: cs.primary),
            ),
            child: iconWidget ??
                Icon(
                  icon,
                  size: 18,
                  color: isActive ? cs.surface : cs.onSurface,
                ),
          ),
        ),
      ),
    );
  }
}
