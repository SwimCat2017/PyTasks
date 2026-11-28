// ─────────────────────────────────────────────────────────────────────────
// appearance.dart — внешность по умолчанию: цвета, размеры, отступы
//
// Дефолты в коде (согласовано): чёрно-белый интерфейс, мелкие шрифт и
// иконки, минимальный вертикальный отступ строки 0.5.
// В шаге 4 каждая константа станет настройкой программы.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:flutter/material.dart';

class AppAppearance {
  AppAppearance._(); // экземпляр не нужен — только константы

  // ── Цвета (черно-белые по умолчанию) ───────────────────────────────────
  static const Color background = Color(0xFFFFFFFF); // белый фон
  static const Color textPrimary = Color(0xDD000000); // почти чёрный текст
  static const Color textSecondary = Color(0x89000000); // серый: текст заметки
  static const Color selection = Color(0x1F000000); // подсветка выделения
  static const Color accent = Color(0xFF000000); // иконки, чекбокс, FAB

  // — Привычка: клетки ленты истории (habit_history.dart, UI_RULES §3) —

  /// «Выполнено» (boolean «да» / числовое ≥ цели) — насыщенная заливка.
  static Color get habitCellDoneFill => const Color(0xFF000000);

  /// Цифра дня на насыщенной заливке.
  static Color get habitCellDoneText => const Color(0xFFFFFFFF);

  /// «Частично выполнено» (числовое, 0 < значение < цели) — бледнее.
  static Color get habitCellPartialFill =>
      const Color(0xFF000000).withValues(alpha: 0.45);

  /// День в периоде действия без отметки — ещё бледнее.
  static Color get habitCellMissedFill =>
      const Color(0xFF000000).withValues(alpha: 0.15);

  /// «Пропуск» и дни вне периода — прозрачный фон.
  static Color get habitCellIdleFill => const Color(0x00000000);

  /// Размеры ленты истории: клетка, шаг (клетка + зазор 2),
  /// высота ряда подписей месяцев.
  static const double habitCellSize = 24;
  static const double habitCellPitch = 26;
  static const double habitMonthLabelHeight = 14;

  // — Привычка: столбчатая диаграмма «История» (habit_bars.dart) —

  /// Заливка столбика диаграммы прогресса.
  static Color get habitBarFill => const Color(0xFF000000);

  /// Ширина столбика.
  static const double habitBarWidth = 16;

  /// Зазор вокруг столбика с каждой стороны (шаг = ширина + 2 зазора).
  static const double habitBarMargin = 3;

  /// Высота диаграммы: подписи значений + столбики + ось.
  static const double habitBarChartHeight = 160;

  // — Привычка: частота по дням недели (habit_frequency.dart) —

  /// Клетка кружка частоты: максимальный радиус = клетка × 0.3
  /// (отступ 20% с каждой стороны — как в Loop Habit Tracker).
  static const double habitFreqCellSize = 20;

  /// Шаг столбца-месяца и строки-дня недели сетки частоты.
  static const double habitFreqPitch = 24;

  /// Высота ряда подписей месяцев под сеткой частоты.
  static const double habitFreqLabelHeight = 14;

  /// Заливка кружка частоты — четыре уровня прозрачности чёрного по
  /// доле выполнения (серый = полупрозрачный чёрный, UI_RULES §2).
  static Color get habitFreqDotFill0 =>
      const Color(0xFF000000).withValues(alpha: 0.15);

  static Color get habitFreqDotFill1 =>
      const Color(0xFF000000).withValues(alpha: 0.40);

  static Color get habitFreqDotFill2 =>
      const Color(0xFF000000).withValues(alpha: 0.70);

  /// Полный кружок (доля ~1) — насыщенный чёрный.
  static Color get habitFreqDotFill3 => const Color(0xFF000000);

  // — Привычка: лучшие серии (habit_streaks.dart) —

  /// Высота одной строки-серии в блоке «Лучшие серии».
  static const double habitStreakRowHeight = 22;

  /// Скругление полосы серии.
  static const double habitStreakBarRadius = 2;

  /// Заливка полосы серии — четыре уровня прозрачности чёрного по
  /// доле длины от максимума списка (пороги как в Loop Habit Tracker:
  /// доля ≥ 0.5 / ≥ 0.8 / = 1).
  static Color get habitStreakBarFill0 =>
      const Color(0xFF000000).withValues(alpha: 0.15);

  static Color get habitStreakBarFill1 =>
      const Color(0xFF000000).withValues(alpha: 0.40);

  static Color get habitStreakBarFill2 =>
      const Color(0xFF000000).withValues(alpha: 0.70);

  /// Полная полоса (доля = 1) — насыщенный чёрный.
    static Color get habitStreakBarFill3 => const Color(0xFF000000);

  // — Привычка: график силы «Результат» (habit_score.dart) —

  /// Высота графика «Результата»: сетка + линия + две строки оси.
  static const double habitScoreChartHeight = 160;

  /// Шаг столбца графика (место под точку и подписи оси).
  static const double habitScoreColumnPitch = 34;

  /// Диаметр чёрного кружка-маркера точки.
  static const double habitScoreMarkerOuter = 12;

  /// Диаметр белой серединки маркера (кольцо толщиной 2).
  static const double habitScoreMarkerInner = 8;

  /// Толщина линии графика.
  static const double habitScoreLineStroke = 2;

  /// Толщина линий сетки процентов.
  static const double habitScoreGridStroke = 0.5;

  /// Линии сетки (уровни 0–100 %) — бледный чёрный.
  static Color get habitScoreGridColor =>
      const Color(0xFF000000).withValues(alpha: 0.15);

  /// Линия графика и маркер — насыщенный чёрный.
  static Color get habitScoreGraphColor => const Color(0xFF000000);

  /// Белая серединка маркера (кольцо на линии).
  static Color get habitScoreMarkerHole => const Color(0xFFFFFFFF);

  // — Привычка: блок «Обзор» (habit_overview.dart, булева) —

  /// Диаметр кольца силы в «Обзоре» (дуга = сила сегодня).
  static const double habitOverviewRingSize = 30;

  /// Ширина колонки кольца (воздух вокруг кольца в строке статистики).
  static const double habitOverviewRingBox = 44;

  // — Привычка: блок «Цель» (habit_target.dart, числовая) —

  /// Высота полосы «сделано / осталось».
  static const double habitTargetBarHeight = 18;

  /// Скругление полосы (как у полос серий).
  static const double habitTargetBarRadius = 2;

  /// Минимальная ширина выполненной части: доля > 0, но тоньше —
  /// показать хотя бы скруглённый штрих (как 2×round в Loop).
  static const double habitTargetBarMinFill = 4;

  /// Ширина колонки подписи периода («Сегодня» … «Год»).
  static const double habitTargetLabelWidth = 64;

  /// Зазор между строками-периодами.
  static const double habitTargetRowGap = 4;

  /// Горизонтальный отступ текста от краёв своей части полосы.
  static const double habitTargetTextPad = 6;

  /// Заливка выполненной части полосы.
  static Color get habitTargetFill => const Color(0xFF000000);

  /// Дорожка полосы — несделанная часть.
  static Color get habitTargetTrackFill =>
      const Color(0xFF000000).withValues(alpha: 0.15);

  /// Число сделанного — белым на чёрной части.
  static const Color habitTargetDoneText = Color(0xFFFFFFFF);

  /// Число остатка — серым на дорожке.
  static const Color habitTargetRemainText = Color(0x89000000);

  // — Блок «Дальние»: скрывать подзадачи дальше N дней (editor_screen) —

  /// Ширина поля числа дней.
  static const double farDaysFieldWidth = 44;

  // — Правило «Дальние»: глаз в строке списка (task_row.dart) —

  /// Активное правило (глаз зачёркнут, подзадачи прячутся) — темнее.
  static Color get farEyeActive =>
      const Color(0xFF000000).withValues(alpha: 0.54);

  /// Выключенное правило (обычный глаз) — бледнее.
  static Color get farEyeIdle =>
      const Color(0xFF000000).withValues(alpha: 0.26);

  /// Размер иконки глаза.
  static const double farEyeIconSize = 14;

  // — Рисунок в заметке (drawing_block.dart, editor_screen) —

  /// Высота блока «Рисунок» в редакторе: панель инструментов markdraw
  /// плюс холст одним куском.
  static const double drawingPreviewHeight = 340; // превьюшка рисунка в редакторе, px

  /// Высота превьюшки закреплённого рисунка в строке списка (как у
  /// медиа-превью): строка не разрастается, картинка вписывается целиком.
  static const double drawingRowPreviewHeight = 60;

  // — Медиа: превью в строке списка (Phase 1B, media_preview_row.dart) —

  /// Цвет-заглушка под тумбнейл: пока картинка грузится/генерится,
  /// на её месте — светлый полупрозрачный чёрный (серый по §2 UI_RULES).
  static Color get mediaThumbPlaceholder =>
      const Color(0xFF000000).withValues(alpha: 0.08);

  /// Толщина тонкой рамки вокруг ячейки превью (как у заметок в редакторе).
  static const double mediaThumbBorderWidth = 0.5;

  /// Скругление ячейки превью.
  static const double mediaThumbRadius = 3;

  /// Зазор между ячейками сетки превью и минимальный зазор в превью
  /// строки списка (между картинками по горизонтали и между строками —
  /// меньше нельзя, картинки сливаются).
  static const double mediaPreviewGap = 2;

  /// Размер иконки-заглушки (для видео/аудио и битых файлов) внутри ячейки.
  static const double mediaThumbIconSize = 14;

  /// Иконка файла без превью в ячейке: доля меньшей стороны ячейки
  /// (почти треть). В ячейке файла — в левом верхнем углу.
  static const double mediaThumbFallbackIconFactor = 0.33;

  /// Базовый кегль подписи файла без превью — при опорной стороне ячейки
  /// [mediaThumbFallbackLabelBaseSide]. От него считается кегль в ячейке:
  /// ячейка крупнее — шрифт больше, мельче — меньше.
  static const double mediaThumbFallbackLabelBaseFontSize = 10;

  /// Сторона ячейки (px), для которой базовый кегль берётся как есть.
  static const double mediaThumbFallbackLabelBaseSide = 60;

  /// Пределы кегля подписи: ниже/выше не уходим даже в крайних ячейках.
  /// Верхний предел с запасом на крупное превью (до 200 px): 10 × 200/60
  /// ≈ 33 px.
  static const double mediaThumbFallbackLabelMinFontSize = 6;
  static const double mediaThumbFallbackLabelMaxFontSize = 40;

  /// Подпись файла без превью: чёрная, переносится по словам.
  /// Не влезла — обрезается по краю ячейки (без ошибки переполнения).
  /// Кегль считается через [mediaThumbFallbackLabelFontSizeFor].
  static const TextStyle mediaThumbFallbackLabelStyle = TextStyle(
    fontSize: mediaThumbFallbackLabelBaseFontSize,
    color: textPrimary,
    height: 1.05,
  );

  /// Кегль подписи по меньшей стороне ячейки: базовый кегль ×
  /// (сторона / опорная сторона), в пределах min..max.
  static double mediaThumbFallbackLabelFontSizeFor(double side) {
    if (!side.isFinite || side <= 0) {
      return mediaThumbFallbackLabelBaseFontSize;
    }
    final size = mediaThumbFallbackLabelBaseFontSize *
        side /
        mediaThumbFallbackLabelBaseSide;
    return size
        .clamp(
          mediaThumbFallbackLabelMinFontSize,
          mediaThumbFallbackLabelMaxFontSize,
        )
        .toDouble();
  }

  /// Поле подписи от левого верхнего края ячейки.
  static const double mediaThumbFallbackLabelInset = 2;

  /// Зазор между иконкой файла и названием под ней.
  static const double mediaThumbFallbackIconLabelGap = 2;

  /// Отступ превью от текста строки (сверху), px.
  static const double mediaPreviewTopGap = 2;

  // — Скрепка «Закрепить» (file_panel.dart, media_gallery_screen.dart) —

  /// Угол закреплённой скрепки: 45° по часовой стрелке (согласовано в
  /// фазе 1 медиа-плана). Откреплённая — вертикально (угол 0).
  static const double pinPinnedAngle = math.pi / 4;

  /// Скрепка «не закреплено» на белом фоне — бледная (была обычная
  /// серая textSecondary: на плотных строках читалась как активная).
  static Color get pinIdle =>
      const Color(0xFF000000).withValues(alpha: 0.26);

  // — Тень иконки поверх тумбнейла (скрепка галереи, крестик «Закреплено») —

  /// Цвет заблюренной копии значка — тень под чёткой иконкой. Размывается
  /// САМ значок (`Icon.shadows`), а не фон под плашкой: получается тень,
  /// которая делает иконку читаемой на любой фотографии.
  static Color get mediaOverlayShadow =>
      const Color(0xFF000000).withValues(alpha: 0.65);

  /// Радиус размытия копии-тени (px, `Shadow.blurRadius`).
  static const double mediaOverlayShadowBlur = 4;

  /// Отступы значков от верхних углов ячейки галереи (px): сверху 4,
  /// по бокам 8 — у правого края рисуется ползунок прокрутки, и скрепка
  /// не должна пересекаться с его полосой захвата. Значок папки — то же
  /// зеркально слева.
  static const double mediaOverlayInsetTop = 4;
  static const double mediaOverlayInsetSide = 8;

  /// Чёткая иконка поверх тени — белая: действие
  /// «закреплено» / «убрать».
  static Color get mediaOverlayIcon => const Color(0xFFFFFFFF);

  /// Чёткая иконка «не закреплено» — бледно-серая (полупрозрачный
  /// белый; серый на снимке = тот же принцип UI_RULES §2).
  static Color get mediaOverlayIconIdle =>
      const Color(0xFFFFFFFF).withValues(alpha: 0.55);

  /// Плашка подписи «папка» под обложкой подпапки: почти белая
  /// (полупрозрачный белый), текст поверх — чёрный (§2 UI_RULES).
  static Color get mediaOverlayPlate =>
      const Color(0xFFFFFFFF).withValues(alpha: 0.80);

  // ── Шрифт программы ────────────────────────────────────────────────────

  /// TikTok Sans (assets/fonts, подключён в pubspec) — шрифт программы по
  /// умолчанию.
  static const String tiktokSansFontFamily = 'TikTokSans';

  /// Literata — второй вариант основного шрифта (был шрифтом программы по
  /// умолчанию до появления TikTok Sans).
  static const String literataFontFamily = 'Literata';

  /// Golos Text — третий вариант основного шрифта (был шрифтом программы
  /// до появления выбора).
  static const String golosTextFontFamily = 'GolosText';

  /// Шрифт программы по умолчанию — [tiktokSansFontFamily]. Живой выбор
  /// хранится в настройках (AppFont в core/appearance/app_font.dart,
  /// state/app_font_settings.dart); шрифт темы ставит main.dart. Шрифт
  /// наследует любой текст, который не задаёт СВОЙ шрифт явно. Явные
  /// исключения: табло таймера — [timerFontFamily] (RobotoMono), книга —
  /// [readerFontFamily] (serif), холст рисунка — свои шрифты markdraw.
  /// Текст, рисуемый TextPainter, шрифт темы не наследует — ему шрифт
  /// передаётся явно (см. секции привычек).
  static const String appFontFamily = tiktokSansFontFamily;

  // ── Размеры (мелкие по умолчанию) ──────────────────────────────────────
  static const double titleFontSize = 13;
  static const double previewFontSize = 11;
  static const double appBarFontSize = 13;
  static const double iconSize = 18;

  /// Вертикальный отступ строки сверху и снизу. По договорённости — 0.5.
  static const double rowVerticalPadding = 0.5;

  /// Ширина одного уровня вложенности (отступ детей).
  static const double indentPerDepth = 24;

  /// Порог адаптива файлового менеджера (FileManagerScreen): при
  /// ширине >= этого значения — две панели рядом; иначе одна панель
  /// со свайпом между левой и правой.
  static const double adaptiveTwoPanelWidth = 700;

  /// Высота блока «Файлы» в редакторе задачи: одна или две панели
  /// менеджера одним куском, внутри своя прокрутка.
  static const double filesBlockHeight = 320;

  /// Высота шапки панели менеджера (навигация: домой/вверх, путь, якорь)
  /// — она же и в полноэкранной галерее.
  static const double filePanelHeaderHeight = 36;

  /// Размер скрепки слева от сегмента пути (у папки-«Галереи»):
  /// маленький, чтобы не спорить с текстом пути и не двигать строку.
  static const double anchorPathIconSize = 11;

  // — Галереи: сетка на весь экран —

  /// Сторона квадрата ячейки галереи: (ширина − зазоры) / cols (квадраты
  /// сетки без обрезки по высоте). Невалидная ширина — 1: экран всё равно
  /// не должен падать.
  static double mediaGallerySquare({required double width, required int cols}) {
    final n = cols <= 0 ? 1 : cols;
    if (!width.isFinite || width <= 0) return 1;
    final side = (width - mediaPreviewGap * (n - 1)) / n;
    return side < 1 ? 1 : side;
  }

  /// Минимальная сторона ячейки полноэкранной галереи: число колонок
  /// считается от ширины экрана (на телефоне 2–3, на мониторе — сколько
  /// влезет). Ячейка — квадрат с обрезкой.
  static const double mediaGalleryCell = 120;

  /// Высота шапки главного экрана (ряд кнопок). Раньше был литерал 34
  /// в home_screen; вынесен сюда по правилу «новый размер = новый
  /// геттер» — тест навигации/шапки тоже хочет знать это число.
  static const double appHeaderHeight = 34;

  /// Сторона кнопки-иконки шапки и нижней панели (30×30). Отсюда же
  /// берётся «пустое место на ширину кнопки» в шапке редактора обзора.
  static const double iconButtonSize = 30;

  // — Калькулятор (ui/calculator_dialog.dart) —

  /// Ширина окна калькулятора: строка ввода, ответ и клавиатура под ним.
  static const double calculatorWidth = 340;

  /// Размер шрифта ответа — заметно крупнее основного текста (ТЗ).
  static const double calculatorResultFontSize = 22;

  /// Высота клавиши набора: под палец, с запасом над строкой текста.
  static const double calculatorKeyHeight = 32;

  /// Зазор между клавишами (и по горизонтали, и по вертикали).
  static const double calculatorKeyGap = 4;

  /// Шрифт подписи клавиши: крупнее обычного текста — так подпись
  /// читается под пальцем.
  static const double calculatorKeyFontSize = 16;

  /// Высота полосы сообщения о копировании: место занято всегда —
  /// окно не прыгает при появлении и исчезновении плашки.
  static const double calculatorToastHeight = 18;

  /// Сколько держится плашка «Результат скопирован в буфер».
  static const Duration calculatorToastDuration = Duration(seconds: 2);

  /// Удержание на поле ввода, включающее обзоры (ТЗ — 2 секунды).
  static const Duration calculatorReviewsHold = Duration(seconds: 2);

  // — Таймер/секундомер задачи (task_timer_block.dart, task_timer_row.dart) —

  /// Размер шрифта табло времени — 20 sp (ТЗ).
  static const double timerFontSize = 20;

  /// Цвет цифр табло — чёрный (ТЗ). Живёт здесь по правилу UI_RULES:
  /// в виджетах литералов цветов нет.
  static const Color timerText = Color(0xFF000000);

  /// Моноширинный шрифт табло — СВОЙ файл (assets/fonts, подключён в
  /// pubspec): системные моноширинные у Windows и Android разного
  /// начертания и ширины знаков, поэтому табло выглядело по-разному, а на
  /// Android при нехватке ширины наезжало на привычки. Fallback —
  /// страховка на случай недоступного ассета.
  static const String timerFontFamily = 'RobotoMono';
  static const List<String> timerFontFamilyFallback = <String>[
    'Consolas',
    'Courier New',
    'monospace',
  ];

  /// Период одного ПОЛНОГО цикла мигания: 500 мс = два мерцания в
  /// секунду (ТЗ). AnimationController работает полупериодом (250 мс) с
  /// repeat(reverse: true): 250 мс затухание + 250 мс появление.
  static const Duration timerBlinkPeriod = Duration(milliseconds: 500);

  /// Готовый стиль цифр табло: моноширинный, 20 sp, чёрный, табличные
  /// цифры (ширина не «пляшет» при смене значения).
  static TextStyle timerTextStyle() => const TextStyle(
    fontSize: timerFontSize,
    color: timerText,
    fontFamily: timerFontFamily,
    fontFamilyFallback: timerFontFamilyFallback,
    fontFeatures: [FontFeature.tabularFigures()],
    height: 1.15,
  );

  // ── Готовые стили ───────────────────────────────────────────────────────

  /// Стиль заголовка. Зачёркивается, только если задача выполнена И чекбокс
  /// виден: скрытый чекбокс не должен «выдавать» состояние (решение ваше).
  static TextStyle titleStyle() => TextStyle(
    fontSize: titleFontSize,
    color: textPrimary,
    height: 1.25,
  );

  /// Стиль текста заметки в списке.
  static const TextStyle previewStyle = TextStyle(
    fontSize: previewFontSize,
    color: textSecondary,
    height: 1.2,
  );

  // ── Перетаскивание (шаг 3б) ────────────────────────────────────────────

  /// Сколько пикселей надо «протащить» после долгого нажатия (или сдвига),
  /// чтобы драг считался начавшимся.
  static const double dragStartSlop = 12;

  /// Тень поднятого (перетаскиваемого) блока обзора: полупрозрачная
  /// чёрная, с размытием и сдвигом вниз — блок «отрывается» от списка,
  /// и видно, что перетаскивание уже началось (даже без сдвига пальца).
  static Color get dragShadowColor =>
      const Color(0xFF000000).withValues(alpha: 0.28);
  static const double dragShadowBlur = 7;
  static const Offset dragShadowOffset = Offset(0, 2);

  /// Полоса автопрокрутки у края списка: ближе — список едет.
  static const double autoScrollEdge = 64;

  /// Максимальная скорость автопрокрутки (пикселей в кадр при 60fps).
  static const double autoScrollMaxSpeed = 18;

  /// Высота фиктивного гэпа внизу списка при перетаскивании (~1,5 строки):
  /// прицел в него (или ниже — «растяжимый хвост») ставит задачу в конец;
  /// со сдвигом вправо — делает её ребёнком последней строки.
  static const double dropGapHeight = 56;

  // ── Мини-переключатель (экран настроек) ────────────────────────────────

  /// Полный размер мини-свитча (трек с бегунком). Подобрано на ощупь
  /// (запрос: «примерно 30×16, потом +30%»).
  static const double miniSwitchWidth = 39;
  static const double miniSwitchHeight = 21;

  /// Радиус бегунка.
  static const double miniSwitchThumb = 8;

  /// Зона нажатия вокруг свитча — щедрее картинки (принцип драга:
  /// «зона попадания ≠ визуальный размер»).
  static const double miniSwitchTapSize = 44;

  /// Толщина рамки трека.
  static const double miniSwitchBorderWidth = 1.5;

  // ── Читалка (reader_screen.dart, book_row.dart) ────────────────────────

  /// Семейство шрифта книги — как в старом проекте (serif). РАЗМЕР —
  /// настройка «Читалка» (дефолт 16 задан в ReaderPrefs, core).
  static const String readerFontFamily = 'serif';

  /// Межстрочный множитель книги — как в старом проекте.
  static const double readerLineHeight = 1.5;

  /// Поля текста книги: по горизонтали 8, по вертикали 10 (как в старом).
  static const double readerPaddingH = 8;
  static const double readerPaddingV = 10;

  // (Старая константа readerBionicFactor = 0.4 удалена: сила бионики
  // теперь живёт в ReaderSettings.bionicFactor — 0..90, шаг 5.
  // Дефолт — AppAppearance.readerBionicFactorDefault в блоке «Бионика»
  // ниже. Живое значение читает reader_screen через readerSettingsProvider.)

  /// Фон панели читалки и стрелки «назад» — полупрозрачный чёрный
  /// (в старом проекте 0xBB000000; серый = полупрозрачный чёрный, §2).
  static Color get readerOverlayColor =>
      const Color(0xFF000000).withValues(alpha: 0.73);

  /// Текст и залитые звёзды на панели — белый.
  static Color get readerOverlayText => const Color(0xFFFFFFFF);

  /// Пустые звёзды и дорожка слайдера на панели — полупрозрачный белый.
  static Color get readerOverlayTextDim =>
      const Color(0xFFFFFFFF).withValues(alpha: 0.38);

  // — Полноэкранный просмотр медиа (media_fullscreen_screen.dart) —
  //
  // Чёрный экран просмотра: фото смотрится на чёрном, белый фон его
  // «выцветает» (решение 10 плана медиа). Значки и текст — светлые,
  // чтобы читаться на любом снимке.

  /// Фон экрана просмотра и его нижней панели.
  static Color get mediaViewerBackground => const Color(0xFF000000);

  /// Светлый текст на чёрном (имя файла).
  static Color get mediaViewerText => const Color(0xFFFFFFFF);

  /// Активный светлый значок: стрелка «назад», свойства, закреплённая
  /// скрепка, залитые звёзды.
  static Color get mediaViewerIcon => const Color(0xFFFFFFFF);

  /// Неактивный светлый значок: счётчик «N / M», свободная скрепка,
  /// пустые звёзды.
  static Color get mediaViewerIconIdle =>
      const Color(0xFFFFFFFF).withValues(alpha: 0.45);

  // — Видеоплеер (media_video_screen.dart) —
  //
  // Панель — светлые значки на полупрозрачной чёрной плашке. Цвет есть
  // только у полосы прогресса: так требует ТЗ (просмотренное — голубое,
  // остаток — серый прозрачный), это осознанное отступление от чёрно-белой
  // схемы ради читаемости полосы на любом кадре.

  /// Просмотренная часть полосы — голубая непрозрачная.
  static Color get mediaPlayerProgressPlayed => const Color(0xFF3EA6FF);

  /// Непросмотренная часть — серая полупрозрачная (белый с альфой на
  /// чёрной плашке, §2 UI_RULES).
  static Color get mediaPlayerProgressTrack =>
      const Color(0xFFFFFFFF).withValues(alpha: 0.35);

  /// Кружок текущей позиции — тот же голубой, что и просмотренная часть.
  static Color get mediaPlayerProgressThumb => const Color(0xFF3EA6FF);

  /// Высота самой полосы — тонкая.
  static const double mediaPlayerProgressHeight = 3;

  /// Радиус кружка позиции; он же боковой отступ полосы: кружок не
  /// вылезает за начало и конец.
  static const double mediaPlayerProgressThumbRadius = 6;

  /// Высота зоны попадания полосы: тонкую полосу нужно уверенно
  /// перетаскивать и мышью, и пальцем.
  static const double mediaPlayerProgressHitHeight = 24;

  /// Ширина колонки времени слева и справа от полосы.
  static const double mediaPlayerTimeWidth = 44;

  /// Значок пуск/пауза — крупный (главная кнопка панели).
  static const double mediaPlayerPlayIconSize = 44;

  /// Зона нажатия главной кнопки.
  static const double mediaPlayerPlayTapSize = 56;

  /// Значок пред./след. — чуть меньше главной кнопки.
  static const double mediaPlayerNavIconSize = 26;

  /// Зона нажатия пред./след.
  static const double mediaPlayerNavTapSize = 40;

  /// Зона нажатия кнопки «на весь экран».
  static const double mediaPlayerFullscreenTapSize = 30;

  /// Тень значков и времени панели видео — как у скрепки: заблюренная
  /// чёрная копия под чёткой белой иконкой. Отдельные getter/const, чтобы
  /// можно было подкрутить панель, не меняя тень скрепки в галерее.
  static Color get mediaPlayerIconShadow => mediaOverlayShadow;
  static const double mediaPlayerIconShadowBlur = mediaOverlayShadowBlur;

  /// Прозрачная тёмная плашка панели АУДИО и PDF: значки и время читаются
  /// на любом фоне. У видеоплеера плашки нет — только значки с тенью.
  static Color get mediaPlayerPanelBackground =>
      const Color(0xFF000000).withValues(alpha: 0.55);

  /// Поля панели по бокам; у аудио и PDF — ещё сверху и снизу.
  static const double mediaPlayerPanelPadding = 10;

  /// Зазор между строкой времени с полосой и рядом кнопок (аудио и PDF).
  static const double mediaPlayerPanelRowGap = 4;

  /// Нижний отступ панели видеоплеера: ряд кнопок ближе к нижнему краю
  /// кадра, чем у плашки. Меняй здесь, чтобы сдвинуть кнопки выше/ниже.
  static const double mediaVideoPanelPaddingBottom = 2;

  /// Зазор между полосой и рядом кнопок в панели видео: полоса ниже и
  /// ближе к кнопкам. Меняй здесь, чтобы подвинуть ползунок.
  static const double mediaVideoPanelRowGap = 2;

  /// Длительность появления/исчезновения панели по тапу.
  static const Duration mediaPlayerPanelFade = Duration(milliseconds: 200);

  /// Насколько нижняя панель съезжает вниз при скрытии (доля её высоты).
  static const double mediaPlayerPanelSlide = 0.35;

  // — Оверлеи громкости и яркости видеоплеера (п. 2.3 ТЗ) —

  /// Ширина вертикальной полосы оверлея.
  static const double mediaPlayerOverlayBarWidth = 4;

  /// Высота вертикальной полосы оверлея.
  static const double mediaPlayerOverlayBarHeight = 120;

  /// Скругление концов полосы оверлея.
  static const double mediaPlayerOverlayBarRadius = 2;

  /// Залитая (нижняя) часть полосы — текущая громкость/яркость: тот же
  /// голубой, что и у просмотренной части полосы прогресса.
  static Color get mediaPlayerOverlayFill => const Color(0xFF3EA6FF);

  /// Верхняя часть полосы — запас до максимума. По ТЗ это СЕРЫЙ
  /// НЕПРОЗРАЧНЫЙ: полоса должна читаться на любом кадре, в отличие от
  /// полупрозрачного остатка полосы прогресса.
  static Color get mediaPlayerOverlayTrack => const Color(0xFF8C8C8C);

  /// Значок внизу оверлея: белый динамик (громкость) или солнце (яркость).
  static const double mediaPlayerOverlayIconSize = 22;

  /// Размер процента над полосой.
  static const double mediaPlayerOverlayPercentFontSize = 12;

  /// Зазор между процентом, полосой и значком оверлея.
  static const double mediaPlayerOverlayGap = 6;

  /// Отступ оверлея от бокового края экрана: полоса не липнет к рамке.
  static const double mediaPlayerOverlayMargin = 28;

  // — Аудиоплеер (media_audio_screen.dart) —
  //
  // Обложки у аудио нет (в этой итерации метаданные не читаем), поэтому
  // вместо неё — круг со значком ноты на тёмной плашке: центр экрана не
  // должен пустовать.

  /// Диаметр круга-«обложки» в центре аудиоэкрана.
  static const double mediaAudioArtworkSize = 120;

  /// Размер значка ноты внутри круга.
  static const double mediaAudioArtworkIconSize = 56;

  /// Толщина обводки круга: контур отделяет плашку от чёрного фона.
  static const double mediaAudioArtworkBorderWidth = 1;

  /// Зазор между кругом и названием трека.
  static const double mediaAudioTitleGap = 12;

  /// Поля вокруг центрального блока: длинное название не липнет к краям.
  static const double mediaAudioCoverPadding = 24;

  // — Просмотр PDF (media_pdf_screen.dart, этап 6 плана медиа) —
  //
  // Страницы идут вниз на чёрном фоне (как в просмотре медиа): сама
  // страница светлая, и на чёрном её край читается без дополнительной
  // рамки. Панель зума — та же тёмная плашка, что у плеера.

  /// Поле вокруг страницы: страница не липнет к краям экрана.
  static const double mediaPdfPageMargin = 8;

  /// Зазор между страницами: соседние страницы не сливаются в сплошной
  /// лист.
  static const double mediaPdfPageGap = 6;

  /// Поверхность страницы PDF: pdfx рендерит с белым фоном, и плашка под
  /// картинкой — той же белой, чтобы страница не мигала тёмным при загрузке.
  static Color get mediaPdfPageBackground => const Color(0xFFFFFFFF);

  /// Значок кнопок зума — крупнее мелких иконок шапки: это основные
  /// кнопки на экране.
  static const double mediaPdfZoomIconSize = 20;

  /// Зона нажатия кнопок зума.
  static const double mediaPdfZoomTapSize = 34;

  /// Ширина подписи процента масштаба: цифры не «прыгают» при шагах.
  static const double mediaPdfZoomLabelWidth = 36;

  /// Поля плашки зума, скругление её плашки и отступ от угла экрана.
  static const double mediaPdfZoomPanelPadding = 4;
  static const double mediaPdfZoomPanelRadius = 3;
  static const double mediaPdfZoomPanelMargin = 8;

  // — Звёзды оценки (StarRating в common_controls.dart) —

  /// Звёзды в строке списка — 12, как в старом проекте.
  static const double starSizeRow = 12;

  /// Звёзды в панели читалки (правка оценки).
  static const double starSizePanel = 20;

  /// Залитая звезда на белом фоне.
  static Color get starFill => const Color(0xFF000000);

  /// Контурная (пустая) звезда при правке на белом фоне.
  static Color get starIdle =>
      const Color(0xFF000000).withValues(alpha: 0.38);

  /// Зазор между звёздами.
  static const double starSpacing = 1;

  // — Обзоры: редактор и список (review_editor_screen.dart, reviews_screen.dart) —

  /// Кружок признака «Выделен / Не выделен»: диаметр иконки и ширина
  /// колонки слева от содержимого блока. Сам кружок мелкий, а зона
  /// нажатия — колонка [reviewMarkerColumnWidth] (20×20): попасть пальцем
  /// легко, строка при этом не раздувается.
  static const double reviewMarkerSize = 6;
  static const double reviewMarkerColumnWidth = 20;

  /// Блок-заголовок раздела в обзоре: чуть крупнее обычного текста и без
  /// жирности (согласовано 2026-11-28).
  static const double reviewHeadingFontSize = 18;
  static const FontWeight reviewHeadingFontWeight = FontWeight.w400;

  /// Шапка карточки списка обзоров (дата + тип): размер заголовка
  /// раздела, но полужирный — легче прежних заголовков (w600).
  static const FontWeight reviewCardTitleFontWeight = FontWeight.w500;

  // — Блок «Прогноз» (review_forecast_block.dart) —

  /// Просроченный срок: срок ≤ сегодня и процент «Сделано» пуст —
  /// тёмно-коралловый (ТЗ). Единственное цветное исключение в обзорах.
  static const Color reviewForecastOverdue = Color(0xFFC53030);

  /// Зазор между подписью и значением в строке блока: «Срок» ↔ дата,
  /// «Сделано,» ↔ поле процента ↔ «%».
  static const double reviewForecastLabelGap = 4;

  /// Зазор между левой парой (подпись + значение) и текстом блока.
  static const double reviewForecastTextGap = 6;

  /// Скругление кнопки-даты в правке — как у полей ввода.
  static const double reviewForecastDueRadius = 3;

  /// Тонкая серая линия между верхней и нижней частью блока.
  static const double reviewForecastDividerWidth = 0.5;

  /// Цвет линии-разделителя — полупрозрачный чёрный (серый по UI_RULES).
  static Color get reviewForecastDivider =>
      const Color(0xFF000000).withValues(alpha: 0.20);

  /// Поле процента в правке блока: ширина (цифры не «прыгают»).
  static const double reviewForecastPercentFieldWidth = 32;

  /// Зазор между верхней и нижней частью блока (вокруг линии).
  static const double reviewForecastPartGap = 2;

  /// Стили обзоров — один источник и для редактора, и для карточки
  /// списка: блоки в карточке рисуются ровно как при правке.
  static TextStyle reviewHeadingStyle() => const TextStyle(
    fontSize: reviewHeadingFontSize,
    fontWeight: reviewHeadingFontWeight,
    color: textPrimary,
  );

  static TextStyle reviewBodyStyle() => const TextStyle(
    fontSize: titleFontSize,
    color: textPrimary,
  );

  static TextStyle reviewCardTitleStyle() => const TextStyle(
    fontSize: reviewHeadingFontSize,
    fontWeight: reviewCardTitleFontWeight,
    color: textPrimary,
  );

  // — Карточка списка обзоров (reviews_screen.dart) —

  /// Скругление карточки, её подъём и толщина рамки.
  static const double reviewCardRadius = 6;
  static const double reviewCardElevation = 1;
  static const double reviewCardBorderWidth = 0.5;

  /// Зазор между карточками списка.
  static const double reviewCardGap = 6;

  /// Отступ от шапки карточки до содержимого и между разделами.
  static const double reviewCardContentGap = 4;
  static const double reviewCardSectionGap = 6;

  /// Рамка карточки — полупрозрачный чёрный (серый по UI_RULES).
  static Color get reviewCardBorder =>
      const Color(0xFF000000).withValues(alpha: 0.14);

  /// Тень карточки: едва заметная, карточка «лежит» на белом фоне.
  static Color get reviewCardShadow =>
      const Color(0xFF000000).withValues(alpha: 0.12);

  /// Тонировка M3 отключена: карточка остаётся строго белой.
  static const Color reviewCardSurfaceTint = Color(0x00000000);

  // — Строка-книга в списке (book_row.dart) —

  /// Диаметр кольца прочитанного вокруг иконки книги.
  static const double bookRingSize = 22;

  /// Толщина кольца прочитанного.
  static const double bookRingStroke = 1.5;

  /// Дуга прочитанного (как в старом проекте — черный ~45%).
  static Color get bookRingFill =>
      const Color(0xFF000000).withValues(alpha: 0.45);

  /// Дорожка кольца.
  static Color get bookRingTrack =>
      const Color(0xFF000000).withValues(alpha: 0.12);

  /// Иконка книги внутри кольца.
  static const double bookIconSize = 14;

  /// Иконка книги в ЦЕНТРЕ кольца прочитанного (строка-книга в списке):
  /// визуальный отличитель от задач (чекбокс) и привычек (кольцо без
  /// иконки). Кольцо 22 — иконка 10, внутри дорожки.
  static const double bookRingIconSize = 10;
  
  /// Зазор от кольца до названия.
  static const double bookRowGap = 6;

  // ── Читалка: настройки фона и яркости (reader_screen.dart) ─────────────

  /// Пресеты фона страницы книги. Пользователь выбирает один; хранится
  /// hex-строка '#rrggbb' в settings. Первый — дефолт: тёплый бумажный
  /// (согласовано 2026-11-18).
  static const List<String> readerBackgroundPresets = <String>[
    '#F0EFEA', // по умолчанию — тёплый бумажный
    '#FFFFFF', // белый
    '#F4ECD8', // сепия
    '#E2EFE0', // бледно-зелёный
    '#E6E6E6', // серый
  ];

  /// Дефолтный фон страницы книги — первый пресет (см. выше).
  static const String readerBackgroundDefault = '#F0EFEA';

  /// Минимум/максимум/дефолт яркости читалки (в процентах). Оверлей:
  /// opacity = (100 - b) / 100 * 0.5, т.е. при 100% — 0 затемнения,
  /// при 5% — 47.5% (максимум, чтобы текст оставался читаемым;
  /// согласовано 2026-11-18). Дефолт 90% — «ночью не слепит».
  static const int readerBrightnessMin = 5;
  static const int readerBrightnessMax = 100;
  static const int readerBrightnessDefault = 90;

  /// Свотч фона: сторона, радиус, толщина выбранной рамки. Внешне
  /// повторяет свотч markdraw (24 / r4 / 2px), но на наших цветах
  /// (без Colors.* — UI_RULES §2). Согласовано 2026-11-18.
  static const double readerSwatchSize = 24;
  static const double readerSwatchRadius = 4;
  static const double readerSwatchSelectedBorderWidth = 2;
  static const double readerSwatchIdleBorderWidth = 1;

  /// Рамка невыбранного свотча — бледный чёрный (как outlineVariant у
  /// markdraw; серый = полупрозрачный чёрный).
  static Color get readerSwatchIdleBorder =>
      const Color(0xFF000000).withValues(alpha: 0.20);

  /// Зазор между свотчами в ряду.
  static const double readerSwatchGap = 8;

  /// Размер иконки-шестерёнки настроек на панели читалки.
  static const double readerSettingsIconSize = 22;

  /// Отступ шестерёнки от правого верхнего угла панели.
  static const double readerSettingsIconPadding = 8;

  /// Прозрачный барьер диалога настроек читалки: пользователь настраивает
  /// яркость/фон «на глаз» — фон читалки должен быть виден. Пустой цвет,
  /// не серый: UI_RULES §2 не нарушается (это отсутствие затенения).
  static const Color readerSettingsBarrier = Color(0x00000000);

  // — Полоска прогресса чтения (reader_screen.dart, обычный режим) —

  /// Толщина полоски внизу экрана. Тонкая — не отвлекает, но видно.
  static const double readerProgressBarHeight = 2;

  /// Цвет закрашенной части — чёрный (как акцент).
  static Color get readerProgressBarFill => const Color(0xFF000000);

  /// Дорожка (непрочитанное) — бледный чёрный (серый = полупрозрачный).
  static Color get readerProgressBarTrack =>
      const Color(0xFF000000).withValues(alpha: 0.15);
  // — Бионическое чтение: сила (reader_screen.dart, настройки) —

  /// Минимум/максимум/шаг/дефолт силы бионики (в процентах). 0 — все
  /// равно первому символу жирным (поведение «n<1 → 1» в
  /// _boldPrefixLen, согласовано 2026-11-18). Отключается галочкой,
  /// не ползунком. Дефолт 40 — прежняя константа readerBionicFactor.
  static const int readerBionicFactorMin = 0;
  static const int readerBionicFactorMax = 90;
  static const int readerBionicFactorStep = 5;
  static const int readerBionicFactorDefault = 40;

  /// Старое имя — оставлено как синоним дефолта, чтобы не ломать
  /// существующий код (тесты, доку). Живое значение — в
  /// ReaderSettings.bionicFactor (core/reader/reader_settings.dart).
  static const double readerBionicFactor = readerBionicFactorDefault / 100;

  // — Размер шрифта книги (reader_screen.dart, настройки) —

  /// Диапазон и дефолт размера шрифта. Пресеты — для CompactDropdown
  /// (как было в старом экране настроек). Живое значение — в
  /// ReaderSettings.fontSize.
  static const double readerFontSizeMin = 8;
  static const double readerFontSizeMax = 48;
  static const double readerFontSizeDefault = 16;
  static const List<int> readerFontSizePresets = [12, 14, 16, 18, 20, 22, 24, 28];

  // — Расстояние между абзацами (reader_screen.dart, настройки) —

  /// Пустое расстояние между абзацами книги в пикселях: 0..32, шаг 1.
  /// 0 — абзацы вплотную (прежнее поведение). Живое значение — в
  /// ReaderSettings.paragraphSpacing (согласовано 2026-11-27).
  static const double readerParagraphSpacingMin = 0;
  static const double readerParagraphSpacingMax = 32;
  static const double readerParagraphSpacingStep = 1;
  static const double readerParagraphSpacingDefault = 8;

  // — Перелистывание тапом (reader_geometry.dart) —

  /// Нижняя граница шага страницы: панель не должна «съесть» экран
  /// целиком — даже на низком окне тап листает хотя бы на столько.
  static const double readerMinPageStep = 48;

  // ── Календарь (слои; строка списка, настройки задачи и слоя) ────────
  //
  // Ячейка дня: номер дня по центру, значки — ПОВЕРХ номера, в левом
  // верхнем углу. Значки высоту ячейки не меняют; «по контенту» она
  // считается от этих чисел (core/calendar/calendar_cell_fit.dart).

  /// Шрифт номера дня и его строка (height: 1.0 у Text — ровно эти px).
  /// Крупнее прежних 10 в 1,3 раза (согласовано).
  static const double calendarDayFontSize = 13;
  static const double calendarDayLine = 13;

  /// Шрифт названий дней недели (пн…вс) и заголовков месяцев в monthly:
  /// 11 × 1,3 ≈ 14 (согласовано).
  static const double calendarWeekdayFontSize = 14;
  static const double calendarMonthTitleFontSize = 14;

  /// Значок: сторона (8 / 1,2 ≈ 7) и зазор между значками по
  /// горизонтали и вертикали.
  static const double calendarBadgeSize = 7;
  static const double calendarBadgeGap = 1;

  /// Отступ внутри ячейки, линия сетки и рамка «сегодня».
  static const double calendarCellPad = 1;
  static const double calendarCellBorderWidth = 0.5;
  static const double calendarTodayBorderWidth = 2;

  /// Линия сетки календаря — серая (полупрозрачный чёрный, UI_RULES §2).
  /// Рисуется ОДИН раз на весь блок (и внешняя рамка тоже): линии соседних
  /// ячеек больше не накладываются друг на друга.
  static Color get calendarCellBorder => textPrimary.withValues(alpha: 0.35);

  /// Цвет числа дня другого месяца в monthly — сильно бледнее основного
  /// текста, чтобы не спорить с днями текущего месяца.
  static Color get calendarOtherMonthText =>
      textPrimary.withValues(alpha: 0.22);

  /// Заливка клеток с названиями дней недели — тот же бледно-серый ряд,
  /// но светлее цвета дней другого месяца: подписи пн…вс чёрные, на
  /// плотном сером фоне они читались бы хуже (согласовано).
  static Color get calendarWeekdayFill =>
      textPrimary.withValues(alpha: 0.12);

  /// Высота строки заголовка месяца в monthly-блоке и отступ от заголовка
  /// до сетки (сетка начинается ниже, а не липнет к названию).
  static const double calendarMonthHeaderLine = 18;
  static const double calendarMonthTitleGap = 8;

  /// Ширина колонки меток месяцев в weekly («янв 2026» шрифтом 14) и
  /// ширина колонки навигации.
  static const double calendarMonthLabelWidth = 75;
  static const double calendarNavWidth = 22;

  /// Минимальная ширина блока месяца: сколько блоков влезает в ширину,
  /// столько и ставим в ряд (остальные переносятся).
  static const double calendarMonthBlockMinWidth = 190;

  /// Ширина клетки дня в weekly — как у клетки дня в monthly (блок месяца
  /// минимальной ширины / 7): недельный календарь не растягивается на
  /// весь экран.
  static const double calendarWeekCellWidth = calendarMonthBlockMinWidth / 7;

  /// Зазор между блоками месяцев по горизонтали и вертикали: блоки не
  /// должны сливаться в одно серое поле.
  static const double calendarMonthGap = 24;

  /// Высота одного периода в строке списка — по умолчанию (настройка
  /// программы, px): неделя и месяц. Пределы для поля ввода.
  static const int calendarRowHeightWeeklyDefault = 20;
  static const int calendarRowHeightMonthlyDefault = 240;
  static const int calendarRowHeightMin = 8;
  static const int calendarRowHeightMax = 400;

  /// Палитра ФОНОВ ячеек календаря: светлые тона, на них читается
  /// чёрный и любой цвет текста из парной палитры ниже.
  /// Ровно пять пресетов и никаких произвольных hex (согласовано).
  static const List<String> calendarBackgroundColorPresets = <String>[
    '#FDE8E8', // нежно-розовый (выходной / праздник)
    '#E1EFFE', // пыльно-голубой (важное / активное)
    '#DEF7EC', // мятный (событие / отпуск)
    '#F3F4F6', // светло-серый (нейтральный)
    '#F3E8FF', // лавандовый (заметка)
  ];

  /// Подписи палитры фонов — для подсказок на свотчах.
  static const List<String> calendarBackgroundColorNames = <String>[
    'нежно-розовый',
    'пыльно-голубой',
    'мятный',
    'светло-серый',
    'лавандовый',
  ];

  /// Палитра ЦВЕТОВ ТЕКСТА (чисел) календаря: тёмные тона, парные
  /// фонам выше по номеру — фон №1 с текстом №1 и т.д.
  static const List<String> calendarTextColorPresets = <String>[
    '#C53030', // тёмно-коралловый (к нежно-розовому)
    '#1E429F', // глубокий синий (к пыльно-голубому)
    '#03543F', // тёмно-изумрудный (к мятному)
    '#374151', // графитовый (к светло-серому)
    '#581C87', // тёмно-фиолетовый (к лавандовому)
  ];

  /// Подписи палитры текста — для подсказок на свотчах.
  static const List<String> calendarTextColorNames = <String>[
    'тёмно-коралловый',
    'глубокий синий',
    'тёмно-изумрудный',
    'графитовый',
    'тёмно-фиолетовый',
  ];

  /// Подпись свотча «без цвета» — слева перед палитрой: выбор означает,
  /// что слой НЕ задаёт цвет (null), и менять цвет не надо.
  static const String calendarColorNoneName = 'без цвета';

  /// Свотч палитры слоя: сторона, радиус, зазор, толщина рамки
  /// (выбранная — 2, обычная — 0.5). Оформление — по аналогии с фоном
  /// книг, но СВОЙ виджет (виджет читалки не переиспользуем).
  static const double calendarSwatchSize = 22;
  static const double calendarSwatchRadius = 4;
  static const double calendarSwatchGap = 6;
  static const double calendarSwatchIdleBorderWidth = 0.5;
  static const double calendarSwatchSelectedBorderWidth = 2;

  /// Толщина диагональной линии на свотче «без цвета»
  /// (белый фон, чёрная диагональ).
  static const double calendarSwatchNoneStrokeWidth = 1;

  /// Рамка невыбранного свотча — бледный чёрный (серый = полупрозрачный).
  static Color get calendarSwatchIdleBorder =>
      textSecondary.withValues(alpha: 0.5);

  /// '#RRGGBB' → Color. null у null-строки и у мусора (мусор в базе —
  /// «атрибут не задан», экран не ломается).
  static Color? calendarColorOf(String? hex) {
    if (hex == null || hex.isEmpty) return null;
    final h = hex.startsWith('#') ? hex.substring(1) : hex;
    if (h.length != 6) return null;
    final value = int.tryParse(h, radix: 16);
    if (value == null) return null;
    return Color(0xFF000000 | value);
  }
}