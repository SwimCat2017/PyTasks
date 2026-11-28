#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
collect_project.py
Собирает значимые файлы Flutter-проекта в несколько текстовых файлов (частей дампа)
для передачи AI. Жёсткий лимит на одну часть — MAX_CHARS символов.

Правила:
- Файлы по возможности не режутся: файл целиком попадает в одну часть.
- Если файл сам больше лимита, он делится на несколько ФРАГМЕНТОВ, причём
  разрывы делаются только по границам строк (никогда посреди строки).
  Каждый фрагмент помечен: "ФАЙЛ: путь — фрагмент N из M" / "продолжение".
- Итоговые файлы дампа: project_dump_1_from_M.txt ... project_dump_M_from_M.txt

Запуск: python collect_project.py
"""

import os
from pathlib import Path
from datetime import datetime

# ------------------------- НАСТРОЙКИ -------------------------

MAX_CHARS = 25_000           # жёсткий лимит размера одной части дампа (символы)
PART_HEADER_RESERVE = 600    # резерв под шапку части
CHUNK_HEADER_RESERVE = 300   # резерв под заголовок фрагмента файла
OUTPUT_PREFIX = "project_dump"  # имена файлов: project_dump_1_from_5.txt

# Папки, которые обходим рекурсивно (только .dart)
INCLUDE_DIRS = ["lib", "test"]
# INCLUDE_DIRS = ["lib", "test", "integration_test"]  # если нужно

# Какие файлы брать из папок: по расширению
INCLUDE_EXTENSIONS = {".dart"}

# Дополнительные папки: имя -> разрешённые расширения
# (например, документация в .md)
INCLUDE_EXTRA_DIRS = {
    "docs": {".md"},
}

# Отдельные файлы в корне проекта
INCLUDE_FILES = [
    "pubspec.yaml",
    # "analysis_options.yaml",  # раскомментируйте при необходимости
]

# По точному имени (если нужны не-.dart файлы внутри lib/test)
INCLUDE_FILENAMES = set()

# Подпапки, которые не обходим (по имени)
EXCLUDE_DIRS = {".git", ".dart_tool", "build", "__pycache__", ".idea", ".vscode"}

# Файлы, которые пропускаем по окончанию имени (сгенерированный код)
EXCLUDE_SUFFIXES = [
    ".g.dart",
    ".freezed.dart",
    ".gr.dart",
    ".drift.dart",
    ".mocks.dart",
    ".gen.dart",
]

# -------------------------------------------------------------

SEPARATOR = "=" * 78


def read_text(path: Path) -> str:
    """Читает файл, устойчиво к проблемам с кодировкой."""
    for enc in ("utf-8", "cp1251", "utf-16"):
        try:
            return path.read_text(encoding=enc)
        except UnicodeDecodeError:
            continue
        except Exception as e:
            return f"<<< Ошибка чтения файла: {e} >>>"
    return "<<< Не удалось определить кодировку файла >>>"


def collect_files(root: Path) -> list:
    """Собирает список файлов для дампа."""
    collected = []

    # Отдельные файлы из корня
    for rel_name in INCLUDE_FILES:
        p = root / rel_name
        if p.is_file():
            collected.append(p)
        else:
            print(f"  [!] Не найден: {rel_name}")

    # Обход основных папок (lib, test)
    for dir_name in INCLUDE_DIRS:
        dir_path = root / dir_name
        if not dir_path.is_dir():
            print(f"  [!] Не найдена папка: {dir_name}")
            continue

        for dirpath, dirnames, filenames in os.walk(dir_path):
            # Не заходим в исключённые подпапки
            dirnames[:] = sorted(d for d in dirnames if d not in EXCLUDE_DIRS)

            for fname in sorted(filenames):
                p = Path(dirpath) / fname

                if any(fname.endswith(sfx) for sfx in EXCLUDE_SUFFIXES):
                    continue
                if p.suffix not in INCLUDE_EXTENSIONS and fname not in INCLUDE_FILENAMES:
                    continue

                collected.append(p)

    # Обход дополнительных папок (например, docs — только *.md)
    for dir_name, exts in INCLUDE_EXTRA_DIRS.items():
        dir_path = root / dir_name
        if not dir_path.is_dir():
            print(f"  [!] Не найдена папка: {dir_name}")
            continue

        for dirpath, dirnames, filenames in os.walk(dir_path):
            dirnames[:] = sorted(d for d in dirnames if d not in EXCLUDE_DIRS)

            for fname in sorted(filenames):
                p = Path(dirpath) / fname
                if any(fname.endswith(sfx) for sfx in EXCLUDE_SUFFIXES):
                    continue
                if p.suffix not in exts:
                    continue
                collected.append(p)

    return collected


def split_by_lines(text: str, limit: int, warn_prefix: str = "") -> list:
    """
    Делит текст на куски, каждый не длиннее limit символов.
    Разрывы — только по границам строк (splitlines + накопление строк).

    Аварийный случай: если ОДНА строка сама длиннее limit (например,
    минифицированный код) — её нельзя разорвать "по строке", поэтому она
    режется принудительно по символам с предупреждением в консоль.
    """
    parts = []
    cur, size = [], 0

    for line in text.splitlines(keepends=True):
        if len(line) > limit:
            if warn_prefix:
                print(f"  [!] {warn_prefix}: строка длиной {len(line)} символов "
                      f"превышает лимит {limit} — будет разорвана принудительно.")
            if cur:
                parts.append("".join(cur))
                cur, size = [], 0
            for i in range(0, len(line), limit):
                parts.append(line[i:i + limit])
            continue

        if cur and size + len(line) > limit:
            parts.append("".join(cur))
            cur, size = [], 0

        cur.append(line)
        size += len(line)

    if cur:
        parts.append("".join(cur))

    return parts


def make_chunks(root: Path, p: Path, limit: int) -> list:
    """
    Превращает один исходный файл в один или несколько фрагментов (chunks).
    Каждый фрагмент — самодостаточный блок с заголовком, не длиннее limit.
    """
    rel = p.relative_to(root).as_posix()
    content = read_text(p).rstrip()

    body_limit = limit - CHUNK_HEADER_RESERVE
    bodies = split_by_lines(content, body_limit, warn_prefix=rel)
    total = len(bodies)

    chunks = []
    for i, body in enumerate(bodies, start=1):
        if total == 1:
            head = f"{SEPARATOR}\nФАЙЛ: {rel}\n{SEPARATOR}\n"
        elif i == 1:
            head = (f"{SEPARATOR}\n"
                    f"ФАЙЛ: {rel} — фрагмент 1 из {total} "
                    f"(файл больше лимита, продолжение в следующих частях дампа)\n"
                    f"{SEPARATOR}\n")
        else:
            head = (f"{SEPARATOR}\n"
                    f"ФАЙЛ: {rel} — продолжение, фрагмент {i} из {total}\n"
                    f"{SEPARATOR}\n")

        chunks.append({"path": rel, "continuation": i > 1, "text": head + body})

        if total > 1:
            print(f"      фрагмент {i}/{total}: {len(chunks[-1]['text'])} символов")

    return chunks


def pack_chunks(chunks: list, limit: int) -> list:
    """
    Жадно упаковывает фрагменты в части: идём подряд, пока не превысим лимит.
    Фрагменты одного файла идут в исходном порядке, поэтому продолжения
    всегда в следующих частях, но никогда — в предыдущих.
    """
    parts = []
    current, size = [], 0

    for ch in chunks:
        t = len(ch["text"])

        if t > limit:
            # Теоретически не должно случаться, но подстрахуемся
            if current:
                parts.append(current)
                current, size = [], 0
            parts.append([ch])
            continue

        if current and size + t > limit:
            parts.append(current)
            current, size = [], 0

        current.append(ch)
        size += t

    if current:
        parts.append(current)

    return parts


def make_header(root: Path, part_no: int, total_parts: int,
                files_in_part: int, total_files: int,
                cont_path: str = None) -> str:
    """Шапка одной части дампа."""
    lines = [
        SEPARATOR,
        f"ДАМП ПРОЕКТА: {root.name}",
        f"ЧАСТЬ: {part_no} из {total_parts}",
        f"ФАЙЛОВ В ЧАСТИ: {files_in_part} (всего в проекте: {total_files})",
    ]
    if cont_path:
        lines.append(f"ЧАСТЬ НАЧИНАЕТСЯ С ПРОДОЛЖЕНИЯ ФАЙЛА: {cont_path}")
    lines += [
        f"ДАТА: {datetime.now():%Y-%m-%d %H:%M:%S}",
        SEPARATOR,
    ]
    return "\n".join(lines)


def cleanup_old_dumps(root: Path):
    """Удаляет части дампа от предыдущих запусков, чтобы не путаться."""
    for old in root.glob(f"{OUTPUT_PREFIX}_*_from_*.txt"):
        old.unlink()
        print(f"  Удалён старый дамп: {old.name}")


def main():
    root = Path(__file__).resolve().parent
    print(f"Проект: {root}")
    print(f"Лимит части: {MAX_CHARS} символов")

    files = collect_files(root)
    if not files:
        print("Не найдено ни одного файла — проверьте настройки.")
        return

    # Внутренний лимит: шапка части пишется сверху и тоже занимает место
    inner_limit = MAX_CHARS - PART_HEADER_RESERVE

    # 1. Каждый файл -> один или несколько фрагментов (разрыв только по строкам)
    print("\nРазбор файлов:")
    chunks = []
    for p in files:
        chunks.extend(make_chunks(root, p, inner_limit))

    # 2. Упаковка фрагментов в части
    parts = pack_chunks(chunks, inner_limit)
    total = len(parts)

    # 3. Удаляем старые дампы и записываем новые
    print("\nЗапись дампов:")
    cleanup_old_dumps(root)

    for i, part in enumerate(parts, start=1):
        cont = part[0]["path"] if part[0]["continuation"] else None
        header = make_header(root, i, total,
                             len({c["path"] for c in part}),  # уникальные файлы
                             len(files), cont)
        content = header + "\n\n" + "\n\n".join(c["text"] for c in part) + "\n"

        out_path = root / f"{OUTPUT_PREFIX}_{i}_from_{total}.txt"
        out_path.write_text(content, encoding="utf-8")

        flag = "  (!) ПРЕВЫШЕНИЕ ЛИМИТА" if len(content) > MAX_CHARS else ""
        print(f"  {out_path.name}: {len(content)} символов{flag}")

    print(f"\nГотово! {len(files)} файлов -> {total} частей "
          f"(лимит {MAX_CHARS} символов на часть).")


if __name__ == "__main__":
    main()