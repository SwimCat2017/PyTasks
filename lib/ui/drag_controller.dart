// ─────────────────────────────────────────────────────────────────────────
// drag_controller.dart — дирижёр перетаскивания v5
//
// Захват: мышь — Listener на строке («нажал и повёл», порог ~10px);
// палец — долгое нажатие (GestureDetector в task_row, только касания).
// Ядро: ростер, перевод «экран → контент», автопрокрутка, связь
// с AppState. Глубина и точки вставки — в drop_planner.dart.
//
// v5: прямоугольники строк снимаются с ЖИВОГО превью КАЖДЫЙ КАДР
// (раньше замораживались в момент взятия — превью сжимало список,
// и прицел уезжал мимо видимых строк).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'appearance.dart';
import 'roster.dart';

class DragController extends ChangeNotifier {
  DragController({
    required this.listKey,
    required this.scrollController,
    required this.viewportRect,
    required this.appStateGetter,
  });

  final GlobalKey listKey;
  final ScrollController scrollController;
  final Rect Function() viewportRect;
  final AppState Function() appStateGetter;

  final Roster _roster = Roster();

  int? _draggedId;
  Offset? _pos;
  Timer? _timer;

  bool get dragging => _draggedId != null;
  int? get draggedId => _draggedId;

  // ── Мышь: «нажал и повёл» ───────────────────────────────────────────────

  static const double _mouseSlop = 10;
  Offset? _mouseDown;
  UiTask? _mouseTask;

  void pointerDown(Offset pos, UiTask task) {
    _mouseDown = pos;
    _mouseTask = task;
  }

  void pointerMove(Offset pos) {
    final down = _mouseDown;
    final task = _mouseTask;
    if (down == null || task == null) return;

    if (!dragging) {
      if ((pos - down).distance < _mouseSlop) return; // дрожание
      start(pos, task);
    }
    if (dragging) update(pos);
  }

  void pointerUp() {
    if (dragging) end();
    _mouseDown = null;
    _mouseTask = null;
  }

  void pointerCancel() {
    if (dragging) cancel();
    _mouseDown = null;
    _mouseTask = null;
  }

  // ── Сессия драга ────────────────────────────────────────────────────────

  void start(Offset globalPos, UiTask task) {
    if (dragging) {
      // Прошлый драг завис — прибираем силой и начинаем новый.
      _stopAutoScroll();
      appStateGetter().cancelDrag();
      _draggedId = null;
    }

    final appState = appStateGetter();
    final index = appState.state.rows.indexWhere(
      (r) => r.note.id == task.note.id,
    );
    if (index < 0) return;

    _draggedId = task.note.id;
    _pos = globalPos;

    appState.startDrag(index, globalPos.dx); // реальный X взятия
    _startAutoScroll();
    notifyListeners();
  }

  void update(Offset globalPos) {
    if (_draggedId == null) return;
    _pos = globalPos;
    appStateGetter().updateDrag(
      _toContentDy(globalPos.dy),
      globalPos.dx,
      _rectsContent(), // живые прямоугольники превью
    );
    notifyListeners();
  }

  Future<void> end() async {
    if (_draggedId == null) return;
    _stopAutoScroll();
    _draggedId = null;
    _pos = null;
    await appStateGetter().commitDrag();
    notifyListeners();
  }

  void cancel() {
    if (_draggedId == null) return;
    _stopAutoScroll();
    _draggedId = null;
    _pos = null;
    appStateGetter().cancelDrag();
    notifyListeners();
  }

  @override
  void dispose() {
    _stopAutoScroll();
    super.dispose();
  }

  // ── Координаты ──────────────────────────────────────────────────────────

  double _toContentDy(double globalDy) {
    final viewport = viewportRect();
    if (viewport == Rect.zero) return globalDy;
    return (globalDy - viewport.top) + scrollController.offset;
  }

  /// Прямоугольники строк ТЕКУЩЕГО превью в контентных координатах.
  /// Порядок и длина совпадают с plan.rows (ростер пропускает только
  /// скрытые строки — в превью их нет).
  List<Rect> _rectsContent() {
    final ctx = listKey.currentContext;
    if (ctx == null) return const [];
    _roster.refresh(ctx);
    final viewport = viewportRect();
    if (viewport == Rect.zero) return const [];
    return [
      for (final e in _roster.entries)
        if (e.rect != null)
          Rect.fromLTWH(
            e.rect!.left,
            (e.rect!.top - viewport.top) + scrollController.offset,
            e.rect!.width,
            e.rect!.height,
          ),
    ];
  }

  // ── Автопрокрутка ───────────────────────────────────────────────────────

  void _startAutoScroll() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      _autoScrollTick();
    });
  }

  void _stopAutoScroll() {
    _timer?.cancel();
    _timer = null;
  }

  void _autoScrollTick() {
    final pos = _pos;
    if (pos == null || _draggedId == null) return;
    if (!scrollController.hasClients) return;
    final viewport = viewportRect();
    if (viewport == Rect.zero) return;

    final edge = AppAppearance.autoScrollEdge;
    double? speed;
    if (pos.dy < viewport.top + edge) {
      final t = ((viewport.top + edge) - pos.dy) / edge;
      speed = -AppAppearance.autoScrollMaxSpeed * t.clamp(0.0, 1.0);
    } else if (pos.dy > viewport.bottom - edge) {
      final t = (pos.dy - (viewport.bottom - edge)) / edge;
      speed = AppAppearance.autoScrollMaxSpeed * t.clamp(0.0, 1.0);
    }
    if (speed == null) return;

    scrollController.position.jumpTo(
      (scrollController.offset + speed).clamp(
        0.0,
        scrollController.position.maxScrollExtent,
      ),
    );
    appStateGetter().updateDrag(_toContentDy(pos.dy), pos.dx, _rectsContent());
    notifyListeners();
  }
}
