import os
from PIL import Image, ImageDraw

# Настройки суперсэмплинга для идеального сглаживания (anti-aliasing)
SCALE = 4
BASE_SIZE = 512
CANVAS_SIZE = BASE_SIZE * SCALE

BLACK = (0, 0, 0, 255)
WHITE = (255, 255, 255, 255)
TRANSPARENT = (0, 0, 0, 0)


def draw_symbol(draw: ImageDraw.ImageDraw, size: int, color: tuple, offset_y: int = 0, scale_factor: float = 1.0):
    """
    Рисует фирменный символ py_tasks2:
    Древовидная структура (ствол + ветви) с узлом фокуса и геометрической галочкой.
    """
    cx = size / 2
    cy = size / 2 + offset_y
    u = (size / 512.0) * scale_factor  # Базовая единица масштаба

    stroke = int(38 * u)

    # Координаты ствола (слева)
    trunk_x = cx - 95 * u
    top_y = cy - 125 * u
    mid_y = cy - 10 * u
    bot_y = cy + 115 * u

    # 1. Вертикальный ствол дерева
    draw.line([(trunk_x, top_y), (trunk_x, bot_y)], fill=color, width=stroke)
    # Скругление концов ствола
    r_cap = stroke / 2
    draw.ellipse([trunk_x - r_cap, top_y - r_cap, trunk_x + r_cap, top_y + r_cap], fill=color)
    draw.ellipse([trunk_x - r_cap, bot_y - r_cap, trunk_x + r_cap, bot_y + r_cap], fill=color)

    # 2. Верхняя ветвь (узел активной заметки/фокуса)
    branch1_end_x = cx + 85 * u
    draw.line([(trunk_x, top_y), (branch1_end_x, top_y)], fill=color, width=stroke)
    # Крупный акцентный узел на конце верхней ветви
    node_r = 44 * u
    draw.ellipse(
        [branch1_end_x - node_r, top_y - node_r, branch1_end_x + node_r, top_y + node_r],
        fill=color
    )

    # 3. Средняя ветвь (короткий отвод)
    branch2_end_x = cx + 25 * u
    draw.line([(trunk_x, mid_y), (branch2_end_x, mid_y)], fill=color, width=stroke)
    draw.ellipse(
        [branch2_end_x - r_cap, mid_y - r_cap, branch2_end_x + r_cap, mid_y + r_cap],
        fill=color
    )

    # 4. Нижняя ветвь, переходящая в геометрическую галочку (выполненная задача)
    check_knee_x = cx + 5 * u
    check_knee_y = bot_y + 35 * u
    check_tip_x = cx + 125 * u
    check_tip_y = cy + 30 * u

    # Горизонтальный выход от ствола к изгибу галочки
    draw.line([(trunk_x, bot_y), (check_knee_x, check_knee_y)], fill=color, width=stroke)
    # Восходящий луч галочки
    draw.line([(check_knee_x, check_knee_y), (check_tip_x, check_tip_y)], fill=color, width=stroke)

    # Скругление сустава и кончика галочки
    draw.ellipse(
        [check_knee_x - r_cap, check_knee_y - r_cap, check_knee_x + r_cap, check_knee_y + r_cap],
        fill=color
    )
    draw.ellipse(
        [check_tip_x - r_cap, check_tip_y - r_cap, check_tip_x + r_cap, check_tip_y + r_cap],
        fill=color
    )


def render_app_icon_master() -> Image.Image:
    """Мастер-иконка 512x512 для Windows и классического Android (чёрный сквиркл, белый символ)."""
    img = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), TRANSPARENT)
    draw = ImageDraw.Draw(img)

    margin = int(24 * SCALE)
    radius = int(112 * SCALE)

    # Чёрная подложка со скруглёнными углами
    draw.rounded_rectangle(
        [margin, margin, CANVAS_SIZE - margin, CANVAS_SIZE - margin],
        radius=radius,
        fill=BLACK
    )

    # Тонкая внутренняя белая рамка для архитектурной чёткости
    inset = int(44 * SCALE)
    inner_radius = int(92 * SCALE)
    draw.rounded_rectangle(
        [inset, inset, CANVAS_SIZE - inset, CANVAS_SIZE - inset],
        radius=inner_radius,
        outline=WHITE,
        width=int(6 * SCALE)
    )

    # Символ
    draw_symbol(draw, CANVAS_SIZE, WHITE, scale_factor=0.92)

    return img.resize((BASE_SIZE, BASE_SIZE), Image.Resampling.LANCZOS)


def render_tray_icon_master() -> Image.Image:
    """
    Мастер-иконка для трея Windows.
    Белый сквиркл с толстой чёрной обводкой — идеально читается и на светлой, и на тёмной теме Windows.
    """
    img = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), TRANSPARENT)
    draw = ImageDraw.Draw(img)

    margin = int(16 * SCALE)
    radius = int(110 * SCALE)
    border_w = int(34 * SCALE)

    # Белый фон с толстой чёрной рамкой
    draw.rounded_rectangle(
        [margin, margin, CANVAS_SIZE - margin, CANVAS_SIZE - margin],
        radius=radius,
        fill=WHITE,
        outline=BLACK,
        width=border_w
    )

    # Укрупнённый символ для читаемости в 16x16 и 32x32
    draw_symbol(draw, CANVAS_SIZE, BLACK, scale_factor=1.05)

    return img.resize((BASE_SIZE, BASE_SIZE), Image.Resampling.LANCZOS)


def render_android_adaptive_foreground() -> Image.Image:
    """Слой foreground для Android Adaptive Icon (белый символ с безопасными отступами 66/108)."""
    img = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), TRANSPARENT)
    draw = ImageDraw.Draw(img)
    # В Adaptive Icons безопасная зона — центральные 66% холста
    draw_symbol(draw, CANVAS_SIZE, WHITE, scale_factor=0.68)
    return img.resize((BASE_SIZE, BASE_SIZE), Image.Resampling.LANCZOS)


def render_android_adaptive_monochrome() -> Image.Image:
    """Монохромный слой для Android 13+ (Material You themed icons)."""
    img = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), TRANSPARENT)
    draw = ImageDraw.Draw(img)
    draw_symbol(draw, CANVAS_SIZE, BLACK, scale_factor=0.68)
    return img.resize((BASE_SIZE, BASE_SIZE), Image.Resampling.LANCZOS)


def main():
    out_dir = "generated_icons"
    win_dir = os.path.join(out_dir, "windows")
    and_dir = os.path.join(out_dir, "android")
    os.makedirs(win_dir, exist_ok=True)
    os.makedirs(and_dir, exist_ok=True)

    print("Генерация мастер-рендеров...")
    app_master = render_app_icon_master()
    tray_master = render_tray_icon_master()
    fg_master = render_android_adaptive_foreground()
    mono_master = render_android_adaptive_monochrome()

    # 1. WINDOWS DESKTOP (.ico со всеми нужными размерами + PNG)
    win_sizes = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
    app_master.save(
        os.path.join(win_dir, "app_icon.ico"),
        format="ICO",
        sizes=win_sizes
    )
    app_master.resize((256, 256), Image.Resampling.LANCZOS).save(os.path.join(win_dir, "app_icon_256.png"))

    # 2. WINDOWS TRAY (.ico + 16x16 и 32x32 PNG)
    tray_sizes = [(16, 16), (24, 24), (32, 32), (48, 48)]
    tray_master.save(
        os.path.join(win_dir, "tray_icon.ico"),
        format="ICO",
        sizes=tray_sizes
    )
    tray_master.resize((16, 16), Image.Resampling.LANCZOS).save(os.path.join(win_dir, "tray_icon_16.png"))
    tray_master.resize((32, 32), Image.Resampling.LANCZOS).save(os.path.join(win_dir, "tray_icon_32.png"))

    # 3. ANDROID (стандартные mipmap + Adaptive Icons)
    android_mipmaps = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, px in android_mipmaps.items():
        folder_path = os.path.join(and_dir, folder)
        os.makedirs(folder_path, exist_ok=True)
        app_master.resize((px, px), Image.Resampling.LANCZOS).save(
            os.path.join(folder_path, "ic_launcher.png")
        )

    # Adaptive icon layers (432x432 — стандарт для xxxhdpi adaptive)
    adaptive_dir = os.path.join(and_dir, "adaptive")
    os.makedirs(adaptive_dir, exist_ok=True)
    fg_master.resize((432, 432), Image.Resampling.LANCZOS).save(
        os.path.join(adaptive_dir, "ic_launcher_foreground.png")
    )
    mono_master.resize((432, 432), Image.Resampling.LANCZOS).save(
        os.path.join(adaptive_dir, "ic_launcher_monochrome.png")
    )
    # Чисто чёрный фон для adaptive icon
    Image.new("RGBA", (432, 432), BLACK).save(
        os.path.join(adaptive_dir, "ic_launcher_background.png")
    )
    # Иконка для Google Play Store (512x512)
    app_master.save(os.path.join(and_dir, "playstore_icon_512.png"))

    # 4. ПРЕВЬЮ-ЛИСТ для быстрой визуальной оценки
    preview = Image.new("RGBA", (900, 340), (220, 220, 220, 255))
    preview.paste(app_master.resize((220, 220), Image.Resampling.LANCZOS), (40, 40), app_master.resize((220, 220)))
    preview.paste(tray_master.resize((220, 220), Image.Resampling.LANCZOS), (300, 40), tray_master.resize((220, 220)))
    # Имитация трея Windows (светлая и тёмная полосы с иконками 32x32 и 16x16)
    p_draw = ImageDraw.Draw(preview)
    p_draw.rectangle([560, 40, 860, 140], fill=(243, 243, 243, 255))  # Светлая панель Windows 11
    p_draw.rectangle([560, 160, 860, 260], fill=(32, 32, 32, 255))    # Тёмная панель Windows 11

    t32 = tray_master.resize((32, 32), Image.Resampling.LANCZOS)
    t16 = tray_master.resize((16, 16), Image.Resampling.LANCZOS)
    preview.paste(t32, (600, 74), t32)
    preview.paste(t16, (660, 82), t16)
    preview.paste(t32, (600, 194), t32)
    preview.paste(t16, (660, 202), t16)

    preview.save(os.path.join(out_dir, "PREVIEW_ALL.png"))
    print(f"Готово! Все иконки сохранены в папку: {os.path.abspath(out_dir)}")


if __name__ == "__main__":
    main()

# Куда раскладывать готовые файлы в проекте

# После запуска скрипта у тебя появится папка generated_icons/:
# • windows/app_icon.ico → скопируй с заменой в windows/runner/resources/app_icon.ico.
# • windows/tray_icon.ico (или tray_icon_32.png) → положи в папку assets/ твоего проекта (ту, что прописана в pubspec.yaml и используется плагином системного трея, например tray_manager или system_tray).
# • android/mipmap-* → скопируй папки с заменой в android/app/src/main/res/.
# Сначала открой generated_icons/PREVIEW_ALL.png — там сразу видно основную иконку, иконку трея и то, как она выглядит в реальном масштабе 16x16 и 32x32 на светлой и тёмной панели задач Windows.
# Запусти скрипт и посмотри PREVIEW_ALL.png. Если захочешь что-то подправить (например, сделать инверсную версию с белым фоном, изменить толщину линий или форму символа), напиши — я сразу скорректирую геометрию.
