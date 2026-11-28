#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
collect_project.py
Собирает значимые файлы Flutter-проекта в ОДИН текстовый файл (дамп)
для передачи AI.

Правила:
- Всё идёт подряд в один файл, каждый файл — со своим заголовком.
- Исходные файлы никак не режутся.

Запуск: python collect_project.py
"""

import os
from pathlib import Path
from datetime import datetime

# ------------------------- НАСТРОЙКИ -------------------------

OUTPUT_FILENAME = "project_dump.txt"   # имя итогового файла

# Папки, которые обходим рекурсивно: {папка: набор расширений файлов}
INCLUDE_DIRS = {
    "lib":  {".dart"},
    "test": {".dart"},
    "docs": {".md"},      
}

# INCLUDE_DIRS = ["lib", "test", "integration_test"]

# Отдельные файлы в корне проекта
INCLUDE_FILES = [
    "pubspec.yaml",
    # "analysis_options.yaml",
]

# Какие файлы брать из папок: по расширению
# INCLUDE_EXTENSIONS = {".dart"}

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

    # Обход папок — у каждой свой набор расширений
    for dir_name, extensions in INCLUDE_DIRS.items():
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
                if p.suffix not in extensions and fname not in INCLUDE_FILENAMES:
                    continue

                collected.append(p)

    return collected


def make_header(root: Path, total_files: int) -> str:
    """Общая шапка дампа."""
    lines = [
        SEPARATOR,
        f"ДАМП ПРОЕКТА: {root.name}",
        f"ФАЙЛОВ: {total_files}",
        f"ДАТА: {datetime.now():%Y-%m-%d %H:%M:%S}",
        SEPARATOR,
    ]
    return "\n".join(lines)


def main():
    root = Path(__file__).resolve().parent
    print(f"Проект: {root}")

    files = collect_files(root)
    if not files:
        print("Не найдено ни одного файла — проверьте настройки.")
        return

    out_path = root / OUTPUT_FILENAME
    if out_path.exists():
        out_path.unlink()
        print(f"  Удалён старый дамп: {out_path.name}")

    print(f"\nСборка {OUTPUT_FILENAME}:")
    pieces = [make_header(root, len(files))]

    for p in files:
        rel = p.relative_to(root).as_posix()
        content = read_text(p).rstrip()
        block = f"{SEPARATOR}\nФАЙЛ: {rel}\n{SEPARATOR}\n{content}\n"
        pieces.append(block)
        print(f"  {rel}: {len(content)} символов")

    full_text = "\n\n".join(pieces) + "\n"
    out_path.write_text(full_text, encoding="utf-8")

    print(f"\nГотово! {len(files)} файлов -> {out_path.name} "
          f"({len(full_text)} символов)")


if __name__ == "__main__":
    main()