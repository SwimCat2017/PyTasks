// ─────────────────────────────────────────────────────────────────────────
// backup_screen.dart — «Резервные копии» (настройки → бэкапы)
//
// Экран в стиле aliases_screen: строка папки, список бэкапов, кнопки
// «выбрать папку», «создать сейчас». Внизу — «восстановить из архива…»
// (выбор .zip через file_picker), с диалогом подтверждения и
// закрытием БД перед подменой. После восстановления — диалог
// «База восстановлена» и закрытие приложения: пользователь сам
// откроет заново, уже с восстановленной базой.
//
// Красная плашка (единственное исключение из ч/б, согласовано
// 2026-11-18) — если папка не настроена.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemNavigator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import '../core/backup/backup_service.dart';
import '../state/app_state.dart' show appDatabaseProvider;
import '../state/backup_settings.dart';
import 'appearance.dart';
import 'common_controls.dart' show DialogButton, SectionLabel, SmallIconButton;
import 'directory_picker_dialog.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Перечитать при открытии: файловая система могла измениться.
    Future.microtask(() => ref.read(backupSettingsProvider.notifier).load());
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(backupSettingsProvider);
    final notifier = ref.read(backupSettingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Резервные копии',
          style: TextStyle(fontSize: AppAppearance.appBarFontSize),
        ),
      ),
      body: ListView(
        children: [
          if (s.status == BackupFolderStatus.notConfigured) _redBanner(),
          if (s.status == BackupFolderStatus.unavailable) _unavailableBanner(),
          _folderRow(s),
          _actionsRow(notifier),
          const SizedBox(height: 8),
          _section('Архивы (${s.entries.length})'),
          if (s.entries.isEmpty && s.status == BackupFolderStatus.ok)
            _emptyHint(),
          for (final e in s.entries) _backupRow(e),
          const SizedBox(height: 12),
          _restoreRow(),
          if (s.lastError != null) _errorLine(s.lastError!),
        ],
      ),
    );
  }

  /// Красная плашка: папка бэкапов не настроена. Единственное
  /// исключение из ч/б (согласовано 2026-11-18). Кнопка «выбрать папку»
  /// тут же — чтобы пользователь сразу решал проблему.
  Widget _redBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFD32F2F),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Папка для бэкапов не настроена',
            style: TextStyle(
              fontSize: AppAppearance.titleFontSize,
              color: Color(0xFFFFFFFF),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Без папки резервные копии не создаются. Выберите папку на '
            'диске (флешку, «Документы», облако) — при переустановке '
            'программы её можно будет использовать для восстановления.',
            style: TextStyle(
              fontSize: AppAppearance.previewFontSize,
              color: Color(0xFFFFFFFF),
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: DialogButton(
              label: 'выбрать папку',
              emphasized: true,
              onTap: _pickFolder,
            ),
          ),
        ],
      ),
    );
  }

  /// Плашка «папка недоступна» — без красного, ч/б (как в aliases).
  Widget _unavailableBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              'Папка недоступна: ${ref.read(backupSettingsProvider).folderPath ?? ''}',
              style: const TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: AppAppearance.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          DialogButton(label: 'сменить', onTap: _pickFolder),
        ],
      ),
    );
  }

  Widget _folderRow(BackupState s) {
    final path = s.folderPath;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              path == null ? 'папка не выбрана' : path,
              style: const TextStyle(fontSize: AppAppearance.titleFontSize),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          DialogButton(
            label: path == null ? 'выбрать папку' : 'сменить папку',
            onTap: _pickFolder,
          ),
        ],
      ),
    );
  }

  Widget _actionsRow(BackupSettings notifier) {
    final enabled = ref.read(backupSettingsProvider).status ==
        BackupFolderStatus.ok;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _busy ? 'работаю…' : 'создать бэкап сейчас',
              style: const TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
          ),
          const SizedBox(width: 6),
          DialogButton(
            label: 'создать',
            emphasized: true,
            // onTap не nullable в DialogButton — при disabled передаём
            // пустой колбэк. Сам DialogButton не «серый» по визуалу;
            // если хочется визуально отключить — правка common_controls
            // отдельным шагом (сейчас не делаем).
            onTap: () {
              if (enabled && !_busy) _manualBackup(notifier);
            },
          ),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            color: AppAppearance.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      );

  Widget _emptyHint() => const Padding(
        padding: EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: Text(
          'пока нет архивов',
          style: TextStyle(
            fontSize: AppAppearance.previewFontSize,
            color: AppAppearance.textSecondary,
          ),
        ),
      );

  Widget _backupRow(BackupEntry e) {
    // Подпись типа — по-русски, чтобы не «daily/…».
    final typeLabel = switch (e.type) {
      BackupType.daily => 'день',
      BackupType.weekly => 'неделя',
      BackupType.monthly => 'месяц',
      BackupType.yearly => 'год',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.fileName,
                  style: const TextStyle(
                    fontSize: AppAppearance.titleFontSize,
                  ),
                ),
                Text(
                  _formatDate(e.date) + ' · ' + typeLabel,
                  style: const TextStyle(
                    fontSize: AppAppearance.previewFontSize,
                    color: AppAppearance.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          SmallIconButton(
            tooltip: 'восстановить из этого архива',
            icon: Icons.restore,
            onPressed: () => _restore(e.file),
          ),
        ],
      ),
    );
  }

  Widget _restoreRow() {
    return InkWell(
      onTap: _pickArchiveToRestore,
      child: const Padding(
        padding: EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(
          children: [
            Icon(Icons.upload_file,
                size: 16, color: AppAppearance.textPrimary),
            SizedBox(width: 6),
            Text(
              'восстановить из файла…',
              style: TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorLine(String err) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Text(
          err,
          style: const TextStyle(
            fontSize: AppAppearance.previewFontSize,
            color: AppAppearance.textSecondary,
          ),
        ),
      );

  // ── Действия ─────────────────────────────────────────────────────────

  Future<void> _pickFolder() async {
    // Используем наш собственный проводник, который возвращает реальный
    // путь (dart:io), а не виртуальный URI от системного SAF.
    final picked = await showDirectoryPicker(
      context: context,
      initialPath: ref.read(backupSettingsProvider).folderPath,
    );
    if (picked == null || !mounted) return;
    await ref.read(backupSettingsProvider.notifier).setFolder(picked);
  }

  Future<void> _manualBackup(BackupSettings notifier) async {
    setState(() => _busy = true);
    try {
      final ok = await notifier.runAutoBackup();
      if (!mounted) return;
      if (!ok) {
        // Ошибку покажет lastError — ничего не добавляем.
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickArchiveToRestore() async {
    // Используем наш файловый проводник (dart:io) вместо FilePicker.
    // Позволяет зайти в корень на Android и получает реальный путь.
    final path = await showFilePicker(
      context: context,
      initialPath: ref.read(backupSettingsProvider).folderPath,
      allowedExtensions: ['zip'],
    );
    if (path == null || !mounted) return;
    await _restore(File(path));
  }

  Future<void> _restore(File zipFile) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => _ConfirmDialog(
        title: 'Восстановить базу из архива?',
        description: 'Текущая база будет заменена содержимым '
            '«${zipFile.uri.pathSegments.last}». Перед заменой '
            'текущая база сохранится в папке бэкапов '
            '(py_tasks.before-restore-*.zip). После восстановления '
            'программу нужно перезапустить.',
        confirmLabel: 'восстановить',
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      // Закрыть текущую БД — иначе файл занят и его нельзя подменить.
      await ref.read(appDatabaseProvider).close();
      final err =
          await ref.read(backupSettingsProvider.notifier).restoreFrom(zipFile);
      if (!mounted) return;
      if (err != null) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => _InfoDialog(
            title: 'Не удалось восстановить',
            description: err,
          ),
        );
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (ctx) => _InfoDialog(
          title: 'База восстановлена',
          description: 'Приложение закроется, чтобы не работать со '
              'старой базой. Откройте его заново — данные будут уже '
              'из восстановленного архива.',
        ),
      );
      // Закрываем приложение. Пользователь не должен продолжить
      // работу с закрытой БД (все провайдеры упадут при первом же
      // действии). Пусть закроет и откроет заново — так надёжнее.
      await _closeApp();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Закрыть приложение. На Windows — windowManager.close() с
  /// отключённым preventClose (иначе трей перехватит «×» и спрячет
  /// окно вместо выхода). На Android — SystemNavigator.pop().
  /// Ошибки глотаем: в тестах плагины не подняты, но полный путь
  /// восстановления в тестах и не гоняется.
  Future<void> _closeApp() async {
    if (Platform.isWindows) {
      try {
        // Снять перехват закрытия (WindowsTray ставит preventClose(true))
        // — иначе приложение свернётся в трей, а не закроется.
        await windowManager.setPreventClose(false);
        await windowManager.close();
      } catch (_) {
        // тихо: тесты / окно недоступно
      }
      return;
    }
    if (Platform.isAndroid) {
      try {
        await SystemNavigator.pop();
      } catch (_) {
        // тихо: тесты
      }
    }
  }

  static String _formatDate(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd.$mm.${d.year}';
  }
}

// ── Диалоги ────────────────────────────────────────────────────────────────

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
    return AlertDialog(
      backgroundColor: AppAppearance.background,
      title: Text(
        title,
        style: const TextStyle(
          fontSize: AppAppearance.appBarFontSize,
          color: AppAppearance.textPrimary,
        ),
      ),
      content: Text(
        description,
        style: const TextStyle(
          fontSize: AppAppearance.previewFontSize,
          color: AppAppearance.textSecondary,
        ),
      ),
      actions: [
        DialogButton(
          label: 'отмена',
          onTap: () => Navigator.pop(context, false),
        ),
        DialogButton(
          label: confirmLabel,
          emphasized: true,
          onTap: () => Navigator.pop(context, true),
        ),
      ],
    );
  }
}

class _InfoDialog extends StatelessWidget {
  const _InfoDialog({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppAppearance.background,
      title: Text(
        title,
        style: const TextStyle(
          fontSize: AppAppearance.appBarFontSize,
          color: AppAppearance.textPrimary,
        ),
      ),
      content: Text(
        description,
        style: const TextStyle(
          fontSize: AppAppearance.previewFontSize,
          color: AppAppearance.textSecondary,
        ),
      ),
      actions: [
        DialogButton(
          label: 'ок',
          emphasized: true,
          onTap: () => Navigator.pop(context),
        ),
      ],
    );
  }
}