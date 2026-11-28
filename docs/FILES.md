# Карта файлов PY2608Tasks
# Одна строка на файл: путь - короткое назначение.
# Правило обновления - в AGENTS.md. Не додумывать по имени.

docs/
  BACKLOG.md - статус работ и желаемые фичи
  FILES.md - этот файл
  UI_RULES.md - визуальные правила и процесс
  AI/
    bugfix.md - шаблон запроса на справление бага
    feature.md - шаблон запроса на добавление фичи
lib/
  main.dart - точка входа: контейнер, тема (шрифт из настройки), локаль ru
  core/
    config.dart - настроечные числа (maxUndoSteps, coalesceWindowSeconds, databaseFileName, newNotePlacement, mediaVideoThumbSeconds, mediaFrameThumbTimeoutMs, mediaVideoOutputTimeoutMs, mediaControlsHideSeconds, mediaPdf* — таймаут страницы, ширина рендера, шаг/предел зума, размер кэша страниц)
    appearance/
      app_font.dart - варианты шрифта программы (TikTok Sans по умолчанию, Literata, Golos Text), код для settings, дефолт
    backup/
      backup_service.dart - резервные копии (zip через archive)
    calc/
      calculator.dart - калькулятор: разбор строки (+ - * / ^, скобки, запятая), пустой ответ при ошибке, вывод с тысячами и без них
    calendar/
      calendar_cell_fit.dart - высота ячейки дня «по контенту» (значки её не меняют)
      calendar_layer.dart - модель слоя календаря + индекс записей по датам
      calendar_layout.dart - раскладка weekly (недели, метки месяцев) и monthly (блоки)
      date_key.dart - дата без времени, ключ 'ГГГГ-ММ-ДД', неделя с понедельника, названия месяцев
      import_parser.dart - импорт/экспорт слоя 'ДД.ММ.ГГГГ [название]', проверка диапазона, быстрые выходные
      layer_resolver.dart - накопление атрибутов и значков ячейки по слоям
      row_heights.dart - высота календаря в строке списка (неделя/месяц), ключи settings
      task_calendar.dart - настройки календаря задачи: JSON, пределы периодов
    db/
      app_database.dart - Drift-таблицы, коды полей, OpTypes, миграции
      calendar_store.dart - слои календаря программы: CRUD, диапазонная замена, очистка диапазона
      database_factory.dart - база файлом на диске
      drawing_preview_store.dart - таблица drawing_previews, PNG-превью рисунков
      folder_alias_repository.dart - алиасы внешних папок (имена + пути устройств)
      note_repository.dart - единственная дверь к заметкам/параметрам/отметкам; транзакции + дневник
      review_repository.dart - единственная дверь к обзорам: типы, заголовки (в т.ч. карта названий), плоский список с блоками страницы (с фильтром и без), выборка источников «Саммари» по датам и типам, блоки (в т.ч. заголовки, «Прогноз» и признак выделения), настройка фильтра списка, дневник
      sort_keys.dart - строковые ключи порядка
      undo_manager.dart - отмена/повтор по дневнику
    external/
      all_files_access.dart - «доступ ко всем файлам» (Android, MANAGE_EXTERNAL_STORAGE)
      external_gateway.dart - шлюз к папкам: Io / Fake реализации, ExternalEntry
      external_open_result.dart - результат открытия системной программой: причины и текст ошибки
      external_open_settings.dart - текст списка расширений: строки/«;»/комментарии «-», разбор в набор
      external_ref.dart - ссылка «алиас/подпапка» (код 21)
      file_fingerprint.dart - отпечаток файла: размер + SHA-256 головы 64 КБ
      files_state_store.dart - состояние внешних файлов (идентичность — отпечаток): позиция чтения, рейтинг, название/описание
      system_open.dart - открытие файла программой системы по умолчанию: диспетчер платформ
      system_open_android.dart - Android: ACTION_VIEW через FileProvider (MethodChannel)
      system_open_windows.dart - Windows: ShellExecuteW + проверка ассоциации (dart:ffi)
    files/
      favorites.dart - избранное
    habit/
      habit_bars.dart - бакеты диаграммы «История»
      habit_config.dart - модель привычки, JSON-кодек, computeScore, heatmap
      habit_entries.dart - вычисленные записи (интервалы «да»)
      habit_frequency.dart - частота по дням недели
      habit_overview.dart - данные блока «Обзор»
      habit_score.dart - сила скользящим окном, «сегодня», бакеты «Результата»
      habit_streaks.dart - лучшие серии
      habit_target.dart - блок «Цель» (числовая привычка)
      habit_text.dart - краткий текст-описание привычки
    hotkey/
      hotkey_binding.dart - описание привязки
      hotkey_capture.dart - захват комбинации
      hotkey_registrar.dart - регистрация глобальных хоткеев (Windows)
    id/
      id_codec.dart - UUID v7 (16 байт) + base32 (26 знаков)
    media/
      media_attachments.dart - вложения-медиа заметки
      media_cache.dart - дисковый кэш тумбнейлов (корзины ширины, JPEG, авто-LRU, снос тумбнейлов файла под новую обложку)
      media_custom_previews.dart - обложки видео из текущего кадра: JPEG в папке приложения, ключ — абсолютный путь файла
      media_dimensions.dart - пропорции картинки по голове файла (PNG/JPEG/WebP/GIF) + кэш на сеанс
      media_gallery.dart - модель галереи
      media_kit_playback_engine.dart - движок плеера на media_kit: Player, видеовыход, громкость в процентах, снимок кадра для обложки
      media_pdf_layout.dart - чистая геометрия экрана PDF: ширина/высота страницы, границы и шаги зума, координаты страниц, видимая страница
      media_pdf_source.dart - страницы PDF для просмотра (pdfx): открытие документа, размеры страниц, рендер страницы в PNG, очередь рендера
      media_playback_controller.dart - общий контроллер плеера (видео и аудио): плейлист, перемотка без очереди (последняя цель), показ кадра, громкость
      media_player_gestures.dart - чистые функции жестов плеера: половина экрана, ось свайпа, двойной тап, сдвиг перемотки, уровень громкости/яркости
      media_preview.dart - модель превью
      media_screen_brightness.dart - настоящая яркость экрана для жеста яркости (screen_brightness), с возвратом системной
      media_system_volume.dart - системная громкость плееров (volume_controller): уровень, сеанс с возвратом при выходе
      media_thumb_frames.dart - кадр-обложка видео (media_kit) и первая страница PDF (pdfx)
      media_thumb_source.dart - источник миниатюр, корзины ширины тумбнейла + правила превью по типу (не-медиа вложения — тип file с подписью)
      media_types.dart - типы медиа (картинка, видео, аудио, PDF) + file — файл без превью
      media_video_start.dart - режим запуска видео (media.videoStartMode): по умолчанию/в окне/на весь экран, правило платформы и коды settings
    reader/
      reader_geometry.dart - чистая геометрия листания: шаг страницы с панелью и без
      reader_settings.dart - настройки читалки
    recurrence/
      rule.dart - модель правил повтора + JSON-кодек
      rule_text.dart - русское читаемое описание правила
    review/
      review_filter.dart - настройки фильтра списка обзоров: JSON в settings, кратности неделя/месяц/год, дни до/после, галочка «По сроку «Прогноз»»
      review_forecast.dart - блок «Прогноз»: модель, JSON-кодек, просрочка срока, проверка значения
    timer/
      task_timer.dart - настройки секундомера/таймера задачи: JSON (код 30), формат HH:MM:SS, клампы
      timer_sound.dart - системный звук завершения таймера (Windows alert, Android platform channel)
    view/
      task_default_action.dart - «Действие по умолчанию» задачи (код 36): значение и разбор
      view_elements.dart - реестр элементов вида (ViewRegistry)
      view_resolver.dart - задача → настройка → дефолт
      view_store.dart - отклонения настроек вида
      visibility_filter.dart - фильтр видимости строк
  state/
    app_font_settings.dart - настройка «Шрифт программы» (settings appearance.font) + провайдер
    app_state.dart - провайдеры, AppStateData, AppState (Notifier); показ обзоров (review.mode) независимо от калькулятора
    backup_settings.dart - настройки бэкапа
    batch_create_hotkey_controller.dart - контроллер хоткея «массовое создание»
    batch_create_hotkey_wiring.dart - связывание хоткея с UI
    batch_create_state.dart - состояние диалога массового создания
    calendar_providers.dart - снимок слоёв календаря и высот строки списка для UI
    external_open_settings.dart - текст расширений внешнего открытия (сырой текст) + провайдер открывателя
    external_tree.dart - сеансовое виртуальное дерево внешних папок
    media_providers.dart - провайдеры медиа (кэш открывается с лимитом из настроек, там же задаётся папка обложек)
    media_settings.dart - настройки медиа (превью, галерея, лимит кэша, режим запуска видео)
    reader_settings.dart - состояние настроек читалки
    task_timers.dart - живой отсчёт таймеров задач: общий тикер, пуск/пауза/сброс, звук завершения
    timer_quick_visibility.dart - принудительно видимые таймеры в дереве (сеанс)
  ui/
    appearance.dart - все цвета, размеры и основной шрифт программы (AppAppearance)
    aliases_screen.dart - экран «Алиасы внешних папок»
    appearance.dart - см. выше
    backup_screen.dart - экран резервных копий
    batch_create_dialog.dart - диалог «Добавить список задач»
    book_row.dart - строка-«книга» в списке
    book_settings_body.dart - тело настроек книги
    calculator_dialog.dart - окно калькулятора: строка выражения, ответ крупным шрифтом, клавиши набора (в т.ч. «C» — сброс), тап по ответу копирует и показывает плашку о копировании, удержание 2 с на поле ввода включает обзоры
    common_controls.dart - общие контролы (SectionLabel, SegmentChip, …)
    create_location.dart - модель «куда добавить» + shortTaskTitle
    directory_picker_dialog.dart - диалог выбора папки
    drag_controller.dart - дирижёр перетаскивания
    drawing_screen.dart - полный экран рисунка (холст markdraw)
    drawing_tools.dart - набор инструментов рисования по умолчанию
    drop_planner.dart - план дропа (DropPlan, planDrop) + порядок всех живых братьев (SiblingOrder)
    editor_screen.dart - полный редактор задачи
    external_folder_block.dart - блок «Папка» в редакторе
    external_open_action.dart - единое правило «открыть внешней программой, если расширение в списке»
    external_open_settings_section.dart - секция «Внешнее открытие»: текстовый блок расширений и подсказки формата
    external_row.dart - виртуальные строки внешней папки
    file_props_screen.dart - экран свойств любого файла: название, описание, звёзды, «Открыть» (список внешнего открытия важнее)
    habit_bars.dart - секция «История»
    habit_block.dart - блок «Привычка» в редакторе
    habit_frequency.dart - секция «Частота»
    habit_history.dart - секция «Календарь» + общие хелперы отметок
    habit_overview.dart - секция «Обзор»
    habit_ring.dart - кольцо силы привычки
    habit_score.dart - секция «Результат»
    habit_streaks.dart - секция «Лучшие серии»
    habit_target.dart - секция «Цель»
    home_screen.dart - главный экран (шапка, список, панель, клавиатура); кнопки калькулятора и обзора рядом, независимы
    hotkey_capture_dialog.dart - диалог захвата хоткея
    node_picker_dialog.dart - диалог «куда добавить»
    reader_screen.dart - читалка
    recurrence_block.dart - блок «Повтор»
    review_editor_history.dart - локальная отмена/повтор редактора обзора: снимки черновика (дата, тип, блоки, выделение, признак «выделен»), две стопки
    review_editor_screen.dart - полный редактор обзора: дата и тип, блоки (правка на месте с фокусом, заголовки разделов, «Прогноз» с двумя текстами/сроком/процентом, кружки «выделен», DnD долгим нажатием с тенью, клавиатура), кнопка «Саммари», своя отмена/повтор и выход без сохранения; удержание на нижней панели — сохранить и спрятать обзоры
    review_filter_dialog.dart - диалог фильтра списка обзоров: типы галочками, «Неделя»/«Месяц»/«Год», дней до/после, «По сроку «Прогноз»», «Фильтр включен»
    review_forecast_block.dart - блок «Прогноз» в редакторе и карточке: вид (тексты/срок/процент, линия, коралловый просроченный срок) и правка всех полей
    review_headings_screen.dart - экран настройки заголовков обзоров: добавление, переименование, порядок, удаление (занятые в обзорах запрещены)
    review_preview.dart - содержимое карточки обзора в списке: разделы по ближайшему заголовку выше, только выделенные блоки (в т.ч. «Прогноз»), вид как в редакторе без кружков
    review_summary.dart - чистая сборка «Саммари»: порядок источников (дата, тип, заголовки), префикс даты у текста, вставка к заголовкам
    review_summary_dialog.dart - диалог «Саммари»: диапазон дат, типы галочками, проверки и «Собрать»
    review_types_section.dart - секция «Обзоры» в настройках: переименование и порядок
    reviews_screen.dart - экран «Обзор»: карточки обзоров (шапка «дата тип» + выделенное содержимое), кнопка фильтра в шапке, выделение, удаление; удержание на нижней панели прячет обзоры
    roster.dart - карта прямоугольников строк (для драга)
    screen_chrome.dart - общие шапка/разделитель/нижняя панель экранов; пустое место панели с удержанием 1 с (спрятать обзоры)
    settings_screen.dart - «Настройки → Вид» (строка «Кнопка калькулятора»; обзоры здесь не включаются)
    splash_gate.dart - экран-заставка / гейт запуска
    swimcat_splash_logo.dart - логотип на сплэше
    task_quick_action.dart - кнопка быстрого действия в нижней панели главного экрана
    task_row.dart - строка списка (закреплённый рисунок, медиа) + мини-история привычки
    timer/
      task_timer_block.dart - секция «Таймер» в настройках задачи: режим, поля HH/MM/SS, кнопки
      task_timer_controls.dart - табло HH:MM:SS с миганием и кнопки-иконки пуск/пауза/сброс
      task_timer_row.dart - таймер в строке списка: табло и кнопки без настроек
    windows_tray.dart - иконка в системном трее (Windows)
    calendar/
      calendar_color_picker.dart - свой выбор цвета слоя: свотч «без цвета» + палитра по роли (текст / фон), без hex
      calendar_grid.dart - сетка календаря: weekly/monthly (линии и внешняя рамка — один раз), шапка дней недели, рамка «сегодня» поверх, значки поверх даты, навигация ↑/●/↓
      calendar_icons.dart - набор иконок значков слоя
      calendar_layer_screen.dart - экран слоя: стиль, импорт/экспорт, превью
      calendar_settings_section.dart - секция «Календари» настроек программы + высоты строки
      task_calendar_block.dart - секция «Календарь» в настройках задачи
      task_calendar_row.dart - календарь в строке списка (ниже остальных свойств)
    files/
      files_block.dart - блок «Папка» редактора: файловый менеджер + галерея на весь экран
      file_manager_screen.dart - экран файлового менеджера (активная панель)
      file_panel.dart - панель менеджера: алиасы, скрепка файла, выделение файла, звёзды файлов, путь со скрепкой «Галереи»
      folder_path_bar.dart - путь «алиас / папка / …»: кликабельные сегменты + скрепка «Галереи»
    keyboard/
      editing_shortcuts.dart - Esc в правке
      list_actions_shortcuts.dart - команды над строкой
      list_navigation.dart - движение выделения
    media/
      justified_preview.dart - превью строки списка: раскладка по фактическим пропорциям картинок, без обрезки
      drawing_preview_row.dart - превью закреплённого рисунка в строке списка: PNG из сцены, восстановление кэша
      media_attachments_block.dart - секция «Закреплено» в задаче (подписи названий из свойств)
      media_audio_screen.dart - экран аудиоплеера: полоса прогресса, пуск/пауза, пред./след., время, плейлист аудио набора, системная громкость свайпом
      media_fullscreen_screen.dart - полноэкранный просмотр картинок: чёрный фон, жесты (трети/свайп/зум/колесо), панель со звёздами, скрепкой и свойствами; видео, аудио и PDF уходят в свои экраны
      media_gallery_screen.dart - галерея на весь экран: сетка квадратов, папки, путь со скрепкой «Галереи», скрепки файлов
      media_grid.dart - сетка медиа
      media_pdf_screen.dart - просмотр PDF: страницы вниз с прокруткой и зумом (кнопки, щипок, «по ширине»), подпись «стр. X / Y», переключение файлов набора
      media_preview_row.dart - строка превью (закреплённые файлы любого типа, названия из свойств)
      media_player_level_overlay.dart - оверлей уровня громкости/яркости в видеоплеере: процент, вертикальная полоса, значок
      media_player_panel.dart - общие части панели плеера (видео и аудио): подпись времени «мм:сс», полоса прогресса, кнопка-значок
      media_settings_section.dart - секция настроек медиа (превью, галерея, кэш, режим запуска видео)
      media_thumb.dart - миниатюра (корзины ширины, JPEG в изоляте, догенерация следующим тиком event loop, фактическая пропорция для раскладки, подпись файла без превью, обложка видео от человека важнее кадра)
      media_video_screen.dart - полноэкранный видеоплеер: полоса прогресса, пуск/пауза, пред./след., перемотка без очереди, автоскрытие панели без плашки, полный экран (Windows/Android) и режим запуска из настроек, системная громкость и яркость с оверлеями, двойной тап ±10 с, кнопка «превью из кадра» на паузе

test/
  # Зеркалит lib/ по путям. Назначение - из имени файла.
  # Читай только те, что нужны задаче.
  core/ … (backup/, db/, external/, files/, habit/, hotkey/, id/, media/, reader/, recurrence/, view/)
  state/ …
  ui/ …

pubspec.yaml - зависимости, ассеты и шрифты (читать при работе с пакетами/ресурсами)