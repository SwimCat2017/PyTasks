library;

import 'package:flutter/material.dart';

import '../../markdraw.dart' hide TextAlign;
import 'color_picker.dart' as cp;
import 'markdraw_controller.dart';
import 'color_utils.dart' show canvasBackgroundPresets;

/// Compact menu button (top-left on mobile).
class CompactMenuButton extends StatelessWidget {
  final MarkdrawController controller;
  final ThemeMode? currentThemeMode;
  final ValueChanged<ThemeMode>? onThemeModeChanged;
  final VoidCallback? onOpen;
  final VoidCallback? onSave;
  final VoidCallback? onSaveAs;
  final VoidCallback? onExportPng;
  final VoidCallback? onExportSvg;
  final VoidCallback? onImportImage;
  final VoidCallback? onShowLibrary;

  const CompactMenuButton({
    super.key,
    required this.controller,
    this.currentThemeMode,
    this.onThemeModeChanged,
    this.onOpen,
    this.onSave,
    this.onSaveAs,
    this.onExportPng,
    this.onExportSvg,
    this.onImportImage,
    this.onShowLibrary,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.17), blurRadius: 1),
          BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 3),
        ],
      ),
      child: IconButton(
        icon: const Icon(Icons.menu, size: 24),
        tooltip: 'Меню',
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        onPressed: () => _showCompactMenu(context),
      ),
    );
  }

  void _showCompactMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true, // Защита всего окна от системных кнопок навигации
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          // Поднимаем контент над системными кнопками навигации
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewPadding.bottom,
          ),
          children: [
            if (onOpen != null)
              _compactMenuItem(Icons.folder_open, 'Открыть', () {
                Navigator.pop(ctx);
                onOpen!();
              }),
            if (onSave != null)
              _compactMenuItem(Icons.save, 'Сохранить', () {
                Navigator.pop(ctx);
                onSave!();
              }),
            if (onSaveAs != null)
              _compactMenuItem(Icons.save_as, 'Сохранить как', () {
                Navigator.pop(ctx);
                onSaveAs!();
              }),
            if (onOpen != null || onSave != null || onSaveAs != null)
              const Divider(),
            if (onExportPng != null)
              _compactMenuItem(Icons.image, 'Экспорт PNG', () {
                Navigator.pop(ctx);
                onExportPng!();
              }),
            if (onExportSvg != null)
              _compactMenuItem(Icons.code, 'Экспорт SVG', () {
                Navigator.pop(ctx);
                onExportSvg!();
              }),
            if (onExportPng != null || onExportSvg != null) const Divider(),
            if (onImportImage != null)
              _compactMenuItem(Icons.add_photo_alternate, 'Импорт изображения', () {
                Navigator.pop(ctx);
                onImportImage!();
              }),
            if (onShowLibrary != null)
              _compactMenuItem(Icons.library_books, 'Библиотека', () {
                Navigator.pop(ctx);
                onShowLibrary!();
              }),
            _compactMenuItem(
              controller.gridSize != null ? Icons.grid_on : Icons.grid_off,
              'Сетка ${controller.gridSize != null ? "вкл." : "выкл."}',
              () {
                Navigator.pop(ctx);
                controller.toggleGrid();
              },
            ),
            _compactMenuItem(
              Icons.straighten,
              'Привязка к объектам ${controller.objectsSnapMode ? "вкл." : "выкл."}',
              () {
                Navigator.pop(ctx);
                controller.toggleObjectsSnapMode();
              },
            ),
            _compactMenuItem(Icons.crop_free, 'Инструмент «Рамка»', () {
              Navigator.pop(ctx);
              controller.switchTool(ToolType.frame);
            }),
            _compactMenuItem(Icons.delete_sweep, 'Очистить холст', () {
              Navigator.pop(ctx);
              controller.resetCanvas();
            }),
            const Divider(),
            _compactMenuItem(
              Icons.visibility,
              'Режим просмотра ${controller.viewMode ? "вкл." : "выкл."}',
              () {
                Navigator.pop(ctx);
                controller.toggleViewMode();
              },
            ),
            const Divider(),
            if (onThemeModeChanged != null) _buildCompactThemeRow(ctx),
            _buildCompactCanvasBackgroundRow(ctx),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactThemeRow(BuildContext ctx) {
    final cs = Theme.of(ctx).colorScheme;
    final current = currentThemeMode ?? ThemeMode.system;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Text('Тема', style: TextStyle(fontSize: 16, color: cs.onSurface)),
          const Spacer(),
          _themeButton(
            ctx,
            Icons.light_mode,
            'Светлая',
            current == ThemeMode.light,
            ThemeMode.light,
            cs,
          ),
          const SizedBox(width: 4),
          _themeButton(
            ctx,
            Icons.dark_mode,
            'Тёмная',
            current == ThemeMode.dark,
            ThemeMode.dark,
            cs,
          ),
          const SizedBox(width: 4),
          _themeButton(
            ctx,
            Icons.brightness_auto,
            'Системная',
            current == ThemeMode.system,
            ThemeMode.system,
            cs,
          ),
        ],
      ),
    );
  }

  Widget _themeButton(
    BuildContext ctx,
    IconData icon,
    String tooltip,
    bool isActive,
    ThemeMode mode,
    ColorScheme cs,
  ) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isActive ? Colors.grey.shade300 : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () {
            onThemeModeChanged?.call(mode);
            Navigator.pop(ctx);
          },
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(
              icon,
              size: 18,
              color: isActive ? Colors.black : cs.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactCanvasBackgroundRow(BuildContext ctx) {
    final cs = Theme.of(ctx).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Text(
            'Фон',
            style: TextStyle(fontSize: 16, color: cs.onSurface),
          ),
          const Spacer(),
          for (final c in canvasBackgroundPresets)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: cp.ColorSwatch(
                color: c,
                isSelected: controller.canvasBackgroundColor == c,
                onTap: () {
                  controller.canvasBackgroundColor = c;
                  Navigator.pop(ctx);
                },
              ),
            ),
        ],
      ),
    );
  }

  ListTile _compactMenuItem(IconData icon, String label, VoidCallback onTap) {
    return ListTile(
      dense: true, // Убираем огромные вертикальные отступы
      visualDensity: VisualDensity.compact, // Еще сильнее сжимаем
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: Icon(icon, size: 20),
      title: Text(label, style: const TextStyle(fontSize: 14)),
      onTap: onTap,
    );
  }
}
