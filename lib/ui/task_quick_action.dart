// ─────────────────────────────────────────────────────────────────────────
// task_quick_action.dart — кнопка быстрого действия в нижней панели
//
// Что делает — «Действие по умолчанию» ВЫДЕЛЕННОЙ задачи (код 36).
// Кнопка стоит слева в ряду кнопок добавления задач:
//
//   • «ничего» — кнопки нет;
//   • «открыть первый закреплённый» — первый файл общего списка
//     «закреплено (код 24) + медиа папки-Галереи (код 23)» открывается
//     своим просмотрщиком: txt — читалка, видео/аудио/картинки/PDF —
//     соответствующие экраны (openMediaFullscreen сам их разводит).
//     Для медиа список передаётся целиком, как в превью строки, —
//     в просмотрщике можно листать остальные файлы. Нет файлов (или
//     первый файл неподдерживаемого типа) — кнопки нет/ничего не
//     открывается;
//   • «запустить секундомер / таймер» — Старт ⇄ Пауза живого отсчёта
//     задачи, иконка как у кнопки «Старт» в таймере. Если раздел
//     «Таймер» скрыт в «Вид», таймер временно показывается в дереве
//     (пока идёт или на паузе); сброс возвращает скрытость.
//
// Кнопки нет и тогда, когда свойство таймера у задачи выключено: быстрый
// пуск не должен сам включать свойство (согласовано).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart' show FieldCodes;
import '../core/external/files_state_store.dart' show normalizeFileKey;
import '../core/media/media_gallery.dart'
    show
        FirstPinnedOpen,
        attachmentsOf,
        firstPinnedOpenOf,
        previewOverrideOf;
import '../core/media/media_thumb_source.dart'
    show MediaThumbSpec, firstThumbsOfTask;
import '../core/timer/task_timer.dart' show taskTimerFromJson;
import '../core/view/task_default_action.dart';
import '../state/app_state.dart'
    show
        UiTask,
        externalGatewayProvider,
        externalTreeProvider,
        filesStateStoreProvider;
import '../state/media_providers.dart'
    show aliasPathResolverProvider, mediaCacheProvider;
import '../state/media_settings.dart' show mediaSettingsProvider;
import '../state/task_timers.dart' show taskTimersProvider;
import '../state/timer_quick_visibility.dart' show timerQuickVisibilityProvider;
import 'common_controls.dart';
import 'external_open_action.dart'
    show fileNameFromPath, openExternallyIfListed;
import 'media/media_fullscreen_screen.dart' show openMediaFullscreen;
import 'media/media_preview_row.dart' show MediaSettingsDefaults;
import 'reader_screen.dart';

class TaskQuickActionButton extends ConsumerWidget {
  const TaskQuickActionButton({super.key, required this.task});

  /// Выделенная задача: её свойства решают, что делает кнопка.
  final UiTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final action = taskDefaultActionFromValue(
      task.attrs[FieldCodes.defaultAction],
    );
    switch (action) {
      case TaskDefaultAction.none:
        return const SizedBox.shrink();
      case TaskDefaultAction.timer:
        return _buildTimer(ref);
      case TaskDefaultAction.openPinned:
        return _buildOpenPinned(context, ref);
    }
  }

  // ── Таймер ──────────────────────────────────────────────────────────────

  Widget _buildTimer(WidgetRef ref) {
    // Свойство выключено — быстрый пуск не включаем сам.
    final settings = taskTimerFromJson(task.attrs[FieldCodes.timer]);
    if (settings == null || !settings.enabled) return const SizedBox.shrink();

    final noteId = task.note.id;
    final running = ref.watch(
      taskTimersProvider.select((all) => all[noteId]?.running ?? false),
    );
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ToggleIconButton(
        // Подписи отличаются от кнопок таймера в строке («Старт»/«Пауза»):
        // строка и нижняя панель видны одновременно.
        tooltip: running ? 'Быстрая пауза' : 'Быстрый старт',
        icon: running ? Icons.pause : Icons.play_arrow,
        active: false,
        onPressed: () {
          final timers = ref.read(taskTimersProvider.notifier);
          // Отсчёт мог ещё не создаться (первый кадр после включения
          // свойства) — сверяем настройки, как виджеты таймера.
          if (ref.read(taskTimersProvider)[noteId] == null) {
            timers.applySettings(noteId, settings);
          }
          final active =
              ref.read(taskTimersProvider)[noteId]?.running ?? false;
          if (!active) {
            // Пуск: скрытый таймер временно показывается в дереве.
            ref.read(timerQuickVisibilityProvider.notifier).show(noteId);
          }
          timers.toggle(noteId);
        },
      ),
    );
  }

  // ── Первый закреплённый ─────────────────────────────────────────────────

  Widget _buildOpenPinned(BuildContext context, WidgetRef ref) {
    // Нечего открывать — кнопки нет.
    if (firstPinnedOpenOf(task.attrs) == FirstPinnedOpen.none) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ToggleIconButton(
        tooltip: 'Открыть первый закреплённый',
        icon: Icons.play_arrow,
        active: false,
        onPressed: () => _openFirstPinned(context, ref),
      ),
    );
  }

  /// Открыть первый файл общего списка. Расширение из списка «Внешнее
  /// открытие» — системная программа (важнее просмотрщика), иначе тип
  /// решает просмотрщик: txt — читалка, медиа — полноэкранный просмотр
  /// (он же разводит видео, аудио и PDF по своим экранам).
  Future<void> _openFirstPinned(BuildContext context, WidgetRef ref) async {
    final plan = firstPinnedOpenOf(task.attrs);
    if (plan == FirstPinnedOpen.none) return;

    final attachments = attachmentsOf(task.attrs);
    // Не-медиа: читалка только для txt (как книги проекта).
    if (plan == FirstPinnedOpen.reader) {
      final first = attachments.first;
      if (await openExternallyIfListed(
        context,
        ref,
        name: fileNameFromPath(first.relPath),
        resolvePath: () => ref.read(aliasPathResolverProvider)(
          '${first.alias}/${first.relPath}',
        ),
      )) {
        return;
      }
      if (!context.mounted) return;
      await _openReader(context, ref, first.alias, first.relPath);
      return;
    }

    final first = attachments.isEmpty ? null : attachments.first;
    final specs = await _mediaSpecs(ref);
    if (!context.mounted || specs.isEmpty) return;
    final index = first == null
        ? 0
        : specs.indexWhere(
            (s) => s.alias == first.alias && s.relPath == first.relPath,
          );
    final at = index < 0 ? 0 : index;
    final tree = ref.read(externalTreeProvider.notifier);
    final opening = specs[at];
    if (await openExternallyIfListed(
      context,
      ref,
      name: opening.name,
      resolvePath: () async {
        final root = tree.rootPathOf(opening.alias);
        return root == null ? null : '$root/${opening.relPath}';
      },
    )) {
      return;
    }
    if (!context.mounted) return;
    await openMediaFullscreen(
      context: context,
      specs: specs,
      initialIndex: at,
      // Кэш тумбнейлов — запасная картинка, если исходника нет; он может
      // быть ещё не открыт (полноэкранному просмотру не обязателен).
      cache: ref.read(mediaCacheProvider).value,
      pathFor: (spec) {
        final root = tree.rootPathOf(spec.alias);
        return root == null ? '' : '$root/${spec.relPath}';
      },
      // Как запускать видео — из настроек медиа.
      videoStartMode: ref.read(mediaSettingsProvider).videoStartMode,
    );
  }

  /// Список медиа для листания: все закреплённые файлы (код 24) + медиа
  /// галереи (код 23) — в том же порядке и объёме, что в превью строки.
  /// Лимит увеличен на число закреплённых: они входят целиком, галерея
  /// добирает остаток.
  Future<List<MediaThumbSpec>> _mediaSpecs(WidgetRef ref) {
    final global = ref.read(mediaSettingsProvider).asGlobalOverride();
    final merged = previewOverrideOf(task.attrs).merge(global);
    final cols = merged.cols;
    final rows = merged.rows ?? MediaSettingsDefaults.listPreviewRows;
    final perRow = cols ?? MediaSettingsDefaults.maxPerRowWhenUnlimited;
    final attachments = attachmentsOf(task.attrs).length;
    return firstThumbsOfTask(
      attrs: task.attrs,
      limit: rows * perRow + attachments,
      gateway: ref.read(externalGatewayProvider),
      resolver: ref.read(aliasPathResolverProvider),
      globalPreview: global,
    );
  }

  /// Читалка txt-файла из внешней папки: путь — по алиасу, ключ и
  /// отпечаток — как у книги в дереве (позиция чтения и оценка те же).
  Future<void> _openReader(
    BuildContext context,
    WidgetRef ref,
    String alias,
    String relPath,
  ) async {
    final gateway = ref.read(externalGatewayProvider);
    final abs = await ref.read(aliasPathResolverProvider)('$alias/$relPath');
    if (abs == null || abs.isEmpty || !context.mounted) return;
    final slash = relPath.lastIndexOf('/');
    final sub = slash < 0 ? '' : relPath.substring(0, slash);
    final name = slash < 0 ? relPath : relPath.substring(slash + 1);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(
          fileKey: normalizeFileKey(alias, sub, name),
          fileName: name,
          readText: (_) => gateway.readText(abs),
          fileFingerprint: () async => (await gateway.fingerprintOf(abs))?.key,
          store: ref.read(filesStateStoreProvider),
        ),
      ),
    );
  }
}
