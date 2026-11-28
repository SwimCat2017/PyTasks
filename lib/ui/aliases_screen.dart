// ─────────────────────────────────────────────────────────────────────────
// aliases_screen.dart — «Алиасы внешних папок»
//
// Алиас — короткое имя папки на диске («project» вместо длинного
// пути). Имя живёт в базе и путешествует с ней; путь — локален для
// устройства (settings, ключ 'alias.path.<имя>'). Экран показывает
// список: имя, путь этого устройства, жив ли путь. Отсюда добавляют
// алиас, выбирают/вводят путь и удаляют алиас.
//
// Диалоги свои, не AlertDialog: стандартные кнопки Material красятся
// темой, а интерфейс строго чёрно-белый. Папка выбирается file_picker'ом;
// ручной ввод пути — запасной выход (file_picker на Android порой
// возвращает путь, который не читается).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io' show Directory;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart' show FolderAlias;
import '../core/db/folder_alias_repository.dart' show FolderAliasRepository;
import '../state/app_state.dart'
    show allFilesAccessProvider, externalTreeProvider,
        folderAliasRepositoryProvider;
import 'appearance.dart';
import 'common_controls.dart'
    show DialogButton, SectionLabel, SmallIconButton, thinFieldDecoration;
import 'directory_picker_dialog.dart';

class AliasesScreen extends ConsumerStatefulWidget {
  const AliasesScreen({super.key});

  @override
  ConsumerState<AliasesScreen> createState() => _AliasesScreenState();
}

class _AliasesScreenState extends ConsumerState<AliasesScreen> {
  List<FolderAlias> _aliases = const [];
  Map<String, String?> _paths = const {}; // имя → путь на этом устройстве
  bool _loading = true;

  /// «Доступ ко всем файлам» (Android): null — ещё проверяется (строки
  /// нет), false — нет (строка-предупреждение), true — есть. Windows —
  /// всегда true, строка не появляется вовсе.
  bool? _allFiles;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  /// Перечитать алиасы и их пути. Экран открыт у одного человека, поток
  /// таблицы не нужен: перезагрузка после каждого действия проще и
  /// заодно захватывает пути (они лежат в другой таблице — settings).
  Future<void> _reload() async {
    final repo = ref.read(folderAliasRepositoryProvider);
    final aliases = await repo.list();
    final paths = <String, String?>{};
    for (final a in aliases) {
      paths[a.name] = await repo.pathOf(a.name);
    }
    final allFiles = await ref.read(allFilesAccessProvider).checkGranted();
    if (!mounted) return;
    setState(() {
      _aliases = aliases;
      _paths = paths;
      _loading = false;
      _allFiles = allFiles;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Алиасы',
          style: TextStyle(fontSize: AppAppearance.appBarFontSize),
        ),
      ),
      body: _loading
          ? const SizedBox.shrink()
          : ListView(
              children: [
                if (_allFiles == false) _allFilesWarning(),
                if (_aliases.isEmpty) _emptyHint(),
                for (final a in _aliases) _aliasRow(a),
                _addRow(),
              ],
            ),
    );
  }

  /// Строка-предупреждение: «доступа ко всем файлам» нет — внешние
  /// папки покажутся пустыми (файлы без права не видны). «выдать…»
  /// отводит на системный экран; вернувшись, экран перечитает статус
  /// сам, а закэшленные пустые листинги сбрасываются деревом.
  Widget _allFilesWarning() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              'Нет доступа ко всем файлам: внешние папки будут '
              'показываться пустыми.',
              style: const TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: AppAppearance.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          DialogButton(label: 'выдать…', onTap: _grantAllFiles),
        ],
      ),
    );
  }

  Future<void> _grantAllFiles() async {
    final granted = await ref.read(allFilesAccessProvider).request();
    if (!mounted) return;
    setState(() => _allFiles = granted);
    if (!granted) return;
    // Пустые листинги могли закэшлиться до выдачи права — перечитаются
    // при следующем показе папок (лениво, как при старте).
    ref.read(externalTreeProvider.notifier).invalidateListings();
  }

  Widget _emptyHint() => const Padding(
    padding: EdgeInsets.fromLTRB(12, 10, 12, 10),
    child: Text(
      'Алиас — короткое имя папки на диске: «project» вместо длинного '
      'пути. Задачи смогут ссылаться на папки по имени.',
      style: TextStyle(
        fontSize: AppAppearance.previewFontSize,
        color: AppAppearance.textSecondary,
      ),
    ),
  );

  /// Строка алиаса: имя, путь (или «путь не выбран»), пометка, если
  /// путь не читается. Тап по строке — диалог пути, иконка — удаление.
  Widget _aliasRow(FolderAlias alias) {
    final path = _paths[alias.name];
    final missing = path != null && !Directory(path).existsSync();
    return InkWell(
      onTap: () => _editPath(alias),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alias.name,
                    style: const TextStyle(
                      fontSize: AppAppearance.titleFontSize,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    path ?? 'путь не выбран',
                    style: const TextStyle(
                      fontSize: AppAppearance.previewFontSize,
                      color: AppAppearance.textSecondary,
                    ),
                  ),
                  if (missing)
                    const Text(
                      'папка недоступна',
                      style: TextStyle(
                        fontSize: AppAppearance.previewFontSize,
                        color: AppAppearance.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            SmallIconButton(
              tooltip: 'удалить алиас',
              icon: Icons.delete_outline,
              onPressed: () => _confirmDelete(alias),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addRow() {
    return InkWell(
      onTap: _addAlias,
      child: const Padding(
        padding: EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(
          children: [
            Icon(Icons.add, size: 16, color: AppAppearance.textPrimary),
            SizedBox(width: 6),
            Text(
              'добавить алиас',
              style: TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
          ],
        ),
      ),
    );
  }

  // ── Действия ────────────────────────────────────────────────────────────

  Future<void> _addAlias() async {
    final names = _aliases.map((a) => a.name.toLowerCase()).toSet();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => _InputDialog(
        title: 'Новый алиас',
        initial: '',
        confirmLabel: 'создать',
        validate: (value) {
          final t = value.trim();
          if (t.isEmpty) return 'введите имя';
          if (!FolderAliasRepository.isValidName(t)) {
            return 'имя: буквы, цифры, «_», «-»; без пробелов, точек и слэшей';
          }
          if (names.contains(t.toLowerCase())) return 'такой алиас уже есть';
          return null;
        },
      ),
    );
    if (name == null) return; // отмена
    try {
      await ref.read(folderAliasRepositoryProvider).create(name);
      _invalidateTree();
    } on ArgumentError {
      // Продублировали между проверкой и записью — список после
      // перезагрузки скажет сам; молча остаёмся честными.
    }
    await _reload();
  }

  Future<void> _editPath(FolderAlias alias) async {
    final path = await showDialog<String>(
      context: context,
      builder: (ctx) => _InputDialog(
        title: 'Путь алиаса «${alias.name}»',
        initial: _paths[alias.name] ?? '',
        confirmLabel: 'сохранить',
        folderPick: true,
      ),
    );
    if (path == null) return; // отмена
    // Пустое поле = «не выбран»: репозиторий уберёт ключ.
    await ref.read(folderAliasRepositoryProvider).setPath(alias.name, path);
    _invalidateTree();
    await _reload();
  }

  /// Пути алиасов изменились — сеансовый кэш виртуального дерева
  /// устарел; сбрасываем, при следующем обращении перечитается.
  void _invalidateTree() {
    ref.read(externalTreeProvider.notifier).invalidateAliases();
  }

  Future<void> _confirmDelete(FolderAlias alias) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => _ConfirmDialog(
        title: 'Удалить алиас «${alias.name}»?',
        description: 'Путь на этом устройстве будет забыт. Задачи со '
            'ссылкой на алиас не изменятся: создадите алиас заново — '
            'ссылки оживут.',
        confirmLabel: 'удалить',
      ),
    );
    if (confirmed != true) return;
    await ref.read(folderAliasRepositoryProvider).delete(alias.name);
    _invalidateTree();
    await _reload();
  }
}

// ── Диалоги ────────────────────────────────────────────────────────────────

/// Диалог с полем ввода. validate возвращает текст ошибки или null
/// (тогда «создать»/«сохранить» закрывает диалог со значением).
/// folderPick добавляет кнопку «выбрать папку…» (file_picker).
class _InputDialog extends StatefulWidget {
  const _InputDialog({
    required this.title,
    required this.initial,
    required this.confirmLabel,
    this.folderPick = false,
    this.validate,
  });

  final String title;
  final String initial;
  final String confirmLabel;
  final bool folderPick;
  final String? Function(String value)? validate;

  @override
  State<_InputDialog> createState() => _InputDialogState();
}

class _InputDialogState extends State<_InputDialog> {
  late final TextEditingController _controller;
  String? _error; // сообщение валидации — серым, без цвета ошибки

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickFolder() async {
    // Свой проводник вместо FilePicker (единообразие с бэкапами и
    // поддержка реальных путей на Android).
    final picked = await showDirectoryPicker(
      context: context,
      initialPath: _controller.text,
    );
    if (picked != null && mounted) {
      setState(() {
        _controller.text = picked;
      });
    }
  }

  void _submit() {
    final error = widget.validate?.call(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(widget.title),
            TextField(
              controller: _controller,
              autofocus: true,
              style: const TextStyle(fontSize: AppAppearance.titleFontSize),
              decoration: thinFieldDecoration().copyWith(
                hintText: widget.folderPick ? 'C:\\Projects\\…' : 'project',
              ),
              // Правка после ошибки — сообщение уходит.
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: AppAppearance.previewFontSize,
                    color: AppAppearance.textSecondary,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            // Wrap, не Row: три кнопки на узком экране не влезут в ряд.
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 6,
              runSpacing: 4,
              children: [
                if (widget.folderPick)
                  DialogButton(label: 'выбрать папку…', onTap: _pickFolder),
                DialogButton(
                  label: 'отмена',
                  onTap: () => Navigator.pop(context),
                ),
                DialogButton(
                  label: widget.confirmLabel,
                  emphasized: true,
                  onTap: _submit,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Диалог подтверждения: вопрос, пояснение, «отмена» и подтверждение.
class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({
    required this.title,
    required this.description,
    required this.confirmLabel,
  });

  final String title;
  final String description;
  final String confirmLabel;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(title),
            const SizedBox(height: 4),
            Text(
              description,
              style: const TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: AppAppearance.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 6,
              children: [
                DialogButton(
                  label: 'отмена',
                  onTap: () => Navigator.pop(context),
                ),
                DialogButton(
                  label: confirmLabel,
                  emphasized: true,
                  onTap: () => Navigator.pop(context, true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
