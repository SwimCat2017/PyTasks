import math
import os
from PIL import Image, ImageDraw

SCALE = 4
BASE_SIZE = 512
CANVAS_SIZE = BASE_SIZE * SCALE

BLACK = (0, 0, 0, 255)
WHITE = (255, 255, 255, 255)
TRANSPARENT = (0, 0, 0, 0)


def draw_swimcat_emblem(img: Image.Image, fg_color: tuple, bg_color: tuple, scale_factor: float = 1.0, offset_y: float = 0):
    """
    Принципиально новая концепция:
    Монолитный силуэт плывущего кота (SwimCat), выныривающего из геометрической волны-галочки.
    """
    w, h = img.size
    cx = w / 2.0
    cy = h / 2.0 + offset_y
    u = (w / 512.0) * scale_factor

    draw = ImageDraw.Draw(img)

    # 1. ГОЛОВА КОТА (крупный выразительный силуэт в верхней части)
    head_cx = cx - 10 * u
    head_cy = cy - 28 * u
    rx = 112 * u
    ry = 96 * u

    # Основной овал головы
    draw.ellipse([head_cx - rx, head_cy - ry, head_cx + rx, head_cy + ry], fill=fg_color)

    # Левое острое ухо (широкое у основания, архитектурный треугольник)
    left_ear = [
        (head_cx - 106 * u, head_cy - 15 * u),
        (head_cx - 96 * u, head_cy - 148 * u),
        (head_cx - 14 * u, head_cy - 82 * u),
    ]
    draw.polygon(left_ear, fill=fg_color)

    # Правое острое ухо
    right_ear = [
        (head_cx + 106 * u, head_cy - 15 * u),
        (head_cx + 96 * u, head_cy - 148 * u),
        (head_cx + 14 * u, head_cy - 82 * u),
    ]
    draw.polygon(right_ear, fill=fg_color)

    # Внутренние вырезы в ушах (негативное пространство — придаёт характер и лёгкость)
    left_inner = [
        (head_cx - 86 * u, head_cy - 34 * u),
        (head_cx - 80 * u, head_cy - 114 * u),
        (head_cx - 32 * u, head_cy - 74 * u),
    ]
    right_inner = [
        (head_cx + 86 * u, head_cy - 34 * u),
        (head_cx + 80 * u, head_cy - 114 * u),
        (head_cx + 32 * u, head_cy - 74 * u),
    ]
    draw.polygon(left_inner, fill=bg_color)
    draw.polygon(right_inner, fill=bg_color)

    # Прищуренные хитрые глаза плывущего кота (вырезы в негативном пространстве)
    eye_y = head_cy - 14 * u
    eye_w = 26 * u
    eye_h = 10 * u
    # Левый глаз (чуть наклонён к центру)
    draw.polygon([
        (head_cx - 64 * u, eye_y - 4 * u),
        (head_cx - 24 * u, eye_y + 4 * u),
        (head_cx - 28 * u, eye_y + 13 * u),
        (head_cx - 62 * u, eye_y + 5 * u),
    ], fill=bg_color)
    # Правый глаз
    draw.polygon([
        (head_cx + 64 * u, eye_y - 4 * u),
        (head_cx + 24 * u, eye_y + 4 * u),
        (head_cx + 28 * u, eye_y + 13 * u),
        (head_cx + 62 * u, eye_y + 5 * u),
    ], fill=bg_color)

    # 2. ВОЛНА-ГАЛОЧКА (SWIM + TASK CHECKMARK)
    # Волна перекрывает нижнюю часть головы кота (создаёт эффект погружения в воду)
    # Сначала рисуем "зазор" (негативное пространство волны), затем саму мощную волну-галочку
    stroke_gap = int(68 * u)
    stroke_wave = int(38 * u)

    # Точки геометрии волны-галочки:
    # Слева плавная дуга воды, затем резкий нырок вниз (колено галочки) и стремительный взлёт вправо вверх
    p1 = (cx - 175 * u, cy + 58 * u)
    p2 = (cx - 115 * u, cy + 38 * u)
    p3 = (cx - 22 * u, cy + 124 * u)   # Нижняя точка галочки
    p4 = (cx + 168 * u, cy - 32 * u)   # Верхний гребень волны / кончик галочки

    def draw_thick_path(pts, width, color):
        r = width / 2.0
        for i in range(len(pts) - 1):
            draw.line([pts[i], pts[i + 1]], fill=color, width=width)
        for x, y in pts:
            draw.ellipse([x - r, y - r, x + r, y + r], fill=color)

    # Вырезаем пространство под волну вокруг морды кота (чтобы кот был "в воде")
    draw_thick_path([p1, p2, p3, p4], stroke_gap, bg_color)

    # Рисуем саму контрастную волну-галочку
    draw_thick_path([p1, p2, p3, p4], stroke_wave, fg_color)

    # 3. ЛАПКА-БРЫЗГ / АВТОРСКИЙ ШТРИХ "PY" (маленькая капля-точка над волной справа)
    drop_x = cx + 148 * u
    drop_y = cy + 48 * u
    drop_r = 16 * u
    draw.ellipse([drop_x - drop_r, drop_y - drop_r, drop_x + drop_r, drop_y + drop_r], fill=fg_color)


def render_app_icon_master() -> Image.Image:
    """Мастер-иконка 512x512: белый кот на глубоком чёрном сквиркле."""
    img = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), TRANSPARENT)
    draw = ImageDraw.Draw(img)

    margin = int(20 * SCALE)
    radius = int(116 * SCALE)

    draw.rounded_rectangle(
        [margin, margin, CANVAS_SIZE - margin, CANVAS_SIZE - margin],
        radius=radius,
        fill=BLACK
    )

    draw_swimcat_emblem(img, fg_color=WHITE, bg_color=BLACK, scale_factor=0.98, offset_y=12 * SCALE)
    return img.resize((BASE_SIZE, BASE_SIZE), Image.Resampling.LANCZOS)


def render_tray_icon_master() -> Image.Image:
    """
    Иконка для трея Windows:
    Чёрный кот на белом бейдже с контрастной чёрной каймой — читается мгновенно в 16x16 и 32x32.
    """
    img = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), TRANSPARENT)
    draw = ImageDraw.Draw(img)

    margin = int(14 * SCALE)
    radius = int(112 * SCALE)
    border_w = int(32 * SCALE)

    draw.rounded_rectangle(
        [margin, margin, CANVAS_SIZE - margin, CANVAS_SIZE - margin],
        radius=radius,
        fill=WHITE,
        outline=BLACK,
        width=border_w
    )

    draw_swimcat_emblem(img, fg_color=BLACK, bg_color=WHITE, scale_factor=1.06, offset_y=14 * SCALE)
    return img.resize((BASE_SIZE, BASE_SIZE), Image.Resampling.LANCZOS)


def render_android_adaptive_foreground() -> Image.Image:
    """Слой foreground для Android Adaptive Icon (белый кот с волной на прозрачном фоне)."""
    # Для корректного вырезания глаз и волны на прозрачном фоне рисуем на маске
    mask_fg = Image.new("L", (CANVAS_SIZE, CANVAS_SIZE), 0)
    # Используем вспомогательный холст: чёрный фон = прозрачность, белый = непрозрачность
    temp = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), BLACK)
    draw_swimcat_emblem(temp, fg_color=WHITE, bg_color=BLACK, scale_factor=0.72, offset_y=8 * SCALE)

    # Переводим яркость в альфа-канал, а цвет оставляем чисто белым
    alpha = temp.convert("L")
    out = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), WHITE)
    out.putalpha(alpha)
    return out.resize((BASE_SIZE, BASE_SIZE), Image.Resampling.LANCZOS)


def render_android_adaptive_monochrome() -> Image.Image:
    """Монохромный слой для Android 13+ Material You."""
    temp = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), BLACK)
    draw_swimcat_emblem(temp, fg_color=WHITE, bg_color=BLACK, scale_factor=0.72, offset_y=8 * SCALE)

    alpha = temp.convert("L")
    out = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), BLACK)
    out.putalpha(alpha)
    return out.resize((BASE_SIZE, BASE_SIZE), Image.Resampling.LANCZOS)


def main():
    out_dir = "generated_icons_v2"
    win_dir = os.path.join(out_dir, "windows")
    and_dir = os.path.join(out_dir, "android")
    os.makedirs(win_dir, exist_ok=True)
    os.makedirs(and_dir, exist_ok=True)

    app_master = render_app_icon_master()
    tray_master = render_tray_icon_master()

    # 1. WINDOWS DESKTOP
    win_sizes = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
    app_master.save(os.path.join(win_dir, "app_icon.ico"), format="ICO", sizes=win_sizes)
    app_master.resize((256, 256), Image.Resampling.LANCZOS).save(os.path.join(win_dir, "app_icon_256.png"))

    # 2. WINDOWS TRAY
    tray_sizes = [(16, 16), (24, 24), (32, 32), (48, 48)]
    tray_master.save(os.path.join(win_dir, "tray_icon.ico"), format="ICO", sizes=tray_sizes)
    tray_master.resize((16, 16), Image.Resampling.LANCZOS).save(os.path.join(win_dir, "tray_icon_16.png"))
    tray_master.resize((32, 32), Image.Resampling.LANCZOS).save(os.path.join(win_dir, "tray_icon_32.png"))

    # 3. ANDROID (ПРОСТЫЕ КВАДРАТНЫЕ ИКОНКИ)
    # Сохраняем напрямую в папку проекта Android!
    android_res_dir = os.path.join("android", "app", "src", "main", "res")
    
    android_mipmaps = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, px in android_mipmaps.items():
        folder_path = os.path.join(android_res_dir, folder)
        os.makedirs(folder_path, exist_ok=True)
        
        # Сохраняем нормальную иконку
        app_master.resize((px, px), Image.Resampling.LANCZOS).save(
            os.path.join(folder_path, "ic_launcher.png")
        )
        
        # Удаляем старые адаптивные файлы, если они остались
        for old_file in ["ic_launcher_foreground.png", "ic_launcher_background.png", "ic_launcher_monochrome.png"]:
            old_path = os.path.join(folder_path, old_file)
            if os.path.exists(old_path):
                os.remove(old_path)

    app_master.save(os.path.join(and_dir, "playstore_icon_512.png"))

    # 4. ПРЕВЬЮ-ЛИСТ
    preview = Image.new("RGBA", (900, 340), (220, 220, 220, 255))
    preview.paste(app_master.resize((220, 220), Image.Resampling.LANCZOS), (40, 40), app_master.resize((220, 220)))
    preview.paste(tray_master.resize((220, 220), Image.Resampling.LANCZOS), (300, 40), tray_master.resize((220, 220)))

    p_draw = ImageDraw.Draw(preview)
    p_draw.rectangle([560, 50, 860, 130], fill=(243, 243, 243, 255))
    p_draw.rectangle([560, 170, 860, 250], fill=(32, 32, 32, 255))


    t32 = tray_master.resize((32, 32), Image.Resampling.LANCZOS)
    t16 = tray_master.resize((16, 16), Image.Resampling.LANCZOS)
    preview.paste(t32, (600, 74), t32)
    preview.paste(t16, (660, 82), t16)
    preview.paste(t32, (600, 194), t32)
    preview.paste(t16, (660, 202), t16)

    preview.save(os.path.join(out_dir, "PREVIEW_V2.png"))
    print(f"Готово! Иконки для Android разложены в: {os.path.abspath(android_res_dir)}")
    print(f"Превью сохранено в: {os.path.abspath(out_dir)}")


if __name__ == "__main__":
    main()

# Чем этот вариант отличается от первого:

# • Узнаваемость с первого взгляда: Здесь центральный герой — именно SwimCat (пловец-кот с хитрым прищуром), а функционал трекера задач встроен через волну-галочку, из которой он выныривает.
# • Сильный силуэт: В отличие от тонкой схемы-графа из V1, этот вариант строится на крупных пятнах чёрного и белого — он выглядит как полноценный брендовый логотип инди-приложения.
# Запусти generate_icons_v2.py и сравни PREVIEW_V2.png с первым вариантом. Какой характер тебе ближе — строгий граф-дерево (V1) или харизматичный SwimCat в волне (V2)? Если захочешь скрестить элементы или поправить мордочку/волну, скажи!
