// main.dart — точка входа: Riverpod-контейнер, тема, запуск

import 'dart:async' show Timer;
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart'
    show SystemChrome, SystemUiMode, SystemUiOverlayStyle;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart' show MediaKit;
import 'package:window_manager/window_manager.dart';

import 'core/debug_trace.dart';
import 'core/hotkey/hotkey_registrar.dart';
import 'state/app_font_settings.dart' show appFontSettingsProvider;
import 'state/app_state.dart';
import 'state/backup_settings.dart' show backupSettingsProvider;
import 'state/batch_create_hotkey_controller.dart';
import 'state/batch_create_hotkey_wiring.dart';
import 'ui/appearance.dart';
import 'ui/batch_create_dialog.dart';
import 'ui/home_screen.dart';
import 'ui/splash_gate.dart';
import 'ui/windows_tray.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // media_kit: без этой строки Player() не создаётся, и кадры-обложки
  // видео не генерятся (превью видео тогда — иконка типа). Стоит ДО
  // первого тумбнейла, то есть до runApp: плеер превью создаётся лениво,
  // но при первом же видео в галерее.
  //
  // Ошибку не пропускаем наверх: не поднялись нативные библиотеки видео —
  // приложение всё равно должно запуститься и работать (превью видео и
  // плеер тогда просто не появятся).
  try {
    MediaKit.ensureInitialized();
  } catch (_) {}

  // Edge-to-edge: приложение рисует ПОД системными панелями Android
  // (статус-бар, навигация). Делается ДО runApp, иначе первый кадр
  // окно отрисуется в обычном режиме, и системные панели останутся
  // белыми (жалоба: «за пределами SafeArea всё ещё белые»).
  // На Windows/macOS это no-op.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Системные панели — прозрачные, иконки — тёмные (на светлом фоне).
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Color(0x00000000),
    systemNavigationBarColor: Color(0x00000000),
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarDividerColor: Color(0x00000000),
    systemStatusBarContrastEnforced: false,
    systemNavigationBarContrastEnforced: false,
  ));

  // window_manager: инициализация только на десктопе. На Android плагин
  // есть, но методов окна там нет — платформенные методы ничего не
  // делают, и лучше их вообще не дёргать, чтобы не ловить ошибки.
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();
  }

  final container = ProviderContainer();

  // Ключ корневого навигатора — глобальной горячей клавише (Windows)
  // нужен ТЕКУЩИЙ экран: диалог — модалка открытого, а не переход на
  // главный. Создаётся на всех платформах: MaterialApp'у ключ
  // безвреден, а обвязка клавиши — только Windows.
  final navigatorKey = GlobalKey<NavigatorState>();

  // Окно показываем только после первого кадра Flutter — иначе на
  // медленном старте виден белый прямоугольник до отрисовки. Порядок:
  //  1) прячем окно (оно уже создано Win32 с показом по умолчанию —
  //     windowManager.hide успеет до первого кадра),
  //  2) запускаем runApp,
  //  3) в addPostFrameCallback — windowManager.show + focus.
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.waitUntilReadyToShow(
      const WindowOptions(
        size: Size(1280, 720),
        minimumSize: Size(480, 320),
        center: true,
        title: 'PyTasks',
      ),
      () async {
        // Скрываем до отрисовки первого кадра — нативное окно уже
        // создано, но пустое; так пользователь не увидит мигание.
        await windowManager.hide();
      },
    );
  }

  // Трей (Windows): иконка видна ВСЕГДА, «×» прячет окно вместо
  // выхода (согласовано 2026-11-18). Ставим ДО runApp и до первого
  // показа окна: иконка появляется раньше, чем пользователь увидит
  // окно, и живёт до выхода из меню трея.
  if (Platform.isWindows) {
    await WindowsTray.instance().ensure();
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: PyTasksApp(navigatorKey: navigatorKey),
    ),
  );

  // ВРЕМЕННО: трассировка зависаний (сердцебиение + медленные кадры).
  _startTraceHeartbeat();

  // Показать окно после первого кадра Flutter. Перехват закрытия
  // (setPreventClose(true) + трей) уже включён в WindowsTray.ensure()
  // выше — здесь только «показать», как и раньше.
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      await windowManager.show();
      await windowManager.focus();
    }
  });

  // Инициализация базы теперь ЖИВЁТ В SplashGate (home в MaterialApp
  // ниже): пока база грузится, пользователь видит анимацию, а не
  // белый экран. Пока сплэш идёт — окно уже видно (show после
  // первого кадра), так что переключение на HomeScreen происходит
  // на глазах. Здесь специально ничего не инициализируем — один
  // владелец init(), без двойного вызова.

  // Папка бэкапов — читаем ДО SplashGate._boot: иначе runAutoBackup
  // увидит folderPath == null и тихо пропустит. Ошибку глотаем
  // (нет базы/нет строки — не критично; провайдер сам решит, что
  // «notConfigured»), при первом открытии настроек load() повторится.
  try {
    await container.read(backupSettingsProvider.notifier).load();
  } catch (_) {
    // остаёмся на «notConfigured» — автозапуск тихо пропустит.
  }

  // ── Глобальная горячая клавиша «Добавить список задач» ──────────
  //
  // Системный хоткей (hotkey_manager): нажатие видно и без фокуса
  // окна — свёрнуто или в фоне. Только Windows (согласовано):
  // поведение вне фокуса проверялось только на ней; прочие платформы
  // фичу не включают вовсе.
  //
  // Ставим последним шагом main(): окно уже показывается после
  // первого кадра, база инициализируется фоном — чтение настройки и
  // регистрацию клавиши старт не ждут (и не срывают). Пока регистрация
  // не прошла, нажатие ничего не делает.
  if (Platform.isWindows) {
    // Настройку читаем ДО проводки: wireBatchCreateHotkey регистрирует
    // то, что в состоянии (после load — из базы; нет строки или мусор —
    // дефолт Ctrl+5). База не отдала настройку — тоже дефолт: старт
    // важнее (тот же принцип, что у init() с catchError выше).
    try {
      await container.read(batchCreateHotkeyProvider.notifier).load();
    } catch (_) {
      // остаёмся на дефолте Ctrl+5 — и он зарегистрируется
    }
    // Контроллер удерживают его колбэки: слушатель контейнера (смена
    // настройки → rebind) и обработчик нажатия внутри плагина.
    // Локальная ссылка после проводки не нужна.
    final hotkeyController = BatchCreateHotkeyController(
      container: container,
      navigatorKey: navigatorKey,
      registrar: IoHotkeyRegistrar(),
      // Сам виджет диалога: showDialog зовёт сам контроллер (toggle),
      // строитель повторно showDialog не зовёт (иначе двойной показ).
      dialogBuilder: batchCreateDialogBuilder,
      // «Окно наверх»: restore + show + focus (свернутое развернётся,
      // фоновое выйдет вперёд); ошибки глотает контроллер.
      focusWindow: _raiseWindow,
    );
    // Слушатель настройки + первичная регистрация. Вернула false —
    // молчим: настройка сохранена, клавиша оживёт при следующей смене
    // настройки или перезапуске (согласовано 2026-11-17).
    await wireBatchCreateHotkey(
      container: container,
      controller: hotkeyController,
    );
  }
}

// ВРЕМЕННО: трассировка зависаний (убрать после диагностики).
// Сердцебиение раз в секунду: если между тиками дельта больше секунды,
// UI-поток был занят (или стоял) всё это время. Плюс кадры, где UI-поток
// провёл ≥100 мс: видно, на каком кадре началась заминка.
void _startTraceHeartbeat() {
  if (!kTraceGeneralOn) return;
  trace(
    'boot',
    'трассировка включена; смотри теги tick (счётчики медиа), cache, gen, '
        'thumb, preview, exit, home',
  );
  var last = traceNowMs();
  Timer.periodic(const Duration(seconds: 1), (_) {
    final now = traceNowMs();
    // ВРЕМЕННО: d > 1000 — UI-поток подвисал; строка «медиа:» — что
    // успело продвинуться за эту секунду (счётчики накопительные).
    // sched: transient>0 — жив хоть один frame-callback (идёт анимация);
    // при нём idle-задачи Flutter не выполняются. frames=false —
    // планировщик вообще не просит кадры (окно скрыто/свёрнуто).
    final s = SchedulerBinding.instance;
    trace(
      'tick',
      'd=${now - last}мс '
          'sched=${s.schedulerPhase.name} transient=${s.transientCallbackCount} '
          'frames=${s.framesEnabled} scheduled=${s.hasScheduledFrame} '
          '${mediaTrace.line()}',
    );
    last = now;
  });
  WidgetsBinding.instance.addTimingsCallback((timings) {
    for (final t in timings) {
      final ui = t.buildDuration.inMilliseconds;
      final raster = t.rasterDuration.inMilliseconds;
      if (ui >= 100 || raster >= 100) {
        trace(
          'frame',
          'ui=${ui}ms raster=${raster}ms total=${t.totalSpan.inMilliseconds}ms',
        );
      }
    }
  });
}

/// Поднять окно программы наверх — реакция на глобальную горячую
/// клавишу (только Windows; колбэк передаётся контроллеру в main()).
///
/// Хоткей системный: окно могло быть свёрнуто или висеть за другими.
/// restore разворачивает свёрнутое (на обычном окне — бездействует),
/// show + focus выводят наверх и отдают фокус. Ошибки глотает
/// контроллер: фокус — желаемое, а не условие открыть диалог.
Future<void> _raiseWindow() async {
  await windowManager.restore();
  await windowManager.show();
  await windowManager.focus();
}

class PyTasksApp extends ConsumerWidget {
  const PyTasksApp({super.key, required this.navigatorKey});

  /// Ключ корневого навигатора: глобальной горячей клавише нужен
  /// ТЕКУЩИЙ экран (диалог — модалка открытого), а не только главный.
  /// Создаётся в main() и живёт всё приложение.
  final GlobalKey<NavigatorState> navigatorKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Шрифт программы — настройка («Настройки → Шрифт», дефолт TikTok
    // Sans). watch: смена настройки сразу перестраивает тему — перезапуск
    // не нужен, выбранный шрифт подхватывает весь текст без своего шрифта.
    final String fontFamily = ref.watch(appFontSettingsProvider).family;
    return MaterialApp(
      title: 'PyTasks',
      // Ключ корневого навигатора: глобальная клавиша (main.dart)
      // открывает диалог поверх ТЕКУЩЕГО экрана через этот навигатор.
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      // Русский язык для календаря и системных диалогов: переводы
      // лежат в самом Flutter (официальная часть SDK), включаем.
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        // Основной шрифт программы — выбранный в настройках (TikTok Sans
        // по умолчанию, см. AppFont). Его наследует весь текст, который не
        // задаёт свой шрифт явно (табло таймера и текст книги задают —
        // см. AppAppearance).
        fontFamily: fontFamily,
        scaffoldBackgroundColor: AppAppearance.background,
        // Без «вспышек» при нажатии: в ч/б интерфейсе серый квадрат
        // подсветки выглядит чужеродно (замечание про серый холдер).
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        // Черно-белая схема: чёрные акценты (FAB, чекбокс) на белом.
        colorScheme: const ColorScheme.light(
          primary: AppAppearance.accent,
          onPrimary: Colors.white,
          secondary: AppAppearance.accent,
          onSecondary: Colors.white,
          surface: Colors.white,
          onSurface: AppAppearance.textPrimary,
        ),
      ),
      // Анимация запуска + ожидание готовности базы: SplashGate
      // владеет init() и переключается на HomeScreen, когда база
      // готова (и прошёл минимум времени сплэша). Пока идёт
      // анимация — окно уже видно (show после первого кадра в main).
      home: const SplashGate(),
    );
  }
}
