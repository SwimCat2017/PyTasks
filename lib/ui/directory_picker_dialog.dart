// ─────────────────────────────────────────────────────────────────────────
// directory_picker_dialog.dart — собственный проводник по файловой системе
//
// Заменяет FilePicker.getDirectoryPath()/pickFiles() (которые на Android
// используют SAF и возвращают URI вместо реального пути, а также
// блокируют выбор корневых папок). Работает через dart:io, возвращая
// настоящие пути, которые понимает backup_service и folder_alias_repository.
//
// Умеет выбирать как папки (showDirectoryPicker), так и файлы
// (showFilePicker с фильтром по расширению).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import 'appearance.dart';
import 'common_controls.dart' show DialogButton, SectionLabel;

/// Открыть проводник для выбора ПАПКИ. Возвращает путь или null (отмена).
Future<String?> showDirectoryPicker({
  required BuildContext context,
  String? initialPath,
}) async {
  return _showPickerDialog(context, initialPath, false, null);
}

/// Открыть проводник для выбора ФАЙЛА. Возвращает путь или null (отмена).
/// [allowedExtensions] — список разрешенных расширений (например, ['zip']).
Future<String?> showFilePicker({
  required BuildContext context,
  String? initialPath,
  required List<String> allowedExtensions,
}) async {
  return _showPickerDialog(context, initialPath, true, allowedExtensions);
}

Future<String?> _showPickerDialog(
  BuildContext context,
  String? initialPath,
  bool pickFile,
  List<String>? allowedExtensions,
) async {
  String startPath;
  if (initialPath != null &&
      initialPath.isNotEmpty &&
      await Directory(initialPath).exists()) {
    startPath = initialPath;
  } else {
    if (Platform.isAndroid) {
      startPath = '/storage/emulated/0';
    } else if (Platform.isWindows) {
      startPath = 'C:\\';
      for (var i = 67; i <= 90; i++) {
        final drive = '${String.fromCharCode(i)}:\\';
        if (await Directory(drive).exists()) {
          startPath = drive;
          break;
        }
      }
    } else {
      startPath = Directory.current.path;
    }
  }

  return showDialog<String>(
    context: context,
    builder: (_) => _PickerDialog(
      initialPath: startPath,
      pickFile: pickFile,
      allowedExtensions: allowedExtensions,
    ),
  );
}

class _PickerDialog extends StatefulWidget {
  const _PickerDialog({
    required this.initialPath,
    required this.pickFile,
    this.allowedExtensions,
  });

  final String initialPath;
  final bool pickFile;
  final List<String>? allowedExtensions;

  @override
  State<_PickerDialog> createState() => _PickerDialogState();
}

class _PickerDialogState extends State<_PickerDialog> {
  late String _currentPath;
  List<Directory> _folders = [];
  List<File> _files = [];
  String? _selectedFile;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _currentPath = widget.initialPath;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _selectedFile = null;
    });
    try {
      final dir = Directory(_currentPath);
      if (!await dir.exists()) {
        throw Exception('Папка не существует или нет доступа');
      }

      final list = await dir.list().toList();
      final folders = <Directory>[];
      final files = <File>[];

      for (final entity in list) {
        if (entity is Directory) {
          folders.add(entity);
        } else if (entity is File && widget.pickFile) {
          if (widget.allowedExtensions == null ||
              widget.allowedExtensions!.any((ext) =>
                  entity.path.toLowerCase().endsWith('.$ext'))) {
            files.add(entity);
          }
        }
      }

      folders.sort((a, b) => p
          .basename(a.path)
          .toLowerCase()
          .compareTo(p.basename(b.path).toLowerCase()));
      files.sort((a, b) => p
          .basename(a.path)
          .toLowerCase()
          .compareTo(p.basename(b.path).toLowerCase()));

      if (mounted) {
        setState(() {
          _folders = folders;
          _files = files;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  void _enter(String path) {
    _currentPath = path;
    _load();
  }

  void _up() {
    final parent = Directory(_currentPath).parent;
    if (parent.path != _currentPath) {
      _currentPath = parent.path;
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDriveRoot = Platform.isWindows &&
        (_currentPath.endsWith(':\\') || _currentPath.endsWith(':/'));
    final isRoot = isDriveRoot || _currentPath == '/';

    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(widget.pickFile ? 'Выбор файла' : 'Выбор папки'),
            Text(
              _currentPath,
              style: const TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: AppAppearance.textSecondary,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Container(height: 0.5, color: AppAppearance.textSecondary),
            if (_loading)
              const SizedBox(
                height: 280,
                child: Center(
                  child: CircularProgressIndicator(
                      color: AppAppearance.textPrimary),
                ),
              )
            else if (_error != null)
              SizedBox(
                height: 280,
                child: Center(
                  child: Text(
                    'Ошибка доступа:\n$_error',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: AppAppearance.textSecondary,
                        fontSize: AppAppearance.previewFontSize),
                  ),
                ),
              )
            else
              SizedBox(
                height: 280,
                child: ListView(
                  children: [
                    if (_folders.isEmpty && _files.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          'Папка пуста',
                          style: TextStyle(
                            fontSize: AppAppearance.titleFontSize,
                            color: AppAppearance.textSecondary,
                          ),
                        ),
                      ),
                    for (final f in _folders) _folderRow(f),
                    for (final f in _files) _fileRow(f),
                    if (isDriveRoot && Platform.isWindows) ...[
                      const Padding(
                        padding: EdgeInsets.only(top: 12, bottom: 4),
                        child: Text('Другие диски:',
                            style: TextStyle(
                                fontSize: 12,
                                color: AppAppearance.textSecondary)),
                      ),
                      _buildDrivesList(),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Container(height: 0.5, color: AppAppearance.textSecondary),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 6,
              runSpacing: 4,
              children: [
                if (!isRoot) DialogButton(label: 'вверх', onTap: _up),
                DialogButton(
                  label: 'отмена',
                  onTap: () => Navigator.pop(context),
                ),
                if (!_loading && _error == null)
                  // Кнопку выбора показываем только если это папка,
                  // или если это файл и он реально выбран.
                  if (!widget.pickFile || _selectedFile != null)
                    DialogButton(
                      label: widget.pickFile ? 'выбрать файл' : 'выбрать эту папку',
                      emphasized: true,
                      onTap: () => Navigator.pop(
                          context, widget.pickFile ? _selectedFile : _currentPath),
                    ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _folderRow(Directory dir) {
    return InkWell(
      onTap: () => _enter(dir.path),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            const Icon(Icons.folder_outlined,
                size: 16, color: AppAppearance.textPrimary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                p.basename(dir.path),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: AppAppearance.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fileRow(File file) {
    final isSelected = _selectedFile == file.path;
    return InkWell(
      onTap: () => setState(() => _selectedFile = file.path),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppAppearance.selection : null,
          border: isSelected
              ? Border.all(color: AppAppearance.textPrimary, width: 1)
              : null,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          children: [
            Icon(Icons.insert_drive_file_outlined,
                size: 16,
                color: isSelected
                    ? AppAppearance.textPrimary
                    : AppAppearance.textSecondary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                p.basename(file.path),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: isSelected
                      ? AppAppearance.textPrimary
                      : AppAppearance.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrivesList() {
    final drives = <String>[];
    for (var i = 67; i <= 90; i++) {
      final drive = '${String.fromCharCode(i)}:\\';
      if (Directory(drive).existsSync()) {
        drives.add(drive);
      }
    }
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final d in drives)
          InkWell(
            onTap: () => _enter(d),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                border: Border.all(color: AppAppearance.textPrimary),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(d,
                  style: const TextStyle(
                      color: AppAppearance.textPrimary, fontSize: 12)),
            ),
          ),
      ],
    );
  }
}