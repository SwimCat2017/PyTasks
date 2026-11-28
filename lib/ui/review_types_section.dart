// ─────────────────────────────────────────────────────────────────────────
// review_types_section.dart — секция «Обзоры» в настройках программы
//
// Список типов обзоров — это НАСТРОЙКА ПРОГРАММЫ (как слои календаря):
// здесь его можно переименовать и переставить. Порядок строк = порядок
// типов в списке обзоров внутри одной даты.
//
// Правки в дневник отмены НЕ пишутся: Ctrl+Z в обзорах их не откатывает.
// Сейчас список фиксирован (Прогноз, День, Неделя, Месяц, Год) — добавление
// и удаление типов не выведено в интерфейс.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart' show ReviewType;
import '../core/db/review_repository.dart' show ReviewRepository;
import '../core/id/id_codec.dart' show bytesToUuid;
import '../state/app_state.dart' show reviewRepositoryProvider;
import 'appearance.dart';
import 'common_controls.dart';

class ReviewTypesSection extends ConsumerStatefulWidget {
  const ReviewTypesSection({super.key});

  @override
  ConsumerState<ReviewTypesSection> createState() => _ReviewTypesSectionState();
}

class _ReviewTypesSectionState extends ConsumerState<ReviewTypesSection> {
  /// Имя типа пишем с задержкой: буква — не повод идти в базу.
  static const Duration _renameDelay = Duration(milliseconds: 400);

  List<ReviewType> _types = const [];
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, Timer> _renames = {};

  /// Последнее сохранённое имя — для возврата в поле, если его стёрли.
  final Map<String, String> _names = {};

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
    final types = await _repo.reviewTypes();
    if (!mounted) return;

    final alive = <String>{};
    for (final t in types) {
      final id = bytesToUuid(t.uuid);
      alive.add(id);
      _names[id] = t.name;
      final ctrl = _controllers.putIfAbsent(
        id,
        () => TextEditingController(text: t.name),
      );
      if (ctrl.text != t.name) ctrl.text = t.name;
    }
    // Тип мог исчезнуть (удалён в будущем) — убираем его контроллер.
    for (final id in _controllers.keys.toList()) {
      if (alive.contains(id)) continue;
      _renames.remove(id)?.cancel();
      _names.remove(id);
      _controllers.remove(id)?.dispose();
    }
    setState(() => _types = types);
  }

  Future<void> _rename(ReviewType type, String value) async {
    final id = bytesToUuid(type.uuid);
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      // Пустых имён не бывает: возвращаем прежнее в поле.
      _controllers[id]?.text = _names[id] ?? type.name;
      return;
    }
    await _repo.renameReviewType(type.uuid, trimmed);
    _names[id] = trimmed;
  }

  void _scheduleRename(ReviewType type, String value) {
    final id = bytesToUuid(type.uuid);
    _renames[id]?.cancel();
    _renames[id] = Timer(
      _renameDelay,
      () => unawaited(_rename(type, value)),
    );
  }

  Future<void> _submitRename(ReviewType type, String value) async {
    final id = bytesToUuid(type.uuid);
    _renames.remove(id)?.cancel();
    await _rename(type, value);
  }

  Future<void> _move(ReviewType type, int delta) async {
    // Сначала зафиксировать недописанное имя, потом менять порядок.
    final id = bytesToUuid(type.uuid);
    _renames.remove(id)?.cancel();
    final ctrl = _controllers[id];
    if (ctrl != null) await _rename(type, ctrl.text);
    await _repo.moveReviewType(type.uuid, delta);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _hint(
          'Порядок — как в списке обзоров: в одной дате сверху тот тип, '
          'который здесь выше.',
        ),
        for (var i = 0; i < _types.length; i++) _typeRow(_types[i], i),
        if (_types.isEmpty) _hint('Типы обзоров не загрузились.'),
      ],
    );
  }

  Widget _typeRow(ReviewType type, int index) {
    final id = bytesToUuid(type.uuid);
    final ctrl = _controllers[id];
    if (ctrl == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 1, 12, 2),
      child: Row(
        children: [
          SmallIconButton(
            tooltip: 'Выше',
            icon: Icons.keyboard_arrow_up,
            onPressed: index == 0 ? null : () => _move(type, -1),
          ),
          SmallIconButton(
            tooltip: 'Ниже',
            icon: Icons.keyboard_arrow_down,
            onPressed: index == _types.length - 1
                ? null
                : () => _move(type, 1),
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
              onChanged: (v) => _scheduleRename(type, v),
              onSubmitted: (v) => unawaited(_submitRename(type, v)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hint(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 1, 12, 3),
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
