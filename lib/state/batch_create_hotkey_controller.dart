// ─────────────────────────────────────────────────────────────────────────
// batch_create_hotkey_controller.dart — дирижёр глобальной горячей клавиши
// диалога «Добавить список задач» (Ctrl+5, Windows)
//
// Связывает три мира:
//  • регистратор (core/hotkey) — клавиша уровня ОС: нажатие видно и без
//    фокуса окна (свёрнуто, в фоне);
//  • навигатор приложения (GlobalKey из main.dart) — показ/закрытие диалога;
//  • флаг открытости (batch_create_dialog_open_provider) — «что делает
//    повторное нажатие»: закрыт → показать, открыт → закрыть.
//
// НЕ Riverpod-провайдер: зависимости (ключ навигатора, строитель диалога,
// фокус окна) существуют только в main.dart — контроллер создаётся там при
// запуске и живёт до конца сессии. Настройку комбинации не читает и не
// пишет (это провайдер шага 5 + слушатель в main.dart шага 6: смена
// настройки → rebind).
//
// Поведение toggle (согласовано): окно наверх (restore + show + focus —
// внедряемый колбэк из main.dart, window_manager; ошибка фокуса диалогу
// не мешает), затем: диалог открыт → pop; закрыт → showDialog поверх
// ТЕКУЩЕГО экрана (модалка того же навигатора, без перехода на главный).
//
// pop снимает ВЕРХНИЙ маршрут: если поверх диалога открыт вложенный
// (выбор узла — он сам showDialog), первое нажатие закроет его, второе —
// сам диалог («слой за слоем», как Esc).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async'; // unawaited — Future от showDialog не ждём

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:py_tasks2/core/hotkey/hotkey_binding.dart';
import 'package:py_tasks2/core/hotkey/hotkey_registrar.dart';
import 'package:py_tasks2/state/batch_create_state.dart';

/// Дирижёр глобальной горячей клавиши диалога «Добавить список задач».
///
/// Методы:
///  • [toggle] — «клавишу нажали»: окно наверх + открыть/закрыть диалог;
///  • [rebind] — сменить комбинацию (и первичная регистрация при старте);
///    при неудаче — откат к прежней.
class BatchCreateHotkeyController {
  BatchCreateHotkeyController({
    required ProviderContainer container,
    required GlobalKey<NavigatorState> navigatorKey,
    required HotkeyRegistrar registrar,
    required WidgetBuilder dialogBuilder,
    Future<void> Function()? focusWindow,
  })  : _container = container,
        _navigatorKey = navigatorKey,
        _registrar = registrar,
        _dialogBuilder = dialogBuilder,
        _focusWindow = focusWindow;

  /// Контейнер — только чтение флага открытости диалога.
  final ProviderContainer _container;

  /// Ключ корневого навигатора (создаётся в main.dart).
  final GlobalKey<NavigatorState> _navigatorKey;

  /// Регистратор системной клавиши (реальный — IoHotkeyRegistrar).
  final HotkeyRegistrar _registrar;

  /// Строит виджет диалога (замыкание из main.dart — конструктор диалога
  /// контроллеру не известен и не нужен).
  final WidgetBuilder _dialogBuilder;

  /// «Окно наверх»: restore + show + focus (window_manager из main.dart).
  /// null — фокус не нужен (тесты без окна).
  final Future<void> Function()? _focusWindow;

  /// «Клавишу нажали» (Ctrl+5): поднять окно, затем переключить диалог.
  ///
  /// Открыт → закрыть (pop верхнего маршрута); закрыт → показать поверх
  /// текущего экрана. Навигатора нет (приложение закрывается) — тихий выход.
  Future<void> toggle() async {
    final nav = _navigatorKey.currentState;
    if (nav == null) return; // приложения уже нет — молча выходим

    // Сначала окно наверх: хоткей системный, окно могло быть свёрнуто или
    // не в фокусе. Ошибку глотаем сознательно: фокус — желаемое, а не
    // условие (например, окно уже закрылось) — диалог переключаем и так.
    final focus = _focusWindow;
    if (focus != null) {
      try {
        await focus();
      } catch (_) {
        // пусто — сознательно (см. комментарий выше)
      }
    }

    if (_container.read(batchCreateDialogOpenProvider)) {
      // Закрыть ВЕРХНИЙ маршрут: обычно сам диалог; если поверх него
      // вложенный (выбор узла) — первым закроется он, «слой за слоем».
      nav.pop();
      return;
    }

    // Контекст ПОД навигатором: Navigator.of из него находит корневой
    // навигатор (контекст самого NavigatorState своё поддерево не видит).
    final overlayContext = nav.overlay?.context;
    if (overlayContext == null) return; // навигатор ещё не построен

    // Future от showDialog завершится лишь при закрытии диалога — не
    // ждём его. barrierDismissible по умолчанию true: тап мимо и Esc
    // закрывают — как согласовано в UI_RULES §11.
    unawaited(() async {
      // Флаг открытости ставим ДО showDialog (нажатие между вызовом и
      // mount'ом виджета тоже должно видеть «открыт») и снимаем по
      // завершении Future. Это работа контроллера, а НЕ виджета
      // диалога: Riverpod запрещает менять провайдеры в его жизненном
      // цикле (initState/dispose). Ветка pop() выше флаг не трогает:
      // закрытие САМОГО диалога завершит Future — и флаг упадёт там.
      _container.read(batchCreateDialogOpenProvider.notifier).setOpen(true);
      try {
        await showDialog<void>(
          context: overlayContext,
          builder: _dialogBuilder,
        );
      } finally {
        // try/finally, а не then: даже при ошибке showDialog флаг
        // обязан упасть — иначе Ctrl+5 навсегда останется «закрывать
        // пустоту».
        _container
            .read(batchCreateDialogOpenProvider.notifier)
            .setOpen(false);
      }
    }());
  }

  /// Сменить комбинацию (или зарегистрировать первую — при старте).
  ///
  /// Возвращает: true — новая действует; false — не встала, действует
  /// прежняя (откат удался) либо регистрации нет вовсе (упал и откат —
  /// Ctrl+5 мёртв до следующей успешной [rebind]; случай редкий).
  ///
  /// Невалидная комбинация → ArgumentError, текущая не тронута.
  /// Та же, что стоит, — no-op без перерегистрации, true.
  Future<bool> rebind(HotkeyBinding newBinding) async {
    // Невалидное — на пороге (тот же контракт, что у регистратора:
    // текущую регистрацию не трогаем).
    if (!newBinding.isValid) {
      throw ArgumentError('Невалидная комбинация: ${newBinding.label}');
    }
    // Уже стоит та же — не трогаем: перерегистрация бессмысленна
    // (новый uuid-identifier и лишний сигнал ОС).
    if (_registrar.current == newBinding) return true;

    final old = _registrar.current;
    try {
      await _registrar.bind(newBinding, _handleHotkey);
      return true;
    } catch (_) {
      // Новая не встала. Откат к прежней, если та была.
      if (old != null) {
        try {
          await _registrar.bind(old, _handleHotkey);
        } catch (_) {
          // Упал и откат: остались без регистрации (см. докметод). Молчим —
          // false ниже говорит вызывающему, что новая не действует.
        }
      }
      return false;
    }
  }

  /// Колбэк регистратора: системное нажатие → toggle. Возвращённое Future
  /// не контролируется регистратором (контракт — void-колбэк); исключения
  /// из toggle ушли бы в зону приложения, но toggle сам глотает ошибки
  /// фокуса, а showDialog/pop в живом навигаторе не бросают.
  Future<void> _handleHotkey() => toggle();
}