import math
import os
from PIL import Image, ImageDraw

SCALE = 4
BASE_SIZE = 512
CANVAS_SIZE = BASE_SIZE * SCALE

BLACK = (0, 0, 0, 255)
WHITE = (255, 255, 255, 255)
TRANSPARENT = (0, 0, 0, 0)


def draw_cat_head(draw: ImageDraw.ImageDraw, cx: float, cy: float, r: float, color: tuple):
    """Рисует минималистичный геометрический силуэт головы кота (SwimCat)."""
    # Основной круг головы
    draw.ellipse([cx - r, cy - r * 0.88, cx + r, cy + r * 0.95], fill=color)

    # Левое острое ушко
    left_ear = [
        (cx - r * 0.92, cy - r * 0.15),
        (cx - r * 0.82, cy - r * 1.25),
        (cx - r * 0.12, cy - r * 0.68),
    ]
    draw.polygon(left_ear, fill=color)

    # Правое острое ушко
    right_ear = [
        (cx + r * 0.92, cy - r * 0.15),
        (cx + r * 0.82, cy - r * 1.25),
        (cx + r * 0.12, cy - r * 0.68),
    ]
    draw.polygon(right_ear, fill=color)


def draw_smooth_polyline(draw: ImageDraw.ImageDraw, points: list, width: int, color: tuple):
    """Рисует плавную ломаную линию со скруглёнными стыками и концами."""
    if len(points) < 2:
        return
    r = width / 2.0
    for i in range(len(points) - 1):
        draw.line([points[i], points[i + 1]], fill=color, width=width)
    for pt in points:
        draw.ellipse([pt[0] - r, pt[1] - r, pt[0] + r, pt[1] + r], fill=color)


def draw_symbol(draw: ImageDraw.ImageDraw, size: int, color: tuple, offset_y: int = 0, scale_factor: float = 1.0, is_small: bool = False):
    """
    Фирменный символ py_tasks2 от SwimCat (Pavel Yudin):
    - Ствол дерева + верхняя дуга образуют стилизованную 'P'
    - Нижняя развилка с галочкой образует 'Y'
    - Верхний узел — минималистичный силуэт кота (SwimCat)
    - Нижняя ветка переходит из волны (Swim) в галочку задачи
    """
    cx = size / 2
    cy = size / 2 + offset_y
    u = (size / 512.0) * scale_factor

    stroke = int((42 if is_small else 36) * u)

    trunk_x = cx - 95 * u
    top_y = cy - 115 * u
    mid_y = cy - 5 * u
    bot_y = cy + 95 * u

    # 1. Вертикальный ствол дерева (основа букв P и Y)
    draw_smooth_polyline(draw, [(trunk_x, top_y), (trunk_x, bot_y + 35 * u)], stroke, color)

    # 2. Верхняя ветвь (образует верхнюю перекладину 'P') -> ведёт к Коту SwimCat
    cat_x = cx + 82 * u
    cat_y = top_y + 4 * u
    draw_smooth_polyline(draw, [(trunk_x, top_y), (cat_x - 25 * u, top_y)], stroke, color)

    # Голова кота-узла
    cat_r = (50 if is_small else 46) * u
    draw_cat_head(draw, cat_x, cat_y, cat_r, color)

    # 3. Средняя ветвь (замыкает контур 'P' / подзадача)
    mid_end_x = cx + 22 * u
    draw_smooth_polyline(draw, [(trunk_x, mid_y), (mid_end_x, mid_y)], stroke, color)

    # 4. Нижняя ветвь: Волна (Swim) переходящая в галочку задачи (и правую ветвь 'Y')
    wave_points = []
    steps = 24
    start_x = trunk_x
    knee_x = cx + 12 * u
    for i in range(steps + 1):
        t = i / steps
        wx = start_x + (knee_x - start_x) * t
        # Плавная синусоидальная волна вниз перед взлётом галочки
        wy = bot_y + math.sin(t * math.pi * 1.15) * (34 * u)
        wave_points.append((wx, wy))

    # Восходящий луч галочки
    tip_x = cx + 132 * u
    tip_y = cy + 18 * u
    wave_points.append((tip_x, tip_y))

    draw_smooth_polyline(draw, wave_points, stroke, color)


def render_app_icon_master() -> Image.Image:
    """Мастер-иконка 512x512 для Windows и классического Android."""
    img = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), TRANSPARENT)
    draw = ImageDraw.Draw(img)

    margin = int(24 * SCALE)
    radius = int(112 * SCALE)

    # Чёрный сквиркл
    draw.rounded_rectangle(
        [margin, margin, CANVAS_SIZE - margin, CANVAS_SIZE - margin],
        radius=radius,
        fill=BLACK
    )

    # Тонкая архитектурная рамка
    inset = int(44 * SCALE)
    inner_radius = int(92 * SCALE)
    draw.rounded_rectangle(
        [inset, inset, CANVAS_SIZE - inset, CANVAS_SIZE - inset],
        radius=inner_radius,
        outline=WHITE,
        width=int(6 * SCALE)
    )

    draw_symbol(draw, CANVAS_SIZE, WHITE, offset_y=6 * SCALE, scale_factor=0.92, is_small=False)

    return img.resize((BASE_SIZE, BASE_SIZE), Image.Resampling.LANCZOS)


def render_tray_icon_master() -> Image.Image:
    """Иконка для трея Windows (контрастный белый бейдж с чёрной рамкой и укрупнённым котом-узлом)."""
    img = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), TRANSPARENT)
    draw = ImageDraw.Draw(img)

    margin = int(16 * SCALE)
    radius = int(110 * SCALE)
    border_w = int(34 * SCALE)

    draw.rounded_rectangle(
        [margin, margin, CANVAS_SIZE - margin, CANVAS_SIZE - margin],
        radius=radius,
        fill=WHITE,
        outline=BLACK,
        width=border_w
    )

    draw_symbol(draw, CANVAS_SIZE, BLACK, offset_y=8 * SCALE, scale_factor=1.04, is_small=True)

    return img.resize((BASE_SIZE, BASE_SIZE), Image.Resampling.LANCZOS)


def render_android_adaptive_foreground() -> Image.Image:
    """Слой foreground для Android Adaptive Icon."""
    img = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), TRANSPARENT)
    draw = ImageDraw.Draw(img)
    draw_symbol(draw, CANVAS_SIZE, WHITE, offset_y=4 * SCALE, scale_factor=0.68, is_small=False)
    return img.resize((BASE_SIZE, BASE_SIZE), Image.Resampling.LANCZOS)


def render_android_adaptive_monochrome() -> Image.Image:
    """Монохромный слой для Android 13+ Material You."""
    img = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), TRANSPARENT)
    draw = ImageDraw.Draw(img)
    draw_symbol(draw, CANVAS_SIZE, BLACK, offset_y=4 * SCALE, scale_factor=0.68, is_small=False)
    return img.resize((BASE_SIZE, BASE_SIZE), Image.Resampling.LANCZOS)


def main():
    out_dir = "generated_icons"
    win_dir = os.path.join(out_dir, "windows")
    and_dir = os.path.join(out_dir, "android")
    os.makedirs(win_dir, exist_ok=True)
    os.makedirs(and_dir, exist_ok=True)

    app_master = render_app_icon_master()
    tray_master = render_tray_icon_master()
    fg_master = render_android_adaptive_foreground()
    mono_master = render_android_adaptive_monochrome()

    # 1. WINDOWS DESKTOP
    win_sizes = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
    app_master.save(os.path.join(win_dir, "app_icon.ico"), format="ICO", sizes=win_sizes)
    app_master.resize((256, 256), Image.Resampling.LANCZOS).save(os.path.join(win_dir, "app_icon_256.png"))

    # 2. WINDOWS TRAY
    tray_sizes = [(16, 16), (24, 24), (32, 32), (48, 48)]
    tray_master.save(os.path.join(win_dir, "tray_icon.ico"), format="ICO", sizes=tray_sizes)
    tray_master.resize((16, 16), Image.Resampling.LANCZOS).save(os.path.join(win_dir, "tray_icon_16.png"))
    tray_master.resize((32, 32), Image.Resampling.LANCZOS).save(os.path.join(win_dir, "tray_icon_32.png"))

    # 3. ANDROID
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

    adaptive_dir = os.path.join(and_dir, "adaptive")
    os.makedirs(adaptive_dir, exist_ok=True)
    fg_master.resize((432, 432), Image.Resampling.LANCZOS).save(
        os.path.join(adaptive_dir, "ic_launcher_foreground.png")
    )
    mono_master.resize((432, 432), Image.Resampling.LANCZOS).save(
        os.path.join(adaptive_dir, "ic_launcher_monochrome.png")
    )
    Image.new("RGBA", (432, 432), BLACK).save(
        os.path.join(adaptive_dir, "ic_launcher_background.png")
    )
    app_master.save(os.path.join(and_dir, "playstore_icon_512.png"))

    # 4. ПРЕВЬЮ-ЛИСТ
    preview = Image.new("RGBA", (900, 340), (220, 220, 220, 255))
    preview.paste(app_master.resize((220, 220), Image.Resampling.LANCZOS), (40, 40), app_master.resize((220, 220)))
    preview.paste(tray_master.resize((220, 220), Image.Resampling.LANCZOS), (300, 40), tray_master.resize((220, 220)))

    p_draw = ImageDraw.Draw(preview)
    p_draw.rectangle([560, 40, 860, 140], fill=(243, 243, 243, 255))
    p_draw.rectangle([560, 160, 860, 260], fill=(32, 32, 32, 255))

    t32 = tray_master.resize((32, 32), Image.Resampling.LANCZOS)
    t16 = tray_master.resize((16, 16), Image.Resampling.LANCZOS)
    preview.paste(t32, (600, 74), t32)
    preview.paste(t16, (660, 82), t16)
    preview.paste(t32, (600, 194), t32)
    preview.paste(t16, (660, 202), t16)

    preview.save(os.path.join(out_dir, "PREVIEW_ALL.png"))
    print(f"Готово! Обновлённые иконки SwimCat / PY сохранены в: {os.path.abspath(out_dir)}")


if __name__ == "__main__":
    main()

# Запусти скрипт и посмотри обновлённый PREVIEW_ALL.png — теперь на верхней ветке сидит минималистичный кот SwimCat, нижняя ветка идёт волной и уходит в галочку, а весь силуэт дерева считывается как монограмма PY.
# Посмотри PREVIEW_ALL.png — как тебе читаемость кота-узла и волны в мелком масштабе трея? Если нужно сделать ушки чуть крупнее или добавить глазки-прорези, напиши!
# ИИ может ошибаться. Проверяйте его ответы. 
