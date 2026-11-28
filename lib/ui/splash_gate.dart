// ─────────────────────────────────────────────────────────────────────────
// splash_gate.dart — «ворота» между запуском и главным экраном
//
// Пока инициализируется база (AppState.init), показываем анимацию
// SwimcatSplashLogo — пользователь не смотрит на белый экран. Как
// только база готова И прошла минимальная длительность сплэша —
// плавный переход на HomeScreen.
//
// ПОЧЕМУ ЗДЕСЬ, А НЕ В main(): init() должен быть виден UI (иначе как
// узнать, что база готова?). Один владелец — этот виджет. main()
// просто ставит SplashGate в home: и всё. Второго init() не будет:
// AppState.init сам идемпотентен (_inited), но мы и не полагаемся на
// это — вызываем один раз в initState.
//
// МИНИМАЛЬНАЯ ДЛИТЕЛЬНОСТЬ (600 мс): база на пустом/маленьком файле
// инициализируется за десятки миллисекунд — без минимума сплэш
// мигнул бы на 1-2 кадра, что хуже, чем короткая пауза с анимацией.
// 600 мс — компромисс: анимация успевает показать 1/3 цикла (цикл
// 1800 мс), и ожидание не раздражает.
//
// ОШИБКА ИНИЦИАЛИЗАЦИИ: уходим на главный экран в любом случае —
// init уже ловит ошибки внутри (catchError в main-версии). Здесь
// просто ждём завершения Future. Если init упал фатально — Home
// покажет пустой список и подсказку «+»: пользователь сможет начать
// работать, а ошибку базы видно в консоли (мы не глотаем, но и не
// блокируем UI).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dart:async' show unawaited;

import '../state/app_font_settings.dart' show appFontSettingsProvider;
import '../state/app_state.dart';
import '../state/backup_settings.dart' show backupSettingsProvider;
import '../state/external_open_settings.dart'
    show externalOpenSettingsProvider;
import '../state/media_settings.dart' show mediaSettingsProvider;
import 'appearance.dart';
import 'home_screen.dart';
import 'swimcat_splash_logo.dart';

class SplashGate extends ConsumerStatefulWidget {
  const SplashGate({super.key});

  @override
  ConsumerState<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends ConsumerState<SplashGate>
    with WidgetsBindingObserver {
  /// Пока true — показываем сплэш; после — HomeScreen.
  bool _showSplash = true;

  /// Минимальная длительность сплэша (см. комментарий в шапке файла).
  static const Duration _minSplashDuration = Duration(milliseconds: 600);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Запуск инициализации базы + минимум времени сплэша — параллельно.
    // init() идемпотентен (_inited в AppState), вызываем ровно один раз.
    _boot();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// При уходе в фон / закрытии — страховочный бэкап (согласовано:
  /// вариант B, «при выходе»). unawaited: не блокируем закрытие.
  /// Ошибки глотаем — это best effort, при следующем запуске
  /// сработает штатный запуск.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(
        ref
            .read(backupSettingsProvider.notifier)
            .runAutoBackup()
            .catchError((Object _) => false),
      );
    }
  }

  Future<void> _boot() async {
    final notifier = ref.read(appStateProvider.notifier);
    // Параллельно: инициализация базы и таймер минимума сплэша.
    // Ошибку init() показываем в консоли, но старт не блокируем:
    // пустой список БЕЗ сообщения выглядит как зависание (так и было:
    // база открылась только на чтение — приложение молча показало
    // пустой список).
    final initFuture = notifier.init().catchError((Object e, StackTrace st) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: e,
          stack: st,
          library: 'py_tasks2',
          context: ErrorDescription('при инициализации базы'),
        ),
      );
    });
    final minFuture =
        Future<void>.delayed(_minSplashDuration);
    await Future.wait<void>([initFuture, minFuture]);
    // Шрифт программы читаем первым: тема (main.dart) слушает провайдер,
    // и главный экран должен появиться уже с выбранным шрифтом, а не
    // перескакивать с дефолтного TikTok Sans на глазах.
    try {
      await ref.read(appFontSettingsProvider.notifier).load();
    } catch (_) {
      // Не прочитался — работаем на дефолте (TikTok Sans).
    }
    // Настройки медиа читаем сразу после базы: от них зависит, как
    // запускать видео, — первое открытое видео не должно ждать, пока
    // кто-то впервые откроет галерею/кэш тумбнейлов.
    try {
      await ref.read(mediaSettingsProvider.notifier).load();
    } catch (_) {
      // Не прочитались — работаем на дефолтах из кода.
    }
    // Список «Внешнее открытие»: от него зависит, откроется файл
    // встроенным просмотрщиком или программой системы. Не прочитался —
    // работаем с пустым (всё открывается как раньше).
    try {
      await ref.read(externalOpenSettingsProvider.notifier).load();
    } catch (_) {
      // Тихо: пустой список.
    }
    if (!mounted) return;
    setState(() => _showSplash = false);
    // Авто-бэкап — в фоне, НЕ блокирует показ HomeScreen. База уже
    // инициализирована (init завершён), settings читаются безопасно.
    // При уходе в фон — второй запуск (см. _onLifecycleState); дубли
    // отсекаются проверкой dueTypes (за текущий период файл уже есть).
    unawaited(
      ref
          .read(backupSettingsProvider.notifier)
          .runAutoBackup()
          .catchError((Object _) => false),
    );
  }

  @override
  Widget build(BuildContext context) {
    // AnimatedSwitcher — плавный переход сплэш → главный экран.
    // Ключи заданы, чтобы Flutter отличал два «экрана» и запускал
    // анимацию переключения (иначе это один и тот же виджет для него).
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: _showSplash
          ? const _SplashScreen(key: ValueKey('splash'))
          : const HomeScreen(key: ValueKey('home')),
    );
  }
}

/// Сам сплэш: по центру — анимация, вокруг — фон приложения.
class _SplashScreen extends StatelessWidget {
  const _SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      // Строго ч/б по правилам: фон — background, кот — textPrimary.
      color: AppAppearance.background,
      child: Center(
        child: SwimCatSplashLogo(
          size: 180,
          foregroundColor: AppAppearance.textPrimary,
          backgroundColor: AppAppearance.background,
        ),
      ),
    );
  }
}