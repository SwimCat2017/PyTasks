#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
print_tree.py
Печатает структуру дерева Flutter-проекта в текстовый файл
(в том же стиле, что и collect_project.py, но без содержимого файлов).

Запуск: python print_tree.py
"""

import os
from pathlib import Path
from datetime import datetime

# ------------------------- НАСТРОЙКИ -------------------------

OUTPUT_FILENAME = "project_tree.txt"

# Папки, которые обходим рекурсивно, и какие расширения в них берём.
# Ключ — имя папки относительно корня проекта, значение — набор суффиксов.
INCLUDE_DIRS = {
    "lib":   {".dart"},
    "test":  {".dart"},
    "docs": {".md"},          # ← документация в markdown
}

# Отдельные файлы в корне проекта
INCLUDE_FILES = [
    "pubspec.yaml",
    # "analysis_options.yaml",
]

# По точному имени (если нужны файлы без расширения/с другим)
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


def collect_files(root: Path) -> list:
    """Собирает список файлов, которые попадут в дерево."""
    collected = []

    # Отдельные файлы из корня
    for rel_name in INCLUDE_FILES:
        p = root / rel_name
        if p.is_file():
            collected.append(p)
        else:
            print(f"  [!] Не найден: {rel_name}")

    # Обход папок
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


def build_tree(root: Path, files: list) -> dict:
    """Строит вложенный dict: имя -> dict (папка) | None (файл)."""
    tree = {}
    for p in files:
        parts = p.relative_to(root).parts
        node = tree
        for part in parts[:-1]:
            node = node.setdefault(part, {})
        node[parts[-1]] = None
    return tree


def render_tree(tree: dict, depth: int = 0, lines: list = None) -> list:
    """Рендерит дерево в список строк.

    Глубина 0 — без префикса, глубина N — '| ' * N.
    Сначала папки, потом файлы; внутри — по алфавиту.
    """
    if lines is None:
        lines = []

    items = sorted(
        tree.items(),
        key=lambda kv: (kv[1] is None, kv[0].lower()),
    )

    for name, sub in items:
        prefix = "| " * depth
        if sub is None:
            lines.append(f"{prefix}{name}")
        else:
            lines.append(f"{prefix}{name}/")
            render_tree(sub, depth + 1, lines)

    return lines


def pause():
    try:
        input("\nНажмите Enter для выхода...")
    except (EOFError, KeyboardInterrupt):
        print()


def main():
    root = Path(__file__).resolve().parent
    print(f"Проект: {root}")

    files = collect_files(root)
    if not files:
        print("Не найдено ни одного файла — проверьте настройки.")
        return

    tree = build_tree(root, files)
    lines = render_tree(tree)

    header = [
        SEPARATOR,
        f"ДЕРЕВО ПРОЕКТА: {root.name}",
        f"ФАЙЛОВ: {len(files)}",
        f"ДАТА: {datetime.now():%Y-%m-%d %H:%M:%S}",
        SEPARATOR,
    ]
    text = "\n".join(header + lines) + "\n"

    out_path = root / OUTPUT_FILENAME
    out_path.write_text(text, encoding="utf-8")

    print(f"\nГотово! {len(files)} файлов -> {out_path.name}\n")
    print("\n".join(lines))


if __name__ == "__main__":
    try:
        main()
    finally:
        try:
            input("\nНажмите Enter для выхода...")
        except (EOFError, KeyboardInterrupt):
            pass