// ─────────────────────────────────────────────────────────────────────────
// media_settings_section.dart — секция «Медиа» в настройках
//
// Живёт в settings_screen.dart между «Читалкой» и «Строкой задачи».
// Позволяет менять глобальные настройки media.* :
//   • превью в списке (cols / rows / height);
//   • сетку галереи (galleryCols);
//   • тумблер «показывать превью в списке по умолчанию»;
//   • режим запуска видео (media.videoStartMode): «по умолчанию»
//     (Android — полный экран, Windows — окно), «в окне», «на весь экран»;
//   • очистку кэша тумбнейлов (с показом текущего размера) и лимит
//     размера кэша (МБ, по умолчанию 1 ГБ; больше — авто-LRU).
//
// Все значения — через mediaSettingsProvider (Notifier). Изменения
// пишутся сразу при onChanged (как «скрыть через время» и «сдвиг
// строки»); журнала отмены у настроек нет — это вид, а не данные.
//
// Числовые поля с digitsOnly и подписью: пустое/невалидное значение не
// сохраняем (поле ждёт валидного ввода). Исключение — «колонок»: поле
// можно оставить пустым, это значит «без ограничения по количеству»
// (null в настройках). Клампы диапазонов — внутри Notifier
// (setListPreviewCols и т.п.): даже если UI пропустит 999, в базу уедет 6.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/media/media_cache.dart';
import '../../core/media/media_video_start.dart' show MediaVideoStartMode;
import '../../state/media_providers.dart' show mediaCacheProvider;
import '../../state/media_settings.dart'
    show MediaSettings, mediaSettingsProvider;
import '../appearance.dart';
import '../common_controls.dart';

/// Секция настроек медиа. ConsumerWidget: подписана на mediaSettings и
/// mediaCacheProvider, перерисовывается при смене.
class MediaSettingsSection extends ConsumerStatefulWidget {
  const MediaSettingsSection({super.key});

  @override
  ConsumerState<MediaSettingsSection> createState() =>
      _MediaSettingsSectionState();
}

class _MediaSettingsSectionState
    extends ConsumerState<MediaSettingsSection> {
  // Контроллеры — чтобы значения отображались в полях. Обновляются
  // при загрузке настроек и при «сбросе к дефолту» (если добавим).
  late TextEditingController _colsCtrl;
  late TextEditingController _rowsCtrl;
  late TextEditingController _heightCtrl;
  late TextEditingController _galleryColsCtrl;
  late TextEditingController _cacheLimitCtrl;
  bool _inited = false;

  /// Размер кэша тумбнейлов. null — не посчитан / кэш не открыт.
  int? _cacheSize;
  bool _cacheSizeLoading = false;

  @override
  void dispose() {
    if (_inited) {
      _colsCtrl.dispose();
      _rowsCtrl.dispose();
      _heightCtrl.dispose();
      _galleryColsCtrl.dispose();
      _cacheLimitCtrl.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Один раз: контроллеры с текущими значениями (после load()).
    final s = ref.watch(mediaSettingsProvider);
    if (!_inited) {
      _inited = true;
      _colsCtrl = TextEditingController(
        text: s.listPreviewCols?.toString() ?? '',
      );
      _rowsCtrl = TextEditingController(
        text: s.listPreviewRows.toString(),
      );
      _heightCtrl = TextEditingController(
        text: s.listPreviewHeight.toString(),
      );
      _galleryColsCtrl = TextEditingController(
        text: s.galleryCols.toString(),
      );
      _cacheLimitCtrl = TextEditingController(
        text: s.cacheLimitMb.toString(),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Превью в списке ─────────────────────────────────────────
        _subtitle('Превью в списке'),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Row(
            children: [
              _numField(
                controller: _colsCtrl,
                hint: 'колонок (пусто — без ограничения)',
                onChanged: (n) =>
                    ref.read(mediaSettingsProvider.notifier).setListPreviewCols(n),
                onEmpty: () =>
                    ref.read(mediaSettingsProvider.notifier).setListPreviewCols(null),
              ),
              const SizedBox(width: 6),
              _numField(
                controller: _rowsCtrl,
                hint: 'строк (по умолч. '
                    '${MediaSettings.defaultListPreviewRows})',
                onChanged: (n) =>
                    ref.read(mediaSettingsProvider.notifier).setListPreviewRows(n),
              ),
              const SizedBox(width: 6),
              _numField(
                controller: _heightCtrl,
                hint: 'высота, px (по умолч. '
                    '${MediaSettings.defaultListPreviewHeight})',
                onChanged: (n) => ref
                    .read(mediaSettingsProvider.notifier)
                    .setListPreviewHeight(n),
              ),
            ],
          ),
        ),
        // Тумблер «показывать по умолчанию».
        _switchRow(
          title: 'Показывать превью в списке по умолчанию',
          value: s.showInListDefault,
          onChanged: (v) => ref
              .read(mediaSettingsProvider.notifier)
              .setShowInListDefault(v),
        ),
        // ── Галерея ─────────────────────────────────────────────────
        _subtitle('Галерея'),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Row(
            children: [
              _numField(
                controller: _galleryColsCtrl,
                hint: 'колонок в галерее (по умолч. '
                    '${MediaSettings.defaultGalleryCols})',
                onChanged: (n) => ref
                    .read(mediaSettingsProvider.notifier)
                    .setGalleryCols(n),
              ),
            ],
          ),
        ),
        // ── Как запускать видео ─────────────────────────────────────
        _subtitle('Видео'),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Wrap: три чипа + подпись влезают в узкое окно без
              // переполнения.
              Wrap(
                spacing: 4,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Запускать',
                    style: TextStyle(fontSize: AppAppearance.titleFontSize),
                  ),
                  for (final mode in MediaVideoStartMode.values)
                    SegmentChip(
                      text: mode.label,
                      active: s.videoStartMode == mode,
                      onTap: () => ref
                          .read(mediaSettingsProvider.notifier)
                          .setVideoStartMode(mode),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              const Text(
                'По умолчанию: Android — на весь экран, Windows — в окне.',
                style: TextStyle(
                  fontSize: AppAppearance.previewFontSize,
                  color: AppAppearance.textSecondary,
                ),
              ),
            ],
          ),
        ),
        // ── Кэш тумбнейлов ─────────────────────────────────────────
        _subtitle('Кэш тумбнейлов'),
        _cacheRow(),
      ],
    );
  }

  // ── Строки секции ─────────────────────────────────────────────────────

  /// Подзаголовок секции: мелкий, серый, с отступом как у полей.
  Widget _subtitle(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: AppAppearance.previewFontSize,
          color: AppAppearance.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// Числовое поле с подписью под ним. [hint] — готовый текст подписи
  /// (в нём же дефолт). [onEmpty] — поле можно оставить пустым: пустое
  /// поле вызывает его (колонки: пусто = без ограничения). Без [onEmpty]
  /// пустое/невалидное значение не сохраняется (ждём числа).
  Widget _numField({
    required TextEditingController controller,
    required String hint,
    required ValueChanged<int> onChanged,
    VoidCallback? onEmpty,
  }) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: AppAppearance.titleFontSize),
            decoration: thinFieldDecoration(),
            onChanged: (v) {
              final n = int.tryParse(v);
              if (n != null) {
                onChanged(n);
                return;
              }
              if (v.isEmpty) onEmpty?.call();
            },
          ),
          const SizedBox(height: 2),
          Text(
            hint,
            style: const TextStyle(
              fontSize: AppAppearance.previewFontSize,
              color: AppAppearance.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  /// Компактная строка-свитч в стиле _switchTile из settings_screen.
  Widget _switchRow({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 1, 12, 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                ),
              ),
            ),
            // Мини-свитч той же геометрии, что _MiniSwitch в
            // settings_screen. Локальная копия: приватный класс
            // settings_screen недоступен; лучше дублировать визуал,
            // чем тянуть лишний публичный класс.
            _MiniSwitchLike(value: value),
          ],
        ),
      ),
    );
  }

  /// Строка «Кэш тумбнейлов»: занято + «Очистить» и лимит размера.
  /// Лимит — не чаще проверки: авто-LRU сносит самые давно читанные
  /// тумбнейлы, когда кэш перерастает это значение.
  Widget _cacheRow() {
    final cacheAsync = ref.watch(mediaCacheProvider);
    final cache = cacheAsync.value;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 1, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _cacheSizeLabel(cache),
                  style: const TextStyle(
                    fontSize: AppAppearance.titleFontSize,
                  ),
                ),
              ),
              DialogButton(
                label: 'Очистить',
                emphasized: false,
                onTap: cache == null ? () {} : () => _clearCache(cache),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _numField(
                controller: _cacheLimitCtrl,
                hint: 'макс. размер, МБ (по умолч. '
                    '${MediaSettings.defaultCacheLimitMb})',
                onChanged: _setCacheLimitMb,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Сменить лимит кэша: сохранить настройку и применить к живому кэшу
  /// (подрезать сразу, не дожидаясь следующей записи).
  void _setCacheLimitMb(int mb) {
    ref.read(mediaSettingsProvider.notifier).setCacheLimitMb(mb);
    final cache = ref.read(mediaCacheProvider).value;
    if (cache == null) return;
    // Кламп тот же, что в настройках: 64 МБ … 100 ГБ.
    final clamped = mb < 64 ? 64 : (mb > 102400 ? 102400 : mb);
    cache.maxBytes = clamped * 1024 * 1024;
    unawaited(cache.enforceLimit());
  }

  String _cacheSizeLabel(MediaCache? cache) {
    if (cache == null) return 'Кэш не открыт';
    if (_cacheSizeLoading) return 'Считаю размер…';
    final size = _cacheSize;
    if (size == null) return 'Размер неизвестен';
    if (size == 0) return 'Кэш пуст';
    return 'Занято: ${_fmtBytes(size)}';
  }

  static String _fmtBytes(int n) {
    if (n < 1024) return '$n Б';
    if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(1)} КБ';
    if (n < 1024 * 1024 * 1024) {
      return '${(n / (1024 * 1024)).toStringAsFixed(1)} МБ';
    }
    return '${(n / (1024 * 1024 * 1024)).toStringAsFixed(2)} ГБ';
  }

  Future<void> _clearCache(MediaCache cache) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppAppearance.background,
        title: const Text(
          'Очистить кэш тумбнейлов?',
          style: TextStyle(
            fontSize: AppAppearance.appBarFontSize,
            color: AppAppearance.textPrimary,
          ),
        ),
        content: const Text(
          'Кэш пересоздастся сам при просмотре следующих файлов. '
          'Файлы на диске не тронуты.',
          style: TextStyle(
            fontSize: AppAppearance.previewFontSize,
            color: AppAppearance.textSecondary,
          ),
        ),
        actions: [
          DialogButton(
            label: 'Отмена',
            onTap: () => Navigator.of(ctx).pop(false),
          ),
          DialogButton(
            label: 'Очистить',
            emphasized: true,
            onTap: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await cache.clear();
    if (!mounted) return;
    setState(() => _cacheSize = 0);
  }

  /// Посчитать размер один раз (лениво, после первого кадра —
  /// чтобы не блокировать build дисковым обходом). Вызывается
  /// из didChangeDependencies или через post-frame при показе.
  Future<void> _refreshCacheSize() async {
    final cache = ref.read(mediaCacheProvider).value;
    if (cache == null) return;
    if (_cacheSizeLoading) return;
    setState(() => _cacheSizeLoading = true);
    final n = await cache.totalSize();
    if (!mounted) return;
    setState(() {
      _cacheSizeLoading = false;
      _cacheSize = n;
    });
  }

  @override
  void initState() {
    super.initState();
    // Размер кэша — после первого кадра, чтобы не блокировать показ
    // экрана настроек.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshCacheSize();
    });
  }
}

/// Локальный аналог _MiniSwitch из settings_screen: чтобы не тянуть
/// приватный класс (или публичный общий — тогда надо править
/// common_controls и settings_screen). Дублируем визуал 1:1.
class _MiniSwitchLike extends StatelessWidget {
  const _MiniSwitchLike({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    final w = AppAppearance.miniSwitchWidth;
    final h = AppAppearance.miniSwitchHeight;
    final r = AppAppearance.miniSwitchThumb;
    final bw = AppAppearance.miniSwitchBorderWidth;
    return SizedBox(
      width: w,
      height: h,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: value ? AppAppearance.accent : AppAppearance.background,
          border: Border.all(color: AppAppearance.accent, width: bw),
          borderRadius: BorderRadius.circular(h / 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 120),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: r * 2,
              height: r * 2,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: value
                    ? AppAppearance.background
                    : AppAppearance.accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}