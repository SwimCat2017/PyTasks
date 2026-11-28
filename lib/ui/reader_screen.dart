// ─────────────────────────────────────────────────────────────────────────
// reader_screen.dart — Читалка txt-книг из внешней папки
//
// ПРОКРУТКА через кеш абзацев. Текст разбит на абзацы (по пустым строкам;
// слишком длинные режутся по \n). Каждый абзац — свой TextPainter, layout
// считается ОДИН РАЗ. Прокрутка = canvas.translate. Абзацы на краях кеша
// пересобираются по одному (это быстро, без подвисаний).
//
// ПОЗИЦИЯ — символ начала верхней видимой строки. Сохраняется при паузе,
// выходе, остановке инерции, листании и слайдере. Без журнала отмены.
//
// НАСТРОЙКИ (readerSettingsProvider): шрифт, бионика, фон, яркость,
// ориентация экрана (фиксируется на время чтения, Android), пустой зазор
// между абзацами. При открытой панели тапы по бокам листают на видимую
// над панелью часть: скрытое панелью не считаем прочитанным
// (согласовано 2026-11-27).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart'
    show DeviceOrientation, SystemChrome, SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/external/files_state_store.dart';
import '../core/reader/reader_geometry.dart' show readerPageStep;
import '../core/reader/reader_settings.dart'
    show ReaderOrientation, ReaderSettings;
import '../state/reader_settings.dart' show readerSettingsProvider;
import 'appearance.dart';
import 'book_settings_body.dart';
import 'common_controls.dart';

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({
    super.key,
    required this.fileKey,
    required this.fileName,
    required this.readText,
    required this.fileFingerprint,
    required this.store,
  });

  final String fileKey;
  final String fileName;
  final Future<String?> Function(String fileKey) readText;

  /// Отпечаток файла (FileFingerprint.key) — ИДЕНТИЧНОСТЬ строки в
  /// files_states: по нему находятся позиция чтения и оценка, даже если
  /// файл переехал или переименован. null — файл не читается (тогда и
  /// текст читать нечем). Читает голова файла через шлюз (замыкание).
  final Future<String?> Function() fileFingerprint;

  final FilesStateStore store;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  String? _text;
  String? _error;
  // _prefs больше нет: размер шрифта, бионика и её сила, ориентация и
  // зазор абзацев — в readerSettingsProvider (см. _textStyle/_spans/
  // _boldPrefixLen/_applyOrientation/_blockHeight).
  int _rating = 0;
  String? _title;
  bool _panelShown = false;

  /// Высота нижней панели (px): шаг листания при открытой панели — только
  /// видимая над ней часть (скрытое панелью считаем непрочитанным).
  /// 0 — панель не показана или ещё не измерена.
  double _panelHeight = 0;
  final GlobalKey _panelKey = GlobalKey();

  /// Пустой зазор между абзацами из ReaderSettings.paragraphSpacing.
  /// Держим полем: кеш абзацев пересчитывается и вне build.
  double _paragraphGap = AppAppearance.readerParagraphSpacingDefault;

  double _textWidth = 0;
  double _textHeight = 0;
  double _viewWidth = 0;
  TextScaler _textScaler = TextScaler.noScaling;

  // Кеш абзацев
  List<({int start, int end})> _paragraphs = const [];
  final List<TextPainter> _cachedPainters = [];
  int _cachedFirstIdx = 0;
  int _cachedLastIdx = 0;
  double _cacheHeight = 0;
  double _scrollOffset = 0;

  int _pendingPosition = 0;
  bool _initialized = false;

  /// Отпечаток открытого файла — его идентичность в files_states. Позицию
  /// пишем по нему: файл переехал между открытием и листанием — строка
  /// найдётся по отпечатку, а не по устаревшему ключу.
  String? _fileFingerprint;

  late final Ticker _inertia;
  double _inertiaVelocity = 0;

  static const int _maxParagraphChunk = 4000;
  static const double _cacheTargetScreens = 3.0;
  static const double _cacheTrimScreens = 6.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _inertia = createTicker(_onInertia);
    // Ориентацию фиксируем сразу по текущему состоянию (дефолт — портрет),
    // чтобы не мигнуть чужой ориентацией. После load() применится
    // сохранённая: см. _load и слушатель настроек.
    _applyOrientation(ref.read(readerSettingsProvider).orientation);
    // Edge-to-edge теперь включается ГЛОБАЛЬНО в main() (до runApp).
    // Здесь повторно не зовём — иначе получим гонку состояний при
    // переключении экранов.
    // Пересборка painters при смене настроек, влияющих на текст:
    // размер шрифта (высота строки), флаг бионики, сила бионики, пустой
    // зазор между абзацами. Без этого изменения из диалога не видны до
    // переоткрытия книги (согласовано 2026-11-18/2026-11-27). Цвет фона
    // и яркость пересобираются и без нас — через ref.watch в build
    // (Scaffold + ColoredBox).
    ref.listenManual<ReaderSettings>(
      readerSettingsProvider,
      (prev, next) {
        if (prev == null) return;
        // Ориентация — сразу: фиксация экрана не зависит от кеша.
        if (prev.orientation != next.orientation) {
          _applyOrientation(next.orientation);
        }
        final textChanged = prev.fontSize != next.fontSize ||
            prev.bionicEnabled != next.bionicEnabled ||
            prev.bionicFactor != next.bionicFactor ||
            prev.paragraphSpacing != next.paragraphSpacing;
        if (!textChanged) return;
        _paragraphGap = next.paragraphSpacing;
        if (!_initialized) return;
        _rebuildAllPainters();
        setState(() {});
      },
    );
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _inertia
      ..stop()
      ..dispose();
    // Ориентация была зафиксирована на время чтения — возвращаем свободную
    // (как media_video_screen при выходе из полного экрана). На Windows
    // вызов no-op, поэтому проверяем платформу.
    _releaseOrientation();
    _savePosition(); // ПОКА painter'ы живы — позиция вычисляется корректно
    for (final p in _cachedPainters) {
      p.dispose();
    }
    _cachedPainters.clear();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _savePosition();
    }
  }

  Future<void> _load() async {
    try {
      // Настройки читалки — из БД (settings). Зовём ДО чтения текста:
      // если что-то упадёт в readText, фон и яркость уже будут
      // актуальными (диалог настроек работает).
      await ref.read(readerSettingsProvider.notifier).load();
      if (!mounted) return;
      // Ориентация и зазор абзацев — из загруженных настроек. Ставим здесь,
      // а не только в слушателе: если в базе дефолт, state не меняется и
      // слушатель не сработает.
      final loaded = ref.read(readerSettingsProvider);
      _paragraphGap = loaded.paragraphSpacing;
      _applyOrientation(loaded.orientation);
      // Отпечаток — первым: он дешёвый (голова файла) и задаёт, ЧЬЯ это
      // строка в files_states. Текст читается только если файл живой.
      final fingerprint = await widget.fileFingerprint();
      final text = fingerprint == null
          ? null
          : await widget.readText(widget.fileKey);
      if (text == null) {
        if (!mounted) return;
        setState(() => _error = 'файл не читается');
        return;
      }
      if (text.isEmpty) {
        if (!mounted) return;
        setState(() => _error = 'файл пуст');
        return;
      }
      final row = await widget.store.openFile(
        fileKey: widget.fileKey,
        fileHash: fingerprint!,
      );
      _fileFingerprint = fingerprint;
      final reading = fileReadingOf(row);
      var pos = reading.pos;
      if (pos < 0) pos = 0;
      if (pos > text.length) pos = text.length;
      if (!mounted) return;
      setState(() {
        _text = text;
        _paragraphs = _splitIntoParagraphs(text);
        _pendingPosition = pos;
        _rating = row.rating;
        _title = row.title;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Не удалось открыть файл:\n$e');
    }
  }

  /// Зафиксировать ориентацию экрана на время чтения (Android). Windows
  /// окно не поворачивается — там вызов no-op, поэтому проверяем платформу.
  /// Выбор пользователя — ReaderSettings.orientation.
  void _applyOrientation(ReaderOrientation orientation) {
    if (!Platform.isAndroid) return;
    final preferred = switch (orientation) {
      ReaderOrientation.portrait => const <DeviceOrientation>[
          DeviceOrientation.portraitUp,
        ],
      ReaderOrientation.landscape => const <DeviceOrientation>[
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ],
    };
    unawaited(SystemChrome.setPreferredOrientations(preferred));
  }

  /// Снять фиксацию: после выхода из читалки ориентация снова свободная
  /// (как в media_video_screen при выходе из полного экрана).
  void _releaseOrientation() {
    if (!Platform.isAndroid) return;
    unawaited(
      SystemChrome.setPreferredOrientations(const <DeviceOrientation>[]),
    );
  }

  static List<({int start, int end})> _splitIntoParagraphs(String text) {
    final raw = <({int start, int end})>[];
    final regExp = RegExp(r'\n\s*\n+');
    var lastEnd = 0;
    for (final m in regExp.allMatches(text)) {
      if (m.start > lastEnd) {
        raw.add((start: lastEnd, end: m.start));
      }
      lastEnd = m.end;
    }
    if (lastEnd < text.length) {
      raw.add((start: lastEnd, end: text.length));
    }
    if (raw.isEmpty) raw.add((start: 0, end: text.length));

    final out = <({int start, int end})>[];
    for (final p in raw) {
      if (p.end - p.start <= _maxParagraphChunk) {
        out.add(p);
        continue;
      }
      var pos = p.start;
      while (pos < p.end) {
        var next = math.min(pos + _maxParagraphChunk, p.end);
        if (next < p.end) {
          final searchFrom = math.max(pos + _maxParagraphChunk - 500, pos);
          final nl = text.indexOf('\n', searchFrom);
          if (nl != -1 && nl < next) next = nl + 1;
        }
        out.add((start: pos, end: next));
        pos = next;
      }
    }
    return out;
  }

  TextStyle get _textStyle => TextStyle(
        fontSize: ref.read(readerSettingsProvider).fontSize,
        height: AppAppearance.readerLineHeight,
        fontFamily: AppAppearance.readerFontFamily,
        color: AppAppearance.textPrimary,
      );

  StrutStyle get _strutStyle => StrutStyle(
        fontFamily: AppAppearance.readerFontFamily,
        fontSize: ref.read(readerSettingsProvider).fontSize,
        height: AppAppearance.readerLineHeight,
        forceStrutHeight: true,
      );

  TextSpan _spans(String s) {
    final style = _textStyle;
    // Главный рубильник бионики — из новых настроек читалки
    // (reader.bionicEnabled). Старый prefs.bionic в UI читалки больше
    // не смотрим: prefs.bionic подставляется в reader.bionicEnabled
    // при первом открытии, если строки в settings ещё нет (см. _load).
    final settings = ref.read(readerSettingsProvider);
    if (!settings.bionicEnabled) return TextSpan(text: s, style: style);
    final boldStyle = style.copyWith(fontWeight: FontWeight.w700);
    final children = <TextSpan>[];
    final n = s.length;
    var i = 0;
    while (i < n) {
      final isSpace = _isSpace(s.codeUnitAt(i));
      var j = i + 1;
      while (j < n && _isSpace(s.codeUnitAt(j)) == isSpace) {
        j++;
      }
      final piece = s.substring(i, j);
      if (isSpace) {
        children.add(TextSpan(text: piece, style: style));
      } else {
        final k = _boldPrefixLen(piece.length);
        children.add(TextSpan(text: piece.substring(0, k), style: boldStyle));
        if (k < piece.length) {
          children.add(TextSpan(text: piece.substring(k), style: style));
        }
      }
      i = j;
    }
    if (children.isEmpty) return TextSpan(text: s, style: style);
    return TextSpan(children: children, style: style);
  }

  static bool _isSpace(int cu) =>
      cu == 0x20 || cu == 0x0A || cu == 0x0D || cu == 0x09;

  int _boldPrefixLen(int len) {
    // Сила — из настроек читалки (reader.bionicFactor, 0..90, шаг 5).
    // Поведение n<1 → 1 сохранено: при 0 первый символ всё равно
    // жирный (согласовано 2026-11-18: ползунок бионику не отключает,
    // это делает галочка bionicEnabled — она проверена в _spans).
    final settings = ref.read(readerSettingsProvider);
    final factor = settings.bionicFactor / 100.0;
    final n = (len * factor).ceil();
    if (n < 1) return 1;
    return n >= len ? len : n;
  }

  TextPainter _buildPainter(int idx) {
    final range = _paragraphs[idx];
    final s = _text!.substring(range.start, range.end);
    return TextPainter(
      text: _spans(s),
      textDirection: TextDirection.ltr,
      strutStyle: _strutStyle,
      textScaler: _textScaler,
    )..layout(maxWidth: _textWidth);
  }

  /// Высота абзаца вместе с пустым зазором после него: зазор входит и в
  /// кеш высот, и в позицию, и в листание — иначе абзацы «наезжают».
  double _blockHeight(TextPainter p) => p.height + _paragraphGap;

  /// Пересобирает кеш вокруг сохранённой (или pending) позиции.
  void _rebuildAllPainters() {
    if (_text == null || _textWidth <= 0 || _paragraphs.isEmpty) return;
    final savedPos = _initialized ? _pos : _pendingPosition;

    for (final p in _cachedPainters) {
      p.dispose();
    }
    _cachedPainters.clear();
    _cacheHeight = 0;

    var idx = 0;
    for (var i = 0; i < _paragraphs.length; i++) {
      if (_paragraphs[i].end > savedPos) {
        idx = i;
        break;
      }
      if (i == _paragraphs.length - 1) idx = i;
    }
    _cachedFirstIdx = idx;
    _cachedLastIdx = idx;
    final p = _buildPainter(idx);
    _cachedPainters.add(p);
    _cacheHeight = _blockHeight(p);

    final local = (savedPos - _paragraphs[idx].start)
        .clamp(0, _paragraphs[idx].end - _paragraphs[idx].start);
    final caret =
        p.getOffsetForCaret(TextPosition(offset: local), Rect.zero);
    _scrollOffset = caret.dy;

    _ensureCacheAdequate();
    _initialized = true;
  }

  void _ensureCacheAdequate() {
    if (_textHeight <= 0) return;
    while (_scrollOffset < 0 && _cachedFirstIdx > 0) {
      final prev = _buildPainter(_cachedFirstIdx - 1);
      _cachedPainters.insert(0, prev);
      _cachedFirstIdx--;
      _cacheHeight += _blockHeight(prev);
      _scrollOffset += _blockHeight(prev);
    }
    while (_cachedLastIdx < _paragraphs.length - 1 &&
        (_scrollOffset + _textHeight > _cacheHeight ||
            _cacheHeight < _cacheTargetScreens * _textHeight)) {
      final next = _buildPainter(_cachedLastIdx + 1);
      _cachedPainters.add(next);
      _cachedLastIdx++;
      _cacheHeight += _blockHeight(next);
    }
    final maxOffset = math.max(0.0, _cacheHeight - _textHeight);
    if (_scrollOffset > maxOffset) _scrollOffset = maxOffset;
    if (_scrollOffset < 0) _scrollOffset = 0;
  }

  void _trimCache() {
    while (_cachedPainters.length > 1) {
      final h = _blockHeight(_cachedPainters.first);
      if (_scrollOffset - h >= _cacheTrimScreens * _textHeight) {
        final removed = _cachedPainters.removeAt(0);
        _cacheHeight -= h;
        _scrollOffset -= h;
        _cachedFirstIdx++;
        removed.dispose();
      } else {
        break;
      }
    }
    while (_cachedPainters.length > 1) {
      final h = _blockHeight(_cachedPainters.last);
      final tailArea = _cacheHeight - _scrollOffset - _textHeight;
      if (tailArea - h >= _cacheTrimScreens * _textHeight) {
        final removed = _cachedPainters.removeLast();
        _cacheHeight -= h;
        _cachedLastIdx--;
        removed.dispose();
      } else {
        break;
      }
    }
  }

  int get _pos {
    if (!_initialized || _cachedPainters.isEmpty) return _pendingPosition;
    var y = 0.0;
    for (var i = 0; i < _cachedPainters.length; i++) {
      final p = _cachedPainters[i];
      final block = _blockHeight(p);
      if (y + block > _scrollOffset) {
        // Верх экрана в зазоре после абзаца — абзац прочитан, отдаём его
        // конец (clamp ниже ограничит localY высотой абзаца).
        final localY = (_scrollOffset - y).clamp(0.0, p.height - 1);
        final charInPara =
            p.getPositionForOffset(Offset(0, localY + 1)).offset;
        final range = _paragraphs[_cachedFirstIdx + i];
        return (range.start + charInPara).clamp(range.start, range.end);
      }
      y += block;
    }
    final lastIdx = _cachedFirstIdx + _cachedPainters.length - 1;
    return _paragraphs[lastIdx].end;
  }

  void _scrollBy(double delta) {
    if (!_initialized || _cachedPainters.isEmpty) return;
    var newOffset = _scrollOffset + delta;

    while (newOffset < 0 && _cachedFirstIdx > 0) {
      final prev = _buildPainter(_cachedFirstIdx - 1);
      _cachedPainters.insert(0, prev);
      _cachedFirstIdx--;
      _cacheHeight += _blockHeight(prev);
      newOffset += _blockHeight(prev);
    }
    while (newOffset + _textHeight > _cacheHeight &&
        _cachedLastIdx < _paragraphs.length - 1) {
      final next = _buildPainter(_cachedLastIdx + 1);
      _cachedPainters.add(next);
      _cachedLastIdx++;
      _cacheHeight += _blockHeight(next);
    }

    final maxOffset = math.max(0.0, _cacheHeight - _textHeight);
    if (newOffset < 0) newOffset = 0;
    if (newOffset > maxOffset) newOffset = maxOffset;

    _scrollOffset = newOffset;
    _trimCache();
    setState(() {});
  }

  void _onInertia(Duration elapsed) {
    _scrollBy(_inertiaVelocity);
    _inertiaVelocity *= 0.92;
    if (_inertiaVelocity.abs() < 0.5) {
      _inertia.stop();
      _savePosition();
    }
  }

  void _onDragStart(DragStartDetails d) => _inertia.stop();

  void _onDragUpdate(DragUpdateDetails d) => _scrollBy(-d.delta.dy);

  void _onDragEnd(DragEndDetails d) {
    final vps = d.velocity.pixelsPerSecond.dy;
    if (vps.abs() < 100) {
      _savePosition();
      return;
    }
    _inertiaVelocity = -vps / 60.0;
    _inertia.stop();
    unawaited(_inertia.start());
  }

  /// Шаг страницы по тапу. Панель не показана — весь экран; показана —
  /// только видимая над панелью часть (скрытое панелью не считается
  /// прочитанным, согласовано 2026-11-27).
  double get _pageStep => readerPageStep(
        textHeight: _textHeight,
        panelHeight: _panelShown ? _panelHeight : 0,
        bottomPadding: AppAppearance.readerPaddingV,
      );

  void _pageForward() {
    _inertia.stop();
    _scrollBy(_pageStep);
    _savePosition();
  }

  void _pageBack() {
    _inertia.stop();
    _scrollBy(-_pageStep);
    _savePosition();
  }

  /// Измерить высоту показанной панели (RenderBox). Вызывается после
  /// кадра: сразу после setState размеров ещё нет. Меняет state только
  /// при реальном изменении высоты.
  void _measurePanel() {
    final box = _panelKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final h = box.size.height;
    if (h == _panelHeight) return;
    setState(() => _panelHeight = h);
  }

  void _jumpTo(double v) {
    _inertia.stop();
    final text = _text;
    if (text == null || text.isEmpty || _paragraphs.isEmpty) return;
    var np = (v * text.length).round();
    np = np.clamp(0, text.length);
    if (np == _pos) return;

    for (final p in _cachedPainters) {
      p.dispose();
    }
    _cachedPainters.clear();
    _cacheHeight = 0;

    var idx = 0;
    for (var i = 0; i < _paragraphs.length; i++) {
      if (_paragraphs[i].end > np) {
        idx = i;
        break;
      }
      if (i == _paragraphs.length - 1) idx = i;
    }
    _cachedFirstIdx = idx;
    _cachedLastIdx = idx;
    final p = _buildPainter(idx);
    _cachedPainters.add(p);
    _cacheHeight = _blockHeight(p);

    final local = (np - _paragraphs[idx].start)
        .clamp(0, _paragraphs[idx].end - _paragraphs[idx].start);
    final caret =
        p.getOffsetForCaret(TextPosition(offset: local), Rect.zero);
    _scrollOffset = caret.dy;

    _ensureCacheAdequate();
    setState(() {});
    _savePosition();
  }

  void _savePosition() {
    final text = _text;
    if (text == null || !_initialized) return;
    unawaited(
      widget.store
          .savePosition(
            widget.fileKey,
            position: _pos,
            totalChars: text.length,
            fileFingerprint: _fileFingerprint,
          )
          .catchError((_) {}),
    );
  }

  Future<void> _setRating(int stars) async {
    final value = stars == _rating ? 0 : stars;
    await widget.store.setRating(widget.fileKey, value);
    if (!mounted) return;
    setState(() => _rating = value);
  }

  Future<void> _renameDialog() async {
    final entered = await showDialog<String>(
      context: context,
      builder: (ctx) => _RenameDialog(initial: _title ?? _displayName),
    );
    if (entered == null) return;
    await widget.store.setTitle(widget.fileKey, entered);
    if (!mounted) return;
    final t = entered.trim();
    setState(() => _title = t.isEmpty ? null : t);
  }

  /// Открыть диалог настроек читалки. Значения читаются из провайдера
  /// (ref.watch в _buildPanel — но здесь снимок через read, чтобы не
  /// подписываться второй раз). Диалог сам пишет через notifier.
  /// Согласовано 2026-11-18: центрированный AlertDialog, как
  /// _RenameDialog.
  Future<void> _openSettingsDialog() async {
    await showDialog<void>(
      context: context,
      // Диалог не затеняет читалку: пользователь настраивает яркость/
      // фон «на глаз» — ему нужен живой предпросмотр (согласовано
      // 2026-11-18). Прозрачный барьер сохраняет закрытие по тапу
      // вне диалога и оставляет читалку видимой.
      barrierColor: AppAppearance.readerSettingsBarrier,
      builder: (ctx) => const _ReaderSettingsDialog(),
    );
  }

  String get _displayName {
    final t = _title;
    if (t != null && t.isNotEmpty) return t;
    final n = widget.fileName;
    return n.toLowerCase().endsWith('.txt')
        ? n.substring(0, n.length - 4)
        : n;
  }

  @override
  Widget build(BuildContext context) {
    // Подписка на настройки: смена цвета/яркости из диалога сразу
    // перерисовывает экран. ref.watch — не ref.read: нужна реакция.
    final settings = ref.watch(readerSettingsProvider);
    // AnnotatedRegion<SystemUiOverlayStyle>: задаёт цвет системных
    // панелей (статус-бар, навигация) и цвет иконок в них. Мы делаем
    // их прозрачными (statusBarColor: transparent,
    // systemNavigationBarColor: transparent) — тогда «под» ними виден
    // Scaffold.backgroundColor (цвет книги). Иконки — тёмные
    // (Brightness.dark): все пресеты фона светлые, тёмные иконки
    // читаются. Если появятся тёмные фоны — поменяем на условный
    // расчёт по яркости.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0x00000000),
        systemNavigationBarColor: Color(0x00000000),
        statusBarIconBrightness: Brightness.dark, // тёмные иконки
        statusBarBrightness: Brightness.light, // iOS: светлый фон
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarDividerColor: Color(0x00000000),
        systemStatusBarContrastEnforced: false,
        systemNavigationBarContrastEnforced: false,
      ),
      // ColoredBox — гарантия: даже если Scaffold/MaterialPageRoute
      // накладывают свой фон (белый) в зонах системных панелей, этот
      // слой закрасит их цветом книги. Сам Scaffold делаем прозрачным,
      // чтобы не дублировать цвет.
      //
      // Stack поверх фона книги: оверлей яркости (dim) теперь лежит
      // ПОД содержимым SafeArea — значит, фон за пределами SafeArea
      // (статус-бар, навигация, вырезы) затемняется точно так же, как
      // и «бумага» внутри. Панель, полоска прогресса и текст остаются
      // ПОВЕРХ dim — они не потемнеют (как и раньше).
      child: ColoredBox(
        color: settings.backgroundAsColor,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Оверлей яркости: чёрный полупрозрачный слой ПОВЕРХ фона
            // книги, но ПОД Scaffold (и, значит, под текстом, панелью
            // и полоской прогресса). IgnorePointer — тап/драг проходят
            // насквозь, как и раньше.
            if (settings.dimOpacity > 0)
              Positioned.fill(
                child: IgnorePointer(
                  child: ColoredBox(
                    color: Color.fromRGBO(0, 0, 0, settings.dimOpacity),
                  ),
                ),
              ),
            Scaffold(
              backgroundColor: const Color(0x00000000),
              // extendBody + extendBodyBehindAppBar: тело растягивается
              // под панели, если они есть (на будущее).
              extendBody: true,
              extendBodyBehindAppBar: true,
              body: SafeArea(child: _buildBody()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    final err = _error;
    if (err != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            err,
            style: const TextStyle(
              fontSize: AppAppearance.titleFontSize,
              color: AppAppearance.textPrimary,
            ),
          ),
        ),
      );
    }
    final text = _text;
    if (text == null) return const SizedBox.expand();

    return LayoutBuilder(
      builder: (context, constraints) {
        _viewWidth = constraints.maxWidth;
        _textScaler = MediaQuery.textScalerOf(context);
        final w = constraints.maxWidth - AppAppearance.readerPaddingH * 2;
        final h = constraints.maxHeight - AppAppearance.readerPaddingV * 2;

        if (w != _textWidth || h != _textHeight) {
          _textWidth = w;
          _textHeight = h;
          if (_initialized) _rebuildAllPainters();
        }
        if (!_initialized && _textWidth > 0) {
          _rebuildAllPainters();
        }

        // Высоту показанной панели меряем после кадра — от неё зависит
        // шаг листания (скрытое панелью не считаем прочитанным).
        if (_panelShown) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _measurePanel();
          });
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: _onTapUp,
          onVerticalDragStart: _onDragStart,
          onVerticalDragUpdate: _onDragUpdate,
          onVerticalDragEnd: _onDragEnd,
          onHorizontalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) > 300) {
              Navigator.of(context).maybePop();
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppAppearance.readerPaddingH,
                  vertical: AppAppearance.readerPaddingV,
                ),
                child: ClipRect(
                  child: CustomPaint(
                    painter: _cachedPainters.isEmpty
                        ? null
                        : _ReaderPainter(
                            _cachedPainters,
                            _scrollOffset,
                            _paragraphGap,
                          ),
                    size: Size(_textWidth, _textHeight),
                  ),
                ),
              ),
              // Оверлей яркости ПЕРЕНЕСЁН в build() (поверх ColoredBox с
              // цветом книги, но под Scaffold): так он затемняет и зону
              // за пределами SafeArea — фон не «выпадает» из яркости
              // книги. Панель и полоска прогресса по-прежнему ПОВЕРХ dim
              // и не темнеют.
              // Полоска прогресса чтения — только в обычном режиме (когда
              // панель не показана: у панели есть свой слайдер с %).
              // Информационная: IgnorePointer пропускает тапы/драги,
              // чтобы не мешать листанию в нижней трети.
              if (!_panelShown) _buildProgressBar(),
              if (_panelShown) Positioned.fill(child: _buildPanel()),
            ],
          ),
        );
      },
    );
  }

  void _onTapUp(TapUpDetails d) {
    final w = _viewWidth;
    if (w <= 0) return;
    final x = d.localPosition.dx;
    // Бока листают и при открытой панели: шаг при этом — видимая над
    // панелью часть (см. _pageStep). Скрытое панелью не прочитано.
    if (x < w / 3) {
      _pageBack();
      return;
    }
    if (x > w * 2 / 3) {
      _pageForward();
      return;
    }
    // Средняя треть — панель: включить/выключить (согласовано 2026-11-27).
    setState(() {
      _panelShown = !_panelShown;
      if (!_panelShown) _panelHeight = 0;
    });
  }

  /// Тонкая чёрная полоска прогресса внизу экрана. Ширина — доля
  /// прочитанного (_pos / totalChars). Без цифр, без реакции на тапы
  /// (IgnorePointer) — чисто информационная.
  ///
  /// Показывается только в обычном режиме (!_panelShown): у панели
  /// есть свой слайдер с процентами — полоска была бы дублем и мешала
  /// бы кнопкам панели.
  Widget _buildProgressBar() {
    final text = _text;
    if (text == null || text.isEmpty) return const SizedBox.shrink();
    final frac = (_pos / text.length).clamp(0.0, 1.0);
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: IgnorePointer(
        child: SizedBox(
          height: AppAppearance.readerProgressBarHeight,
          child: Stack(
            children: [
              // Дорожка — светлая полоса во всю ширину (видно «конец книги»).
              Positioned.fill(
                child: ColoredBox(
                  color: AppAppearance.readerProgressBarTrack,
                ),
              ),
              // Закрашенная часть — чёрная, ширина = доля прочитанного.
              // FractionallySizedBox даёт плавную ширину без LayoutBuilder.
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: frac,
                  child: ColoredBox(
                    color: AppAppearance.readerProgressBarFill,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPanel() {
    final text = _text!;
    final total = text.length;
    final overlay = AppAppearance.readerOverlayColor;
    final white = AppAppearance.readerOverlayText;
    final dim = AppAppearance.readerOverlayTextDim;
    final frac = total > 0 ? _pos / total : 0.0;
    final percent = total > 0 ? _pos / total : 0.0;

    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          child: GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: overlay,
                borderRadius: const BorderRadius.only(
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: Icon(Icons.arrow_back, size: 24, color: white),
            ),
          ),
        ),
        // Шестерёнка настроек — правый верхний угол панели. Видна только
        // когда панель показана (согласовано 2026-11-18): при чтении
        // ничего не отвлекает. Форма — зеркальная кнопке «назад» (тот же
        // фон, закруглён снизу-слева).
        Positioned(
          top: 0,
          right: 0,
          child: GestureDetector(
            onTap: _openSettingsDialog,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: overlay,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                ),
              ),
              child: Icon(
                Icons.settings,
                size: AppAppearance.readerSettingsIconSize,
                color: white,
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            // Ключ — чтобы измерить высоту панели (шаг листания при
            // открытой панели). См. _measurePanel.
            key: _panelKey,
            color: overlay,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: _renameDialog,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            _displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppAppearance.titleFontSize,
                              color: white,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StarRating(
                      value: _rating,
                      size: AppAppearance.starSizePanel,
                      showEmpty: true,
                      filledColor: white,
                      emptyColor: dim,
                      onTap: _setRating,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 36,
                        child: Slider(
                          value: frac.clamp(0.0, 1.0),
                          activeColor: white,
                          inactiveColor: dim,
                          onChanged: total > 0 ? _jumpTo : null,
                          onChangeEnd: (_) => _savePosition(),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 52,
                      child: Text(
                        '${(percent * 100).toStringAsFixed(1)}%',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: AppAppearance.titleFontSize,
                          color: white,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ReaderPainter extends CustomPainter {
  final List<TextPainter> painters;
  final double scrollOffset;

  /// Пустой зазор между абзацами (ReaderSettings.paragraphSpacing).
  final double paragraphGap;

  _ReaderPainter(this.painters, this.scrollOffset, this.paragraphGap);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(0, -scrollOffset);
    var y = 0.0;
    for (final p in painters) {
      p.paint(canvas, Offset(0, y));
      y += p.height + paragraphGap;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ReaderPainter old) {
    if (old.scrollOffset != scrollOffset) return true;
    if (old.paragraphGap != paragraphGap) return true;
    if (old.painters.length != painters.length) return true;
    for (var i = 0; i < painters.length; i++) {
      if (!identical(old.painters[i], painters[i])) return true;
    }
    return false;
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});

  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_controller.text);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppAppearance.background,
      title: const Text(
        'Название книги',
        style: TextStyle(
          fontSize: AppAppearance.appBarFontSize,
          color: AppAppearance.textPrimary,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        style: const TextStyle(fontSize: AppAppearance.titleFontSize),
        decoration: thinFieldDecoration(),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        DialogButton(
          label: 'Отмена',
          onTap: () => Navigator.of(context).pop(null),
        ),
        DialogButton(
          label: 'Сохранить',
          emphasized: true,
          onTap: _submit,
        ),
      ],
    );
  }
}

/// Диалог настроек читалки: цвет фона (5 свотчей в ряд) и яркость
/// (ползунок 5..100%). Согласовано 2026-11-18:
///   • шестерёнка живёт ТОЛЬКО в панели (см. _buildPanel);
///   • цвета — пресеты AppAppearance.readerBackgroundPresets;
///   • яркость действует только на текст книги (оверлей в _buildBody).
///
/// Диалог подписан на readerSettingsProvider через Consumer: изменение
/// ползунка сразу перерисовывает и превью-свотч, и сам ползунок,
/// и (за счёт ref.watch в ReaderScreen.build) фон читалки за диалогом.
/// Кнопки «Отмена» нет — изменения применяются мгновенно (как у
/// CanvasBackgroundPicker в markdraw, dismissOnTap = true), «Готово»
/// просто закрывает. Это осознанное решение: подбирать яркость «на
/// глаз» удобнее с живым предпросмотром.
class _ReaderSettingsDialog extends ConsumerWidget {
  const _ReaderSettingsDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlertDialog(
      backgroundColor: AppAppearance.background,
      title: const Text(
        'Настройки чтения',
        style: TextStyle(
          fontSize: AppAppearance.appBarFontSize,
          color: AppAppearance.textPrimary,
        ),
      ),
      // Content — тот же виджет, что в «Настройки → Вид». Единый вид и
      // единые отступы (согласовано 2026-11-18). Своих отступов диалог
      // не задаёт: все они — в BookSettingsBody. SingleChildScrollView —
      // чтобы на невысоком окне весь список оставался доступным (иначе
      // AlertDialog обрезает и прячет нижние строки — свотчи цвета).
      content: const SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: BookSettingsBody(),
        ),
      ),
      actions: [
        DialogButton(
          label: 'Готово',
          emphasized: true,
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

