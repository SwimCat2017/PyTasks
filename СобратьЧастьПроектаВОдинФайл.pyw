#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
collect_project_gui.py

GUI-сборщик Flutter-проекта в один текстовый файл.

Возможности:
- выбор корня проекта (поле + кнопка «Выбрать...»);
- многострочное поле со списком путей (файлы/папки, по одному на строку);
- галочка «включать документацию» (папка docs, *.md);
- галочка «включать проекты из third_party» — собирает ЦЕЛИКОМ
  каждый подпроект (Flutter-проекты с pubspec.yaml в корне);
- галочка «включать стандартные указания» (константа STANDARD_INSTRUCTIONS);
- галочка «добавить структуру проекта» (дерево в стиле print_tree.py);
- кнопка «Собрать в один файл».

Запуск: python collect_project_gui.py
"""

import os
import tkinter as tk
from tkinter import ttk, messagebox, scrolledtext, filedialog
from pathlib import Path
from datetime import datetime

# ------------------------- НАСТРОЙКИ -------------------------

OUTPUT_FILENAME = "project_dump.txt"

STANDARD_INSTRUCTIONS = """\
- Пиши что заменить на что заменить чтобы можне было использовать  поиск/замена
- Не выдумывай, если не знаешь
- Если не хватает файлов - запроси, направлю
- Если добавляешь логику, то пиши под нее тесты
- В коде пиши хорошие комментарии на русском
- Запрещаю использовать песочницу. Запрещаю использовать агентов. Пиши в чате
"""

EXCLUDE_DIRS = {".git", ".dart_tool", "build", "__pycache__", ".idea", ".vscode"}

EXCLUDE_SUFFIXES = [
    ".g.dart",
    ".freezed.dart",
    ".gr.dart",
    ".drift.dart",
    ".mocks.dart",
    ".gen.dart",
]

SEPARATOR = "=" * 78

# --- Правила для дерева (как в ПечататьСтруктуруДереваПроекта.py) ---
# Дерево строится из этих папок/файлов ВСЕГДА, независимо от поля путей.
TREE_INCLUDE_DIRS = {
    "lib":  {".dart"},
    "test": {".dart"},
    "docs": {".md"},
}

TREE_INCLUDE_FILES = [
    "pubspec.yaml",
]


# ------------------------- ВСПОМОГАТЕЛЬНЫЕ -------------------------

def read_text(path: Path) -> str:
    for enc in ("utf-8", "cp1251", "utf-16"):
        try:
            return path.read_text(encoding=enc)
        except UnicodeDecodeError:
            continue
        except Exception as e:
            return f"<<< Ошибка чтения файла: {e} >>>"
    return "<<< Не удалось определить кодировку файла >>>"


def _should_skip_file(fname: str) -> bool:
    return any(fname.endswith(sfx) for sfx in EXCLUDE_SUFFIXES)


def _walk_files(root: Path):
    """Рекурсивно отдаёт все файлы под root, пропуская EXCLUDE_DIRS / EXCLUDE_SUFFIXES."""
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(d for d in dirnames if d not in EXCLUDE_DIRS)
        for fname in sorted(filenames):
            if _should_skip_file(fname):
                continue
            yield Path(dirpath) / fname


def collect_from_paths(root: Path, rel_paths: list, log=None) -> list:
    """
    Собирает файлы из списка путей (относительно root).
    Каждый путь — либо файл, либо папка (обходится рекурсивно).
    """
    def _log(msg):
        if log is not None:
            log(msg)

    collected = []
    seen = set()

    for rel in rel_paths:
        rel = rel.strip()
        if not rel:
            continue

        p = (root / rel)
        if not p.exists():
            _log(f"  {rel} — путь НЕ найден в корне проекта")
            continue

        new_files = []
        if p.is_file():
            if p not in seen:
                new_files.append(p)
        elif p.is_dir():
            for fp in _walk_files(p):
                if fp not in seen:
                    new_files.append(fp)

        for f in new_files:
            collected.append(f)
            seen.add(f)
        _log(f"  {rel} — +{len(new_files)} файлов")

    return collected


def collect_docs(root: Path) -> list:
    docs_path = root / "docs"
    if not docs_path.is_dir():
        return []
    return [Path(dp) / fn for dp, _, fns in os.walk(docs_path)
            for fn in fns if fn.lower().endswith(".md")]


def collect_third_party_projects(root: Path, log=None) -> tuple:
    """
    Обходит third_party/*/, берёт только папки-подпроекты с pubspec.yaml
    (Flutter-проекты) и собирает из каждой ВСЕ файлы рекурсивно
    (кроме EXCLUDE_DIRS / EXCLUDE_SUFFIXES).

    Возвращает (список_файлов, количество_найденных_проектов).
    """
    def _log(msg):
        if log is not None:
            log(msg)

    tp = root / "third_party"
    if not tp.is_dir():
        _log("third_party: папка не найдена")
        return [], 0

    collected = []
    seen = set()
    projects = 0

    for sub in sorted(tp.iterdir()):
        if not sub.is_dir() or sub.name in EXCLUDE_DIRS:
            continue
        if not (sub / "pubspec.yaml").is_file():
            continue

        projects += 1
        _log(f"  third_party/{sub.name}/:")

        project_files = 0
        for fp in _walk_files(sub):
            if fp not in seen:
                collected.append(fp)
                seen.add(fp)
                project_files += 1
        _log(f"    +{project_files} файлов")

    return collected, projects


# -------------------------------------------------------------
# Логика дерева — как в ПечататьСтруктуруДереваПроекта.py
# -------------------------------------------------------------

def collect_tree_files(root: Path) -> list:
    """Собирает файлы ТОЛЬКО для построения дерева.

    Использует те же правила, что CLI-скрипт: lib/*.dart, test/*.dart,
    docs/*.md, pubspec.yaml. Не зависит от поля путей и от того, что
    попадёт в дамп — благодаря этому дерево есть, даже если дамп пустой.
    """
    collected = []

    # Отдельные файлы в корне проекта
    for rel_name in TREE_INCLUDE_FILES:
        p = root / rel_name
        if p.is_file():
            collected.append(p)

    # Папки с рекурсивным обходом и фильтром по расширению
    for dir_name, extensions in TREE_INCLUDE_DIRS.items():
        dir_path = root / dir_name
        if not dir_path.is_dir():
            continue
        for p in _walk_files(dir_path):
            if p.suffix in extensions:
                collected.append(p)

    return collected


def build_tree(root: Path, files: list) -> dict:
    """Строит вложенный dict: имя -> dict (папка) | None (файл)."""
    tree = {}
    for p in files:
        try:
            parts = p.relative_to(root).parts
        except ValueError:
            # На случай, если файл окажется вне корня — показываем
            # полный путь как одну ветку, чтобы дерево не падало.
            parts = (str(p),)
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


# ------------------------- GUI -------------------------

class CollectorApp:
    def __init__(self, root_dir: Path):
        self.root_dir = root_dir
        self.win = tk.Tk()
        self.win.title("Сборщик проекта Flutter")
        self.win.geometry("960x820")
        self.win.minsize(720, 600)
        self._build_ui()

    # ---------- построение интерфейса ----------

    def _build_ui(self):
        # --- Корень проекта с возможностью выбрать ---
        root_frame = ttk.LabelFrame(self.win, text="Корень проекта")
        root_frame.pack(fill=tk.X, padx=8, pady=(6, 0))

        self.root_var = tk.StringVar(value=str(self.root_dir))
        ttk.Entry(root_frame, textvariable=self.root_var).pack(
            side=tk.LEFT, fill=tk.X, expand=True, padx=(4, 4), pady=4
        )
        ttk.Button(
            root_frame, text="Выбрать...", command=self._choose_root
        ).pack(side=tk.LEFT, padx=(0, 4), pady=4)

        # --- Пути ---
        paths_frame = ttk.LabelFrame(
            self.win, text="Файлы и папки для сбора (по одному пути на строку)"
        )
        paths_frame.pack(fill=tk.BOTH, expand=True, padx=8, pady=6)

        self.paths_text = scrolledtext.ScrolledText(
            paths_frame, height=10, wrap=tk.NONE
        )
        self.paths_text.pack(fill=tk.BOTH, expand=True, padx=4, pady=4)
        self.paths_text.insert("1.0", "\n".join(["lib", "test", "pubspec.yaml"]))

        # --- Опции ---
        opts = ttk.LabelFrame(self.win, text="Опции")
        opts.pack(fill=tk.X, padx=8, pady=6)

        self.include_docs = tk.BooleanVar(value=True)
        ttk.Checkbutton(
            opts,
            text="Включать документацию (папка docs, *.md)",
            variable=self.include_docs,
        ).pack(anchor=tk.W, padx=6, pady=2)

        self.include_third_party = tk.BooleanVar(value=False)
        ttk.Checkbutton(
            opts,
            text="Включать проекты из third_party ЦЕЛИКОМ (Flutter-проекты с pubspec.yaml)",
            variable=self.include_third_party,
        ).pack(anchor=tk.W, padx=6, pady=2)

        self.include_instructions = tk.BooleanVar(value=True)
        ttk.Checkbutton(
            opts,
            text="Включать стандартные указания (STANDARD_INSTRUCTIONS)",
            variable=self.include_instructions,
        ).pack(anchor=tk.W, padx=6, pady=2)

        self.include_tree = tk.BooleanVar(value=True)
        ttk.Checkbutton(
            opts,
            text="Добавить структуру проекта (дерево)",
            variable=self.include_tree,
        ).pack(anchor=tk.W, padx=6, pady=2)

        # --- Кнопка + статус ---
        btn_frame = ttk.Frame(self.win)
        btn_frame.pack(fill=tk.X, padx=8, pady=6)

        ttk.Button(
            btn_frame, text="Собрать в один файл", command=self.collect
        ).pack(side=tk.LEFT)

        self.status = ttk.Label(btn_frame, text="")
        self.status.pack(side=tk.LEFT, padx=12)

        # --- Лог ---
        log_frame = ttk.LabelFrame(self.win, text="Лог")
        log_frame.pack(fill=tk.BOTH, expand=True, padx=8, pady=6)

        self.log = scrolledtext.ScrolledText(
            log_frame, height=12, state=tk.DISABLED
        )
        self.log.pack(fill=tk.BOTH, expand=True, padx=4, pady=4)

    # ---------- утилиты ----------

    def _log(self, msg: str):
        self.log.configure(state=tk.NORMAL)
        self.log.insert(tk.END, msg + "\n")
        self.log.see(tk.END)
        self.log.configure(state=tk.DISABLED)

    def _clear_log(self):
        self.log.configure(state=tk.NORMAL)
        self.log.delete("1.0", tk.END)
        self.log.configure(state=tk.DISABLED)

    def _choose_root(self):
        initial = self.root_var.get() or str(self.root_dir)
        d = filedialog.askdirectory(
            initialdir=initial, title="Выберите корень проекта"
        )
        if d:
            self.root_var.set(d)

    # ---------- основное действие ----------

    def collect(self):
        self._clear_log()
        self.status.configure(text="")

        root_str = self.root_var.get().strip()
        if not root_str:
            messagebox.showwarning("Внимание", "Не указан корень проекта.")
            return
        root = Path(root_str)
        if not root.is_dir():
            messagebox.showerror("Ошибка", f"Папка не найдена:\n{root}")
            return

        raw = self.paths_text.get("1.0", tk.END)
        rel_paths = [ln.strip() for ln in raw.splitlines() if ln.strip()]

        # Проверка «ничего не выбрано» намеренно убрана — пустой дамп допустим.
        self._log(f"Корень проекта: {root}")
        self._log(f"Пути из поля: {rel_paths}")
        self._log("")

        # --- Основной проект ---
        self._log("Основной проект:")
        files = collect_from_paths(root, rel_paths, log=self._log)
        seen = set(files)

        if self.include_docs.get():
            docs = [d for d in collect_docs(root) if d not in seen]
            if docs:
                self._log(f"  docs/ — +{len(docs)} файлов")
            for d in docs:
                files.append(d)
                seen.add(d)

        main_count = len(files)
        self._log(f"  Итого по основному проекту: {main_count} файлов")
        self._log("")

        # --- third_party ---
        tp_projects = 0
        if self.include_third_party.get():
            self._log("third_party:")
            tp_files, tp_projects = collect_third_party_projects(root, log=self._log)
            added = duplicates = 0
            for f in tp_files:
                if f not in seen:
                    files.append(f)
                    seen.add(f)
                    added += 1
                else:
                    duplicates += 1

            if tp_projects == 0:
                self._log("  Подпроектов с pubspec.yaml не найдено")
            else:
                msg = f"  Итого: проектов — {tp_projects}, добавлено файлов — {added}"
                if duplicates:
                    msg += f" (дубликатов: {duplicates})"
                self._log(msg)
            self._log("")

            if main_count == 0 and tp_projects > 0:
                self._log("ВНИМАНИЕ: основной проект дал 0 файлов, но third_party "
                          "найдены — проверьте путь в поле «Корень проекта» и пути "
                          "в многострочном списке.")
                self._log("")

        self._log(f"Всего файлов к сборке: {len(files)}")

        pieces = []

        pieces.append("\n".join([
            SEPARATOR,
            f"ДАМП ПРОЕКТА: {root.name}",
            f"ФАЙЛОВ: {len(files)}",
            f"ДАТА: {datetime.now():%Y-%m-%d %H:%M:%S}",
            SEPARATOR,
        ]))

        if self.include_instructions.get():
            text = STANDARD_INSTRUCTIONS.strip()
            if text:
                pieces.append(
                    f"{SEPARATOR}\nСТАНДАРТНЫЕ УКАЗАНИЯ\n{SEPARATOR}\n{text}"
                )

        if self.include_tree.get():
            # Дерево: базовый набор (lib/test/docs/pubspec.yaml) + всё,
            # что дополнительно попало в дамп (third_party, кастомные пути).
            # Поэтому дерево есть даже при пустом поле путей.
            tree_files = collect_tree_files(root)
            tree_seen = set(tree_files)
            for p in files:
                if p not in tree_seen:
                    tree_files.append(p)
                    tree_seen.add(p)

            tree = build_tree(root, tree_files)
            tree_lines = render_tree(tree)

            self._log("")
            self._log(
                f"Структура проекта: {len(tree_lines)} строк дерева "
                f"(из {len(tree_files)} файлов)"
            )
            if not tree_lines:
                self._log(
                    "ВНИМАНИЕ: дерево пустое — в корне не найдены "
                    "lib/, test/, docs/, pubspec.yaml."
                )
            for line in tree_lines[:10]:
                self._log(f"  {line}")
            if len(tree_lines) > 10:
                self._log(f"  ... (ещё {len(tree_lines) - 10} строк)")

            pieces.append("\n".join([
                SEPARATOR, "СТРУКТУРА ПРОЕКТА", SEPARATOR,
            ] + tree_lines))

        for p in files:
            try:
                rel = p.relative_to(root).as_posix()
            except ValueError:
                rel = str(p)
            content = read_text(p).rstrip()
            pieces.append(f"{SEPARATOR}\nФАЙЛ: {rel}\n{SEPARATOR}\n{content}")
            self._log(f"  {rel}: {len(content)} символов")

        full_text = "\n\n".join(pieces) + "\n"
        out_path = root / OUTPUT_FILENAME
        try:
            out_path.write_text(full_text, encoding="utf-8")
        except Exception as e:
            messagebox.showerror("Ошибка записи", str(e))
            return

        self._log("")
        self._log(
            f"Готово! {len(files)} файлов -> {out_path} "
            f"({len(full_text)} символов)"
        )
        self.status.configure(text=f"Готово: {out_path.name}")

    def run(self):
        self.win.mainloop()


# ------------------------- ТОЧКА ВХОДА -------------------------

def _autodetect_root() -> Path:
    """Корень — папка скрипта (как в print_tree.py), cwd — только fallback."""
    script_dir = Path(__file__).resolve().parent
    cwd = Path.cwd()
    for p in (script_dir, cwd):
        if (p / "pubspec.yaml").is_file() or (p / "third_party").is_dir():
            return p
    return script_dir


def main():
    CollectorApp(_autodetect_root()).run()


if __name__ == "__main__":
    main()