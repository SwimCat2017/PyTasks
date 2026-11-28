// ─────────────────────────────────────────────────────────────────────────
// settings_screen.dart — «Настройки → Вид»
//
// Первые настоящие потребители реестра ViewRegistry: галочки пишутся
// во ViewStore (отклонения в settings), решатель перезагружается,
// список перерисовывается. Дефолты — в коде: не менял настройку —
// строки в базе нет вовсе.
//
// Четыре секции: глобальные переключатели, читалка, элементы строк,
// видимость.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/appearance/app_font.dart' show AppFont;
import '../core/view/view_elements.dart';
import '../core/view/visibility_filter.dart';
import '../state/app_font_settings.dart' show appFontSettingsProvider;
import '../state/app_state.dart';
import '../state/backup_settings.dart' show backupSettingsProvider,
    BackupFolderStatus;
import 'aliases_screen.dart';
import 'appearance.dart';
import 'backup_screen.dart';
import 'book_settings_body.dart';
import 'common_controls.dart';
import 'directory_picker_dialog.dart';
import 'external_open_settings_section.dart';
import 'hotkey_capture_dialog.dart';
import 'media/media_settings_section.dart';
import 'calendar/calendar_settings_section.dart';
import 'review_types_section.dart';
import 'swimcat_splash_logo.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  // Локальные копии для мгновенного отклика; в базу — при переключении.
  late Map<String, String> _globals;

  late CompletedVisibility _completedMode;
  late TextEditingController _daysCtrl;
  late TextEditingController _hoursCtrl;
  late TextEditingController _minutesCtrl;
  late TextEditingController _secondsCtrl;
  bool _timeInited = false; // контроллеры — один раз:
  // didChangeDependencies может зваться повторно

  // Настройки читалки — через readerSettingsProvider (BookSettingsBody
  // в секции «Читалка»). Отдельного локального состояния не нужно.

  // Версия программы для блока «О программе» — из package_info_plus.
  // null = ещё не загрузили: строку «Версия ...» не показываем
  // (без спиннера — она не критична). Загружается один раз.
  PackageInfo? _packageInfo;

  @override
  void initState() {
    super.initState();
    final state = ref.read(appStateProvider);
    _globals = {
      for (final e in ViewRegistry.globals)
        e.code: state.globalOn(e.code) ? viewOn : viewOff,
    };
    // Режим видимости и контроллеры порога — в didChangeDependencies
    // (ниже по файлу), через AppState: он знает настройки.

    // Версия — асинхронно, без блокировки. Ошибку платформы глотаем:
    // в тестах плагин не поднят, версия просто не покажется.
    _loadPackageInfo();
    // Статус папки бэкапов — для красной плашки.
    Future.microtask(() => ref.read(backupSettingsProvider.notifier).load());
  }

  Future<void> _loadPackageInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _packageInfo = info);
    } catch (_) {
      // package_info_plus в тестах/на неподнятой платформе — не падаем.
    }
  }

  @override
  void dispose() {
    if (_timeInited) {
      _daysCtrl.dispose();
      _hoursCtrl.dispose();
      _minutesCtrl.dispose();
      _secondsCtrl.dispose();
    }
    super.dispose();
  }

  // Честная инициализация — через AppState (он знает настройки).
  // didChangeDependencies может зваться повторно — контроллеры
  // создаём один раз, по флагу.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timeInited) return;
    _timeInited = true;
    final appState = ref.read(appStateProvider.notifier);
    _completedMode = appState.visibilitySettings.completedVisibility;
    _initTimeControllers(appState.visibilitySettings.hideCompletedAfter);
  }

  void _initTimeControllers(Duration d) {
    _daysCtrl = TextEditingController(text: d.inDays.toString());
    _hoursCtrl = TextEditingController(text: (d.inHours % 24).toString());
    _minutesCtrl = TextEditingController(text: (d.inMinutes % 60).toString());
    _secondsCtrl = TextEditingController(text: (d.inSeconds % 60).toString());
  }

  /// Порог из четырёх полей; пустое поле = 0 (как в исходной программе).
  void _onDurationChanged() {
    final days = int.tryParse(_daysCtrl.text) ?? 0;
    final hours = int.tryParse(_hoursCtrl.text) ?? 0;
    final minutes = int.tryParse(_minutesCtrl.text) ?? 0;
    final seconds = int.tryParse(_secondsCtrl.text) ?? 0;
    ref.read(appStateProvider.notifier).setHideCompletedAfter(
          Duration(
            days: days,
            hours: hours,
            minutes: minutes,
            seconds: seconds,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.read(appStateProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Вид',
          style: TextStyle(fontSize: AppAppearance.appBarFontSize),
        ),
      ),
      body: ListView(
        children: [
          _section('Программа'),
          for (final e in ViewRegistry.globals)
            _switchTile(
              title: e.name,
              value: _globals[e.code] == viewOn,
              onChanged: (v) => _toggleGlobal(e.code, v),
            ),
          _section('Шрифт'),
          _fontRow(),
          _section('Внешние папки'),
          _aliasesTile(),
          _section('Внешнее открытие'),
          const ExternalOpenSettingsSection(),
          _section('Читалка'),
          const BookSettingsBody(),
          _section('Медиа'),
          const MediaSettingsSection(),
          _section('Календари'),
          const CalendarSettingsSection(),
          _section('Обзоры'),
          const ReviewTypesSection(),
          _section('Строка задачи'),
          for (final e in ViewRegistry.rowBools)
            _switchTile(
              title: e.name,
              subtitle: 'по умолчанию для новых задач',
              value: _defaultOn(e.code),
              onChanged: (v) => _toggleRowDefault(e.code, v),
            ),
          _section('Видимость'),
          _completedVisibilityRow(),
          if (_completedMode == CompletedVisibility.hideLateCompleted)
            _hideAfterRow(),
          _section('Горячие клавиши'),
          _hotkeysList(),
          // Отдельный блок: клавиши редактора обзора не пересекаются со
          // списком задач по смыслу (пара комбинаций совпадает).
          _section('Горячие клавиши обзоров'),
          _reviewHotkeysList(),
          _section('Резервные копии'),
          _backupRow(),
          _section('О программе'),
          _aboutBlock(),
        ],
      ),
    );
  }

  /// Строка «Резервные копии»: если папка не настроена — красная
  /// плашка прямо в списке (согласовано 2026-11-18: красный — единственное
  /// исключение из ч/б, только для бэкапа). Иначе — обычная строка с
  /// текущим путём и переходом на экран.
  Widget _backupRow() {
    final s = ref.watch(backupSettingsProvider);
    if (s.status == BackupFolderStatus.notConfigured) {
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(
          color: const Color(0xFFD32F2F),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Папка для бэкапов не настроена',
              style: TextStyle(
                fontSize: AppAppearance.titleFontSize,
                color: Color(0xFFFFFFFF),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Без папки резервные копии не создаются. Выберите папку на '
              'диске — она переживёт переустановку программы.',
              style: TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: Color(0xFFFFFFFF),
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: DialogButton(
                label: 'выбрать папку',
                emphasized: true,
                onTap: _pickBackupFolder,
              ),
            ),
          ],
        ),
      );
    }
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const BackupScreen()),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Резервные копии',
                    style: TextStyle(fontSize: AppAppearance.titleFontSize),
                  ),
                  Text(
                    s.status == BackupFolderStatus.unavailable
                        ? 'папка недоступна'
                        : (s.folderPath ?? ''),
                    style: const TextStyle(
                      fontSize: AppAppearance.previewFontSize,
                      color: AppAppearance.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 16,
              color: AppAppearance.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickBackupFolder() async {
    // Свой проводник — тот же, что и в экране «Резервные копии»
    // (единообразие). Возвращает реальный путь (dart:io), который
    // понимает backup_service.
    final picked = await showDirectoryPicker(
      context: context,
      initialPath: ref.read(backupSettingsProvider).folderPath,
    );
    if (picked == null || !mounted) return;
    await ref.read(backupSettingsProvider.notifier).setFolder(picked);
  }

  /// Блок «О программе»: название, версия (из package_info_plus), краткое
  /// описание, автор и контакт, отказ от гарантий (программа бесплатная,
  /// «as is»), копирайт. В самом низу — по центру — анимация запуска
  /// (SwimCatSplashLogo) как «подпись» программы.
  ///
  /// Отступы строк — как у остальных секций (12/1/12/2, воздух 10 перед
  /// заголовком). Версия может быть null (package_info ещё не загрузился
  /// или плагин недоступен) — тогда строку версии не рисуем.
  Widget _aboutBlock() {
    final info = _packageInfo;
    final versionLine = info == null
        ? null
        : 'Версия ${info.version} (build ${info.buildNumber})';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 1, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PyTasks',
            style: TextStyle(
              fontSize: AppAppearance.titleFontSize,
              color: AppAppearance.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (versionLine != null)
            Text(
              versionLine,
              style: const TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: AppAppearance.textSecondary,
              ),
            ),
          const SizedBox(height: 6),
          const Text(
            'Задачи, привычки, чтение книг.',
            style: TextStyle(
              fontSize: AppAppearance.titleFontSize,
              color: AppAppearance.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Автор: Юдин Павел',
            style: TextStyle(
              fontSize: AppAppearance.titleFontSize,
              color: AppAppearance.textPrimary,
            ),
          ),
          const Text(
            'Связь: swimcat2017@gmail.com',
            style: TextStyle(
              fontSize: AppAppearance.titleFontSize,
              color: AppAppearance.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Программа бесплатна. Используйте, изменяйте и распространяйте '
            'как хотите — на свой страх и риск, без гарантий.',
            style: TextStyle(
              fontSize: AppAppearance.previewFontSize,
              color: AppAppearance.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '© 2026 Юдин Павел',
            style: TextStyle(
              fontSize: AppAppearance.previewFontSize,
              color: AppAppearance.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          // Анимация запуска по центру — визуальная подпись программы.
          Center(
            child: SwimCatSplashLogo(
              size: 120,
              foregroundColor: AppAppearance.textPrimary,
              backgroundColor: AppAppearance.background,
            ),
          ),
        ],
      ),
    );
  }

  /// Строка настройки «Добавить список задач» — продолжение списка
  /// подсказок: та же колонка комбинаций (полужирная, слева), затем
  /// кнопки-иконки, затем описание. Кнопка «Изменить» начинается там,
  /// где описания остальных строк. Живое значение — watch: смена
  /// настройки (capture-диалог) перерисовывает строку сразу.
  Widget _batchCreateHotkeyRow() {
    final binding = ref.watch(batchCreateHotkeyProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        // Кнопки (26px) выше текста — текст по центру строки, а не по
        // верху, как у подсказок (там описания бывают многострочными).
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              binding.label,
              style: const TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: AppAppearance.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SmallIconButton(
            tooltip: 'Изменить',
            icon: Icons.edit,
            onPressed: _changeHotkey,
          ),
          SmallIconButton(
            tooltip: 'Сбросить',
            // Дефолт Ctrl+5; уже на нём — set молчит (не действие).
            icon: Icons.restart_alt,
            onPressed: () =>
                ref.read(batchCreateHotkeyProvider.notifier).reset(),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Добавить список задач',
              style: const TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: AppAppearance.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Открыть capture-диалог; вернул комбинацию — сохранить её. Смена
  /// настройки будит слушателя в main.dart — клавиша перерегистрируется
  /// в ОС без участия экрана (сбой там молчит: настройка не откатывается,
  /// согласовано 2026-11-17).
  Future<void> _changeHotkey() async {
    final binding = await showHotkeyCaptureDialog(context);
    if (binding == null) return; // отмена
    await ref.read(batchCreateHotkeyProvider.notifier).set(binding);
  }

  /// Список горячих клавиш: подсказки (только чтение) + живая настройка
  /// «Добавить список задач», встроенная как продолжение списка —
  /// сразу перед «← / →»: кнопки встают прямо над «свернуть /
  /// развернуть». Текст чёрный (серый список читался как отключённый),
  /// комбинации полужирные: клавиши цепляют глаз, описания — обычные.
  Widget _hotkeysList() {
    const rows = <(String, String)>[
      ('F2', 'править задачу (как Enter)'),
      ('Ctrl+Enter', 'открыть редактор / свойства'),
      ('Insert', 'добавить задачу'),
      ('Alt+Insert', 'добавить как ребёнка'),
      ('Alt+Shift+↑ / ↓', 'переместить среди братьев'),
      ('Alt+Shift+→', 'повысить уровень вложенности'),
      ('Alt+Shift+←', 'понизить уровень вложенности'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final r in rows) _hotkeyHintRow(r.$1, r.$2),
          _batchCreateHotkeyRow(),
          _hotkeyHintRow('← / →', 'свернуть / развернуть'),
        ],
      ),
    );
  }

  /// Подсказки горячих клавиш редактора обзора: только чтение, как у
  /// списка задач. Оформление строк общее — [_hotkeyHintRow].
  Widget _reviewHotkeysList() {
    const rows = <(String, String)>[
      ('↑ / ↓', 'выделить блок выше / ниже'),
      ('F2 / Enter', 'править выделенный блок'),
      ('Ctrl+Enter', 'сохранить правку блока'),
      ('Esc', 'отменить правку блока / снять выделение'),
      ('Ctrl+Z', 'отменить действие черновика (вне правки блока)'),
      ('Ctrl+Y / Ctrl+Shift+Z', 'повторить действие черновика (вне правки блока)'),
      ('Ctrl+Delete', 'удалить выделенный блок'),
      ('1–5 / 0', 'звёзды выделенного блока-оценки / пустые звёзды'),
      ('Alt+Shift+↑ / ↓', 'переместить блок'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final r in rows) _hotkeyHintRow(r.$1, r.$2),
        ],
      ),
    );
  }

  /// Строка-подсказка: полужирная комбинация в колонке слева,
  /// описание — обычным начертанием за ней. Всё чёрным.
  Widget _hotkeyHintRow(String combo, String description) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              combo,
              style: const TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: AppAppearance.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              description,
              style: const TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: AppAppearance.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
    // Заголовку оставлен воздух: он делит секции, нулевой паддинг
    // слил бы их в кашу.
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
    child: Text(
      title,
      style: const TextStyle(
        // Чуть крупнее строк: 13 → 15. Заголовок должен вести строку.
        fontSize: 15,
        color: AppAppearance.textPrimary,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  /// Строка-переход на экран алиасов внешних папок, в секции
  /// «Внешние папки». Шеврон вместо свитча — это переход, а не
  /// переключатель.
  Widget _aliasesTile() {
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const AliasesScreen()),
      ),
      child: const Padding(
        padding: EdgeInsets.fromLTRB(12, 1, 12, 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Алиасы',
                style: TextStyle(fontSize: AppAppearance.titleFontSize),
              ),
            ),
            Icon(
              Icons.chevron_right,
              size: 16,
              color: AppAppearance.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  bool _defaultOn(String code) {
    // Читаем текущий дефолт через решатель: нет переопределения и нет
    // отклонения — дефолт реестра; иначе — сохранённое.
    final state = ref.read(appStateProvider);
    return state.resolver?.rowBoolOn(code, null) ??
        ViewRegistry.rowBool(code).defaultOn;
  }

  Future<void> _toggleGlobal(String code, bool v) async {
    setState(() => _globals[code] = v ? viewOn : viewOff);
    final store = ref.read(viewStoreProvider);
    await store.setOverride(code, v ? viewOn : viewOff);
    await ref.read(appStateProvider.notifier).reloadView();
  }

  Future<void> _toggleRowDefault(String code, bool v) async {
    // Отклонение ДЕФОЛТА элемента строки: ключ view.<code> — тот же,
    // что у глобальных. Трёхпозиция у задач его перекрывает.
    final store = ref.read(viewStoreProvider);
    final state = ref.read(appStateProvider);
    final current = state.resolver?.rowBoolOn(code, null) ?? v;
    // сброс в дефолт, если выключаем обратно? Упрощённо: пишем значение.
    await store.setOverride(code, v ? viewOn : viewOff);
    await ref.read(appStateProvider.notifier).reloadView();
    setState(() {});
  }

  /// Выбор основного шрифта программы (TikTok Sans — дефолт, Literata и
  /// Golos Text). Смена сразу меняет шрифт темы: main.dart слушает этот
  /// провайдер, перезапуск не нужен. watch — строка показывает
  /// сохранённое значение.
  Widget _fontRow() {
    final AppFont font = ref.watch(appFontSettingsProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 1, 12, 2),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Шрифт программы',
              style: TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
          ),
          CompactDropdown<AppFont>(
            value: font,
            items: AppFont.values,
            text: (f) => f.label,
            onChanged: (f) =>
                ref.read(appFontSettingsProvider.notifier).setFont(f),
          ),
        ],
      ),
    );
  }

  /// Режим показа выполненных: подпись слева, компактный список справа.
  /// Заменил прежний мини-свитч «Скрывать выполненные»: у режима три
  /// состояния, свитчем не показать (согласовано — свитч убран целиком).
  Widget _completedVisibilityRow() {
    final appState = ref.read(appStateProvider.notifier);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 1, 12, 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Выполненные задачи',
              style: const TextStyle(
                fontSize: AppAppearance.titleFontSize,
              ),
            ),
          ),
          CompactDropdown<CompletedVisibility>(
            value: _completedMode,
            items: CompletedVisibility.values,
            text: (m) => switch (m) {
              CompletedVisibility.showCompleted => 'показывать',
              CompletedVisibility.hideCompleted => 'скрывать сразу',
              CompletedVisibility.hideLateCompleted => 'скрывать через время',
            },
            onChanged: (m) async {
              setState(() => _completedMode = m);
              await appState.setCompletedVisibility(m);
            },
          ),
        ],
      ),
    );
  }

  /// Порог «скрывать через время»: четыре поля (дн/ч/мин/сек), подпись
  /// ПОД полем. Пустое поле = 0.
  Widget _hideAfterRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 1, 12, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'скрыть через',
            style: const TextStyle(
              fontSize: AppAppearance.previewFontSize,
              color: AppAppearance.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              _timeField(_daysCtrl, 'дн'),
              const SizedBox(width: 6),
              _timeField(_hoursCtrl, 'ч'),
              const SizedBox(width: 6),
              _timeField(_minutesCtrl, 'мин'),
              const SizedBox(width: 6),
              _timeField(_secondsCtrl, 'сек'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _timeField(TextEditingController controller, String label) {
    return Expanded(
      child: Column(
        children: [
          TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: AppAppearance.titleFontSize),
            decoration: thinFieldDecoration(),
            onChanged: (_) => _onDurationChanged(),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: AppAppearance.previewFontSize,
              color: AppAppearance.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  /// Компактная строка настройки: своя Row вместо ListTile — у того
  /// минимальная высота Material (~56px в dense) не даёт сжаться сильнее.
  /// Здесь высота = тексту + 3px сверху/снизу. Подсказка «для новых задач»
  /// уезжает в tooltip — вторая строка текста почти удваивала высоту.
  /// Строка настройки: тап по ВСЕЙ строке переключает (свитч — только
  /// картинка). Отступы (по договорённости): слева/справа — 12, как у
  /// заголовков секций; сверху 1, снизу 2. Двойных тапов нет: обзоры
  /// включаются только в калькуляторе.
  Widget _switchTile({
    required String title,
    String? subtitle, // подсказка (tooltip), не вторая строка
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Tooltip(
      message: subtitle ?? '',
      waitDuration: const Duration(milliseconds: 400),
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 1, 12, 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: AppAppearance.titleFontSize),
                ),
              ),
              _MiniSwitch(value: value),
            ],
          ),
        ),
      ),
    );
  }
}

/// Мини-переключатель: ТОЛЬКО картинка состояния. Нажатия слушает
/// ВСЯ строка (InkWell в _switchTile) — целиться в свитч не нужно,
/// попадания в строку достаточно. «Слушающей» зоны у свитча нет:
/// зона нажатия = строка целиком (архитектурно проще и честнее).
class _MiniSwitch extends StatelessWidget {
  const _MiniSwitch({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    final w = AppAppearance.miniSwitchWidth;
    final h = AppAppearance.miniSwitchHeight;
    final r = AppAppearance.miniSwitchThumb;
    final bw = AppAppearance.miniSwitchBorderWidth;

    return SizedBox(
      width: w,
      height: h,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: w,
        height: h,
        decoration: BoxDecoration(
          // Включён: чёрный трек, белый бегунок; выключен — наоборот.
          color: value ? AppAppearance.accent : AppAppearance.background,
          border: Border.all(color: AppAppearance.accent, width: bw),
          borderRadius: BorderRadius.circular(h / 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 120),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: r * 2,
              height: r * 2,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: value ? AppAppearance.background : AppAppearance.accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
