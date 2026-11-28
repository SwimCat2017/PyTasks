// ─────────────────────────────────────────────────────────────────────────
// review_headings_screen.dart — настройка заголовков разделов обзоров
//
// Отдельный экран (не секция настроек): у заголовков своя таблица
// review_headings, и позже к ним добавятся новые свойства. Здесь можно
// добавить заголовок, переименовать его, переставить и удалить.
//
// Блок обзора хранит uuid заголовка, поэтому переименование сразу
// отражается во всех обзорах. Используемый заголовок удалить нельзя:
// старые обзоры должны сохранить название раздела (мягкое удаление —
// только для свободных).
//
// Порядок — строковые ключи sortKey (те же буквы, что у задач): стрелки
// переставляют строки без перенумерации.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart' show ReviewHeading;
import '../core/db/review_repository.dart'
    show ReviewHeadingInUseException, ReviewRepository;
import '../core/id/id_codec.dart' show bytesToUuid;
import '../state/app_state.dart' show reviewRepositoryProvider;
import 'appearance.dart';
import 'common_controls.dart';
import 'screen_chrome.dart';

/// Имя, с которым создаётся новый заголовок: дальше его правят на месте.
const String _newHeadingName = 'Новый заголовок';

class ReviewHeadingsScreen extends ConsumerStatefulWidget {
  const ReviewHeadingsScreen({super.key});

  @override
  ConsumerState<ReviewHeadingsScreen> createState() =>
      _ReviewHeadingsScreenState();
}

class _ReviewHeadingsScreenState extends ConsumerState<ReviewHeadingsScreen> {
  /// Имя пишем с задержкой: буква — не повод идти в базу.
  static const Duration _renameDelay = Duration(milliseconds: 400);

  List<ReviewHeading> _headings = const [];
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, Timer> _renames = {};

  /// Последнее сохранённое имя — для возврата в поле, если его стёрли.
  final Map<String, String> _names = {};

  bool _loading = true;

  ReviewRepository get _repo => ref.read(reviewRepositoryProvider);

  @override
  void initState() {
    super.initState();
    // ignore: discarded_futures
    _reload();
  }

  @override
  void dispose() {
    for (final t in _renames.values) {
      t.cancel();
    }
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _reload() async {
    final headings = await _repo.reviewHeadings();
    if (!mounted) return;

    final alive = <String>{};
    for (final h in headings) {
      final id = bytesToUuid(h.uuid);
      alive.add(id);
      _names[id] = h.name;
      final ctrl = _controllers.putIfAbsent(
        id,
        () => TextEditingController(text: h.name),
      );
      if (ctrl.text != h.name) ctrl.text = h.name;
    }
    // Заголовок мог исчезнуть (удалён) — убираем его контроллер.
    for (final id in _controllers.keys.toList()) {
      if (alive.contains(id)) continue;
      _renames.remove(id)?.cancel();
      _names.remove(id);
      _controllers.remove(id)?.dispose();
    }
    setState(() {
      _headings = headings;
      _loading = false;
    });
  }

  Future<void> _add() async {
    await _repo.createReviewHeading(_newHeadingName);
    await _reload();
  }

  Future<void> _rename(ReviewHeading heading, String value) async {
    final id = bytesToUuid(heading.uuid);
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      // Пустых имён не бывает: возвращаем прежнее в поле.
      _controllers[id]?.text = _names[id] ?? heading.name;
      return;
    }
    await _repo.renameReviewHeading(heading.uuid, trimmed);
    _names[id] = trimmed;
  }

  void _scheduleRename(ReviewHeading heading, String value) {
    final id = bytesToUuid(heading.uuid);
    _renames[id]?.cancel();
    _renames[id] = Timer(
      _renameDelay,
      () => unawaited(_rename(heading, value)),
    );
  }

  Future<void> _submitRename(ReviewHeading heading, String value) async {
    final id = bytesToUuid(heading.uuid);
    _renames.remove(id)?.cancel();
    await _rename(heading, value);
  }

  Future<void> _commitPendingRename(ReviewHeading heading) async {
    final id = bytesToUuid(heading.uuid);
    _renames.remove(id)?.cancel();
    final ctrl = _controllers[id];
    if (ctrl == null) return;
    await _rename(heading, ctrl.text);
  }

  Future<void> _move(ReviewHeading heading, int delta) async {
    // Сначала зафиксировать недописанное имя, потом менять порядок.
    await _commitPendingRename(heading);
    await _repo.moveReviewHeading(heading.uuid, delta);
    await _reload();
  }

  Future<void> _delete(ReviewHeading heading) async {
    await _commitPendingRename(heading);
    try {
      await _repo.deleteReviewHeading(heading.uuid);
    } on ReviewHeadingInUseException {
      if (!mounted) return;
      _showHint('Заголовок используется в обзорах — удаление запрещено');
      return;
    }
    await _reload();
  }

  void _showHint(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeaderBar(
              children: [
                BorderedIconButton(
                  tooltip: 'Назад',
                  icon: Icons.arrow_back,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Заголовки',
                  style: TextStyle(
                    fontSize: AppAppearance.titleFontSize,
                    color: AppAppearance.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                BorderedIconButton(
                  tooltip: 'Добавить заголовок',
                  icon: Icons.add,
                  onPressed: _add,
                ),
              ],
            ),
            const ScreenDivider(),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppAppearance.textSecondary,
                      ),
                    )
                  : _buildList(),
            ),
            const ScreenDivider(),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    return ListView(
      children: [
        _hint(
          'Порядок — как в меню добавления заголовка: сверху вниз. '
          'Заголовок, стоящий в обзоре, удалить нельзя.',
        ),
        if (_headings.isEmpty)
          _hint('Заголовков нет. Нажмите «+» в шапке.')
        else
          for (var i = 0; i < _headings.length; i++)
            _headingRow(_headings[i], i),
      ],
    );
  }

  Widget _headingRow(ReviewHeading heading, int index) {
    final id = bytesToUuid(heading.uuid);
    final ctrl = _controllers[id];
    if (ctrl == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 1, 8, 2),
      child: Row(
        children: [
          SmallIconButton(
            tooltip: 'Выше',
            icon: Icons.keyboard_arrow_up,
            onPressed: index == 0 ? null : () => _move(heading, -1),
          ),
          SmallIconButton(
            tooltip: 'Ниже',
            icon: Icons.keyboard_arrow_down,
            onPressed: index == _headings.length - 1
                ? null
                : () => _move(heading, 1),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              controller: ctrl,
              style: const TextStyle(
                fontSize: AppAppearance.titleFontSize,
                color: AppAppearance.textPrimary,
              ),
              decoration: thinFieldDecoration(),
              onChanged: (v) => _scheduleRename(heading, v),
              onSubmitted: (v) => unawaited(_submitRename(heading, v)),
            ),
          ),
          SmallIconButton(
            tooltip: 'Удалить заголовок',
            icon: Icons.delete_outline,
            onPressed: () => _delete(heading),
          ),
        ],
      ),
    );
  }

  Widget _hint(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: AppAppearance.previewFontSize,
          color: AppAppearance.textSecondary,
        ),
      ),
    );
  }
}
