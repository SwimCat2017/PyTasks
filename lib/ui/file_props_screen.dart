// ─────────────────────────────────────────────────────────────────────────
// file_props_screen.dart — экран свойств файла (название, описание,
// звёзды, «Открыть»)
//
// Один экран для ВСЕХ типов файлов (решение 11 плана): книга, картинка,
// pdf — разница только в кнопке «Открыть». Вход — (alias, relPath), а не
// абсолютный путь: путь до устройства разрешается здесь же (алиасы —
// локальны), а идентичность строки files_states — ОТПЕЧАТОК файла
// (размер + SHA-256 головы), поэтому свойства, рейтинг и позиция чтения
// находятся и после переезда/переименования файла.
//
// Строки в files_states может не быть: экран открывается с пустыми
// полями, первая запись заведёт строку открытием (openFile — по
// отпечатку), как читалка и полноэкранный просмотр.
//
// Название, описание и оценка — черновик в полях; ЗАПИСЬ — при любом
// уходе с экрана (стрелка «назад», системный «назад», «Открыть»): одна
// операция журнала на все три поля (общий txId в setFileProps) — один
// Ctrl+Z возвращает всё.
//
// «Открыть»: txt — читалка (позиция чтения не пересчитывается: строка
// ищется по отпечатку, позиция уже в ней), картинка — полноэкранный
// просмотр, видео — видеоплеер, аудио — аудиоплеер, PDF — просмотр
// страниц, остальные типы — кнопки нет.
//
// Расширение из списка «Внешнее открытие» (настройки программы) важнее
// встроенного просмотрщика: тогда «Открыть» запускает программу,
// назначенную в системе по умолчанию, по полному пути; ошибка —
// SnackBar. Файлы с расширениями вне списка внешней программой не
// открываются.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../core/db/app_database.dart' show FileState;
import '../core/external/files_state_store.dart' show normalizeFileKey;
import '../core/media/media_thumb_source.dart' show MediaThumbSpec;
import '../core/media/media_types.dart' show MediaKind, MediaTypes;
import '../state/app_state.dart'
    show
        externalGatewayProvider,
        filesRatingsVersionProvider,
        filesStateStoreProvider;
import '../state/external_open_settings.dart'
    show externalOpenSettingsProvider;
import '../state/media_providers.dart'
    show aliasPathResolverProvider, mediaCacheProvider;
import '../state/media_settings.dart' show mediaSettingsProvider;
import 'appearance.dart';
import 'common_controls.dart';
import 'external_open_action.dart' show openExternallyIfListed;
import 'media/media_fullscreen_screen.dart' show openMediaFullscreen;
import 'reader_screen.dart';

class FilePropsScreen extends ConsumerStatefulWidget {
  const FilePropsScreen({
    super.key,
    required this.alias,
    required this.relPath,
  });

  /// Алиас, к которому принадлежит файл.
  final String alias;

  /// Путь файла внутри алиаса: сегменты через '/', последний — имя файла.
  final String relPath;

  @override
  ConsumerState<FilePropsScreen> createState() => _FilePropsScreenState();
}

class _FilePropsScreenState extends ConsumerState<FilePropsScreen> {
  late final TextEditingController _title = TextEditingController();
  late final TextEditingController _desc = TextEditingController();
  int _rating = 0;
  FileState? _row; // строка files_states; null — файла в базе ещё нет
  String? _absPath; // полный путь (алиас → путь устройства), для шлюза
  bool _busy = false; // открытие в полёте — тап не двоится
  bool _leaving = false; // уход уже идёт — сохранение и поп не двоят

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  /// Имя файла из пути («a.txt») — подпись и запасное название.
  String get _fileName {
    final parts =
        widget.relPath.split('/').where((s) => s.trim().isNotEmpty).toList();
    return parts.isEmpty ? '' : parts.last;
  }

  /// Папка файла от корня алиаса ('' — файл в корне).
  String get _folderRel {
    final i = widget.relPath.lastIndexOf('/');
    return i < 0 ? '' : widget.relPath.substring(0, i);
  }

  /// Ключ файла в files_states: «алиас/подпуть/имя».
  String get _fileKey =>
      normalizeFileKey(widget.alias, _folderRel, _fileName);

  /// Тип медиа (картинка, видео, аудио, PDF) или null — обычный файл.
  MediaKind? get _mediaKind => MediaTypes.kindOf(_fileName);

  /// Полный путь файла на этом устройстве (null — алиас без пути).
  Future<String?> _resolvePath() async {
    final cached = _absPath;
    if (cached != null) return cached;
    final resolved = await ref.read(aliasPathResolverProvider)(
      widget.alias.isEmpty ? '' : '${widget.alias}/${widget.relPath}',
    );
    _absPath = resolved;
    return resolved;
  }

  // ── Загрузка ───────────────────────────────────────────────────────────

  /// Загрузка по ОТПЕЧАТКУ: сперва byHash (файл переехал/переименован —
  /// свойства нашлись), затем byKey (отпечаток не прочитался, строка
  /// осталась от прошлого открытия). Нет ни того ни другого — пустые
  /// поля: экран всё равно открыт, записи разберутся при сохранении.
  /// Ссылки на провайдеры — ДО ожиданий: после dispose ими нельзя.
  Future<void> _load() async {
    final store = ref.read(filesStateStoreProvider);
    final gateway = ref.read(externalGatewayProvider);
    try {
      final abs = await _resolvePath();
      FileState? row;
      if (abs != null && abs.isNotEmpty) {
        final fingerprint = await gateway.fingerprintOf(abs);
        if (fingerprint != null) row = await store.byHash(fingerprint.key);
      }
      row ??= await store.byKey(_fileKey);
      if (!mounted) return;
      setState(() {
        _row = row;
        _title.text = row?.title ?? '';
        _desc.text = row?.description ?? '';
        _rating = row?.rating ?? 0;
      });
    } catch (_) {
      // не спросилось — пустые поля, экран жив (список важнее)
    }
  }

  // ── Действия ───────────────────────────────────────────────────────────

  /// Тап по звезде: черновик оценки; повторный тап по текущей — сброс
  /// (как в читалке и полноэкранном просмотре). В базу — при уходе.
  void _tapStar(int stars) {
    setState(() => _rating = stars == _rating ? 0 : stars);
  }

  /// Записать черновик, если он отличается от сохранённого: название,
  /// описание и оценка — ОДНОЙ операцией журнала (общий txId — один
  /// Ctrl+Z на всё). Не изменилось — не действие. Строки нет — сперва
  /// открытие по отпечатку: строка заведётся или переедет на этот путь,
  /// как в читалке и просмотре. Файл не читается — писать некуда: уходим
  /// без записи. Экран НЕ закрывает — закрытие решает вызывающий.
  Future<void> _saveIfChanged() async {
    final key = _fileKey;
    final row = _row;
    final changed =
        _nullIfBlank(_title.text) != row?.title ||
        _nullIfBlank(_desc.text) != row?.description ||
        _rating != (row?.rating ?? 0);
    if (!changed) return;
    final store = ref.read(filesStateStoreProvider);
    final gateway = ref.read(externalGatewayProvider);
    final ratings = ref.read(filesRatingsVersionProvider.notifier);
    var target = row;
    try {
      final abs = await _resolvePath();
      if (abs != null && abs.isNotEmpty) {
        final fingerprint = await gateway.fingerprintOf(abs);
        if (fingerprint != null) {
          _row = target = await store.openFile(
            fileKey: key,
            fileHash: fingerprint.key,
          );
        }
      }
    } catch (_) {
      // отпечаток не прочитался — остаёмся со строкой, что была
    }
    if (target == null) return; // не читается — писать некуда
    await store.setFileProps(
      key,
      title: _title.text,
      description: _desc.text,
      rating: _rating,
    );
    // Дневник подхватить (Ctrl+Z узнает) и список разбудить: строки
    // перерисуют название и звёзды; bump заодно обновляет и глубину
    // отмены в состоянии списка — стрелки в шапке оживают сразу.
    await ratings.bump();
  }

  /// «Открыть» для книги: сперва черновик — в базу (это тоже уход с
  /// экрана: иначе возврат из читалки перечитал бы поля из базы и затёр
  /// несохранённую правку), затем читалка поверх свойств. Вернулись —
  /// версию вверх и поля перечитать.
  Future<void> _openText() async {
    if (_busy) return;
    _busy = true;
    final store = ref.read(filesStateStoreProvider);
    final gateway = ref.read(externalGatewayProvider);
    final ratings = ref.read(filesRatingsVersionProvider.notifier);
    final key = _fileKey;
    final name = _fileName;
    try {
      await _saveIfChanged();
      if (!mounted) return;
      final abs = await _resolvePath();
      if (abs == null) return;
      // Открытие идёт через await — экран мог закрыться, пока путь
      // разрешался; перед работой с контекстом проверяем ещё раз.
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReaderScreen(
            fileKey: key,
            fileName: name,
            readText: (_) => gateway.readText(abs),
            fileFingerprint: () async {
              final fp = await gateway.fingerprintOf(abs);
              return fp?.key;
            },
            store: store,
          ),
        ),
      );
      if (!mounted) return;
      await ratings.bump();
      await _load();
    } finally {
      _busy = false;
    }
  }

  /// «Открыть» для картинки, видео, аудио или PDF: полноэкранный просмотр
  /// (openMediaFullscreen уводит видео в видеоплеер, аудио — в аудиоплеер,
  /// PDF — в просмотр страниц). Список — из одного файла (листания нет):
  /// соседей по папке экран свойств не листит.
  Future<void> _openImage() async {
    if (_busy) return;
    _busy = true;
    try {
      await _saveIfChanged();
      if (!mounted) return;
      final abs = await _resolvePath();
      if (abs == null || abs.isEmpty) return;
      // Просмотр открывается через await — экран мог закрыться, пока путь
      // разрешался; перед работой с контекстом проверяем ещё раз.
      if (!mounted) return;
      final spec = MediaThumbSpec(
        alias: widget.alias,
        relPath: widget.relPath,
        kind: _mediaKind ?? MediaKind.image,
        name: _fileName,
        size: 0,
        mtimeMs: 0,
      );
      await openMediaFullscreen(
        context: context,
        specs: [spec],
        initialIndex: 0,
        // Кэш тумбнейлов — запасная картинка, если исходника нет. Он
        // может быть ещё не открыт: полноэкранному просмотру кэш не
        // обязателен (`.value` у AsyncValue в Riverpod 3.x — nullable).
        cache: ref.read(mediaCacheProvider).value,
        pathFor: (_) => abs,
        // Как запускать видео — из настроек медиа.
        videoStartMode: ref.read(mediaSettingsProvider).videoStartMode,
      );
      if (!mounted) return;
      await ref.read(filesRatingsVersionProvider.notifier).bump();
      await _load();
    } finally {
      _busy = false;
    }
  }

  /// «Открыть» внешней программой: расширение в списке настроек важнее
  /// встроенного просмотрщика. Черновик свойств — в базу (как у других
  /// «Открыть»: это тоже уход с экрана), затем запуск по полному пути.
  /// Ошибку показывает helper — SnackBar'ом, экран остаётся открытым.
  Future<void> _openExternal() async {
    if (_busy) return;
    _busy = true;
    try {
      await _saveIfChanged();
      if (!mounted) return;
      await openExternallyIfListed(
        context,
        ref,
        name: _fileName,
        resolvePath: _resolvePath,
      );
    } finally {
      _busy = false;
    }
  }

  /// Уход с экрана (стрелка «назад», системный «назад»): сперва записать
  /// черновик, если менялся, — затем закрыть. «Отменить» после — Ctrl+Z
  /// в списке (сохранение — одна операция журнала). Повторный вызов,
  /// пока идёт первый, — игнор: поп один.
  Future<void> _exit() async {
    if (_leaving) return;
    _leaving = true;
    try {
      await _saveIfChanged();
    } finally {
      if (mounted) Navigator.of(context).pop();
    }
  }

  /// Пустое или из одних пробелов — null («нет значения»); иначе
  /// тримнутое. Семантика — как приватный _nullIfBlank стора.
  static String? _nullIfBlank(String? value) {
    final trimmed = (value ?? '').trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  // ── Сборка ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Расширение в списке «Внешнее открытие» — кнопка запускает системную
    // программу, а не встроенный просмотрщик (список важнее).
    final externalOpen =
        ref.watch(externalOpenSettingsProvider).isExternal(_fileName);
    // Системный «назад» (Android) — тоже уход с записью: перехватываем
    // и выходим своим путём (стрелка «назад» шапки зовёт _exit сама).
    // canPop: false — пока _exit не завершил сохранение, экран не
    // закрывается; повторные «назад» глушатся _leaving.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _exit();
      },
      child: Scaffold(
        backgroundColor: AppAppearance.background,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Фактическое имя файла — мелко, серым: название —
                      // правка поверх него, файл не переименовывается.
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          _fileName,
                          style: AppAppearance.previewStyle,
                        ),
                      ),
                      const SectionLabel('Название'),
                      TextField(
                        controller: _title,
                        style: const TextStyle(
                          fontSize: AppAppearance.titleFontSize,
                          color: AppAppearance.textPrimary,
                        ),
                        decoration: thinFieldDecoration(),
                      ),
                      const SizedBox(height: 10),
                      const SectionLabel('Описание'),
                      TextField(
                        controller: _desc,
                        minLines: 2,
                        maxLines: 4,
                        style: const TextStyle(
                          fontSize: AppAppearance.titleFontSize,
                          color: AppAppearance.textPrimary,
                        ),
                        decoration: thinFieldDecoration(),
                      ),
                      const SizedBox(height: 10),
                      const SectionLabel('Оценка'),
                      StarRating(
                        value: _rating,
                        size: AppAppearance.starSizePanel,
                        showEmpty: true,
                        onTap: _tapStar,
                      ),
                      const SizedBox(height: 14),
                      _openButton(externalOpen),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Шапка как в домашнем экране: свой ряд 34, назад слева, название.
  Widget _buildHeader() {
    return SizedBox(
      height: 34,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            _iconBtn(
              tooltip: 'Назад',
              icon: Icons.arrow_back,
              onPressed: _exit,
            ),
            const SizedBox(width: 8),
            const Text(
              'Свойства файла',
              style: TextStyle(
                fontSize: AppAppearance.appBarFontSize,
                color: AppAppearance.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// «Открыть» — строка-кнопка на всю ширину, контурная. Расширение в
  /// списке «Внешнее открытие» важнее встроенного просмотрщика: тогда
  /// кнопка запускает системную программу. Иначе вид и значок зависят от
  /// типа файла (решение 11): книга — читалка, картинка — полноэкранный
  /// просмотр, видео и аудио — плеер, PDF — просмотр страниц, остальное —
  /// кнопки нет вовсе.
  Widget _openButton(bool externalOpen) {
    if (externalOpen) {
      return _outlinedAction(
        icon: Icons.open_in_new,
        label: 'Открыть',
        onTap: _openExternal,
      );
    }
    if (_isTextFile) {
      return _outlinedAction(
        icon: Icons.menu_book,
        label: 'Открыть',
        onTap: _openText,
      );
    }
    final icon = switch (_mediaKind) {
      MediaKind.audio => Icons.play_arrow,
      MediaKind.pdf => Icons.picture_as_pdf_outlined,
      MediaKind.image || MediaKind.video => Icons.fullscreen,
      // Файл без превью: kindOf() его не возвращает, ветка для полноты.
      MediaKind.file => null,
      null => null,
    };
    if (icon == null) return const SizedBox.shrink();
    return _outlinedAction(icon: icon, label: 'Открыть', onTap: _openImage);
  }

  bool get _isTextFile =>
      p.extension(_fileName).toLowerCase() == '.txt';

  Widget _outlinedAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 26,
      child: InkWell(
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(
              color: AppAppearance.textSecondary,
              width: 0.5,
            ),
            borderRadius: BorderRadius.circular(3),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: AppAppearance.iconSize,
                color: AppAppearance.textPrimary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: AppAppearance.previewFontSize,
                  color: AppAppearance.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Кнопка шапки — как в домашнем экране: единый размер и плотность.
  Widget _iconBtn({
    required String tooltip,
    required IconData icon,
    VoidCallback? onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: SmallIconButton(
        tooltip: tooltip,
        icon: icon,
        onPressed: onPressed,
      ),
    );
  }
}
