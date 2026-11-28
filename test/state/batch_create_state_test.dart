// ─────────────────────────────────────────────────────────────────────────
// batch_create_state_test.dart — сеансовые провайдеры диалога
//
// Проверяем:
//  • дефолт пустой;
//  • черновик сохраняется в рамках контейнера (сессия);
//  • clear() стирает;
//  • новый контейнер (перезапуск) → пусто;
//  • флаг open переключается, слушатель видит; повтор того же
//    значения не эмитит.
//
// Никакого UI: только ProviderContainer — как во всех state-тестах.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/state/batch_create_state.dart';

void main() {
  group('BatchCreateDraft', () {
    test('по умолчанию пусто', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(batchCreateDraftProvider), '');
    });

    test('setText сохраняет в рамках сессии (закрыть/открыть)', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(batchCreateDraftProvider.notifier).setText('раз\nдва');
      // «Закрыли и открыли» в той же сессии — то же значение.
      expect(c.read(batchCreateDraftProvider), 'раз\nдва');
    });

    test('повторный setText тем же значением не эмитит', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final seen = <String>[];
      c.listen(batchCreateDraftProvider, (_, next) => seen.add(next));
      final n = c.read(batchCreateDraftProvider.notifier);
      n.setText('abc');
      n.setText('abc');
      expect(seen, ['abc']);
    });

    test('clear() стирает', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(batchCreateDraftProvider.notifier).setText('x');
      c.read(batchCreateDraftProvider.notifier).clear();
      expect(c.read(batchCreateDraftProvider), '');
    });

    test('новый контейнер = перезапуск → пусто', () {
      final c1 = ProviderContainer();
      c1.read(batchCreateDraftProvider.notifier).setText('сессия 1');
      expect(c1.read(batchCreateDraftProvider), 'сессия 1');
      c1.dispose();

      final c2 = ProviderContainer();
      addTearDown(c2.dispose);
      expect(c2.read(batchCreateDraftProvider), '');
    });
  });

  group('BatchCreateOpen', () {
    test('по умолчанию закрыт', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(batchCreateDialogOpenProvider), isFalse);
    });

    test('setOpen(true) → true; setOpen(false) → false', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(batchCreateDialogOpenProvider.notifier);
      n.setOpen(true);
      expect(c.read(batchCreateDialogOpenProvider), isTrue);
      n.setOpen(false);
      expect(c.read(batchCreateDialogOpenProvider), isFalse);
    });

    test('слушатель видит обе смены', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final seen = <bool>[];
      c.listen(batchCreateDialogOpenProvider, (_, next) => seen.add(next));
      final n = c.read(batchCreateDialogOpenProvider.notifier);
      n.setOpen(true);
      n.setOpen(false);
      expect(seen, [true, false]);
    });

    test('повтор того же значения не эмитит', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final seen = <bool>[];
      c.listen(batchCreateDialogOpenProvider, (_, next) => seen.add(next));
      final n = c.read(batchCreateDialogOpenProvider.notifier);
      n.setOpen(true);
      n.setOpen(true);
      expect(seen, [true]);
    });
  });
}