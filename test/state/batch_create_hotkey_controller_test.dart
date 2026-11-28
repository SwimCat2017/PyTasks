// ─────────────────────────────────────────────────────────────────────────
// batch_create_hotkey_controller_test.dart — дирижёр глобальной клавиши
//
// Навигатор — настоящий (MaterialApp с тем же navigatorKey): toggle реально
// открывает/закрывает маршруты. Регистратор — FakeHotkeyRegistrar (шаг 3).
// Диалог — приманка _FlagDialog, повторяющая контракт настоящего диалога:
// флаг открытости ставит сам (initState → true, dispose → false); настоящий
// BatchCreateDialog научат этому на шаге 7.
//
// Проверяем: toggle открыть/закрыть, pop верхнего слоя при вложенном
// маршруте, фокус окна (зовётся; ошибка не мешает), колбэк из регистратора,
// rebind (первичная, откат, упал и откат, no-op, невалидная).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // LogicalKeyboardKey
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/hotkey/hotkey_binding.dart';
import 'package:py_tasks2/core/hotkey/hotkey_registrar.dart';
import 'package:py_tasks2/state/batch_create_hotkey_controller.dart';
import 'package:py_tasks2/state/batch_create_state.dart';

/// Вторая валидная комбинация для смен (Ctrl+5 — дефолт).
const _altF2 = HotkeyBinding(key: LogicalKeyboardKey.f2, alt: true);

/// Тестовый стенд: ключ навигатора, контейнер (флаг), фейк, контроллер.
class _Harness {
  _Harness({
    required this.navigatorKey,
    required this.container,
    required this.registrar,
    required this.controller,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final ProviderContainer container;
  final FakeHotkeyRegistrar registrar;
  final BatchCreateHotkeyController controller;
}

/// Диалог-приманка: метка для find.text + контракт флага (см. шапку файла).
class _FlagDialog extends StatefulWidget {
  const _FlagDialog({required this.container});

  final ProviderContainer container;

  @override
  State<_FlagDialog> createState() => _FlagDialogState();
}

class _FlagDialogState extends State<_FlagDialog> {
  @override
  void initState() {
    super.initState();
    // Контракт шага 7: диалог сам поднимает флаг при рождении…
    widget.container.read(batchCreateDialogOpenProvider.notifier).setOpen(true);
  }

  @override
  void dispose() {
    // …и сам снимает при смерти (любое закрытие маршрута = dispose).
    widget.container
        .read(batchCreateDialogOpenProvider.notifier)
        .setOpen(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Text('ТЕСТ-ДИАЛОГ');
}

/// Поднимает экран и стенд (контроллер создаётся ПОСЛЕ pumpWidget —
/// toggle требует построенного overlay).
Future<_Harness> _pumpHarness(
  WidgetTester tester, {
  Future<void> Function()? focusWindow,
}) async {
  final navigatorKey = GlobalKey<NavigatorState>();
  final container = ProviderContainer();
  addTearDown(container.dispose);
  final registrar = FakeHotkeyRegistrar();

  await tester.pumpWidget(MaterialApp(
    navigatorKey: navigatorKey,
    home: const Scaffold(body: SizedBox.shrink()),
  ));

  final controller = BatchCreateHotkeyController(
    container: container,
    navigatorKey: navigatorKey,
    registrar: registrar,
    dialogBuilder: (_) => _FlagDialog(container: container),
    focusWindow: focusWindow,
  );
  return _Harness(
    navigatorKey: navigatorKey,
    container: container,
    registrar: registrar,
    controller: controller,
  );
}

void main() {
  group('toggle', () {
    testWidgets('закрыт → открыт: диалог и флаг', (tester) async {
      final h = await _pumpHarness(tester);

      await h.controller.toggle();
      await tester.pumpAndSettle();

      expect(find.text('ТЕСТ-ДИАЛОГ'), findsOneWidget);
      expect(h.container.read(batchCreateDialogOpenProvider), isTrue);
    });

    testWidgets('повторный toggle закрывает: флаг снят', (tester) async {
      final h = await _pumpHarness(tester);

      await h.controller.toggle();
      await tester.pumpAndSettle();
      await h.controller.toggle();
      await tester.pumpAndSettle();

      expect(find.text('ТЕСТ-ДИАЛОГ'), findsNothing);
      expect(h.container.read(batchCreateDialogOpenProvider), isFalse);
    });

    testWidgets('нажатие клавиши через регистратора открывает диалог',
        (tester) async {
      final h = await _pumpHarness(tester);
      // Сначала регистрация (как при старте приложения) — иначе нажимать нечего.
      final ok = await h.controller.rebind(HotkeyBinding.defaultBinding);
      expect(ok, isTrue);

      h.registrar.simulatePress();
      await tester.pump(); // микрозадачи async toggle
      await tester.pumpAndSettle();

      expect(find.text('ТЕСТ-ДИАЛОГ'), findsOneWidget);
      expect(h.container.read(batchCreateDialogOpenProvider), isTrue);
    });

    testWidgets('нажатие при открытом диалоге — закрывает', (tester) async {
      final h = await _pumpHarness(tester);
      await h.controller.rebind(HotkeyBinding.defaultBinding);

      h.registrar.simulatePress();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('ТЕСТ-ДИАЛОГ'), findsOneWidget);

      h.registrar.simulatePress();
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('ТЕСТ-ДИАЛОГ'), findsNothing);
      expect(h.container.read(batchCreateDialogOpenProvider), isFalse);
    });

    testWidgets('при открытом вложенном маршруте pop снимает верхний слой',
        (tester) async {
      final h = await _pumpHarness(tester);
      await h.controller.toggle();
      await tester.pumpAndSettle();

      // Поверх диалога — вложенный маршрут (как выбор узла в диалоге).
      h.navigatorKey.currentState!.push(
        MaterialPageRoute(builder: (_) => const Text('ВЛОЖЕННЫЙ')),
      );
      await tester.pumpAndSettle();
      expect(find.text('ВЛОЖЕННЫЙ'), findsOneWidget);

      // Ctrl+5: флаг «открыт» → pop снимет ВЕРХНИЙ (вложенный),
      // сам диалог останется — закроется следующим нажатием.
      await h.controller.toggle();
      await tester.pumpAndSettle();

      expect(find.text('ВЛОЖЕННЫЙ'), findsNothing);
      expect(find.text('ТЕСТ-ДИАЛОГ'), findsOneWidget);
      expect(h.container.read(batchCreateDialogOpenProvider), isTrue);
    });

    testWidgets('focusWindow зовётся при каждом toggle', (tester) async {
      var focusCalls = 0;
      final h = await _pumpHarness(
        tester,
        focusWindow: () async {
          focusCalls++;
        },
      );

      await h.controller.toggle(); // открыть
      await tester.pumpAndSettle();
      await h.controller.toggle(); // закрыть
      await tester.pumpAndSettle();

      expect(focusCalls, 2);
    });

    testWidgets('ошибка focusWindow не мешает переключению', (tester) async {
      final h = await _pumpHarness(
        tester,
        focusWindow: () async {
          throw StateError('окно пропало');
        },
      );

      await h.controller.toggle();
      await tester.pumpAndSettle();

      expect(find.text('ТЕСТ-ДИАЛОГ'), findsOneWidget); // диалог открыт вопреки
    });
  });

  group('toggle: навигатора нет', () {
    test('тихий выход, фокус не трогаем', () async {
      // Ключ никогда не был прикреплён — currentState null.
      final navigatorKey = GlobalKey<NavigatorState>();
      final container = ProviderContainer();
      addTearDown(container.dispose);
      var focusCalls = 0;
      final controller = BatchCreateHotkeyController(
        container: container,
        navigatorKey: navigatorKey,
        registrar: FakeHotkeyRegistrar(),
        dialogBuilder: (_) => const Text('НЕ УВИДИШЬ'),
        focusWindow: () async {
          focusCalls++;
        },
      );

      await controller.toggle(); // не должен бросить

      expect(focusCalls, 0); // вышли ДО фокуса
      expect(container.read(batchCreateDialogOpenProvider), isFalse);
    });
  });

  group('rebind', () {
    testWidgets('первичная регистрация: клавиша жива, открывает диалог',
        (tester) async {
      final h = await _pumpHarness(tester);

      final ok = await h.controller.rebind(_altF2);

      expect(ok, isTrue);
      expect(h.registrar.current, _altF2);
      h.registrar.simulatePress();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('ТЕСТ-ДИАЛОГ'), findsOneWidget);
    });

    testWidgets('сбой новой — откат к прежней, прежняя жива', (tester) async {
      final h = await _pumpHarness(tester);
      await h.controller.rebind(HotkeyBinding.defaultBinding);

      h.registrar.failNextBinds = 1; // уронит только новую
      final ok = await h.controller.rebind(_altF2);

      expect(ok, isFalse); // новая не встала
      expect(h.registrar.current, HotkeyBinding.defaultBinding); // откат
      // Откатившаяся прежняя работает:
      h.registrar.simulatePress();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('ТЕСТ-ДИАЛОГ'), findsOneWidget);
    });

    testWidgets('сбой и отката — без регистрации', (tester) async {
      final h = await _pumpHarness(tester);
      await h.controller.rebind(HotkeyBinding.defaultBinding);

      h.registrar.failNextBinds = 2; // уронит и новую, и откат
      final ok = await h.controller.rebind(_altF2);

      expect(ok, isFalse);
      expect(h.registrar.current, isNull); // регистрации нет вовсе
    });

    testWidgets('та же комбинация — no-op без перерегистрации',
        (tester) async {
      final h = await _pumpHarness(tester);
      await h.controller.rebind(HotkeyBinding.defaultBinding);

      // Затычка: если rebind вопреки полезет в bind — очередь сбоя будет
      // потрачена, а rebind вернёт false. Настоящий no-op её не тронет.
      h.registrar.failNextBinds = 1;
      final ok = await h.controller.rebind(HotkeyBinding.defaultBinding);

      expect(ok, isTrue);
      expect(h.registrar.failNextBinds, 1); // не потрачена — bind не звался
    });

    testWidgets('невалидная — ArgumentError, текущая на месте',
        (tester) async {
      final h = await _pumpHarness(tester);
      await h.controller.rebind(HotkeyBinding.defaultBinding);

      const bad = HotkeyBinding(key: LogicalKeyboardKey.f2); // без модификатора
      await expectLater(h.controller.rebind(bad), throwsArgumentError);
      expect(h.registrar.current, HotkeyBinding.defaultBinding);
    });
  });
}