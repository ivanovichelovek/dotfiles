#!/usr/bin/env python3
"""Шпаргалка по биндам: читает ~/.config/zed/keymap.json и пишет таблицу
в ~/.cache/zed-ll/BINDS.md, затем открывает её в Zed (space ?).

Генерируется при каждом вызове, поэтому всегда совпадает с keymap.json.
Разделы — из комментариев вида `// --- имя ---`, описание task::Spawn —
имя задачи, остальных действий — из словаря ACTIONS ниже.
"""
import json
import os
import re
import subprocess
import sys
from pathlib import Path

KEYMAP = Path.home() / ".config/zed/keymap.json"
OUT = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "zed-ll/BINDS.md"

ACTIONS = {
    "project_panel::ToggleFocus": "Дерево файлов",
    "file_finder::Toggle": "Поиск файла",
    "project_search::ToggleFocus": "Поиск по проекту",
    "pane::DeploySearch": "Поиск по проекту (новая вкладка)",
    "tab_switcher::Toggle": "Переключить вкладку",
    "pane::CloseActiveItem": "Закрыть вкладку",
    "workspace::Save": "Сохранить",
    "workspace::CloseWindow": "Закрыть окно",
    "outline::Toggle": "Символы файла",
    "project_symbols::Toggle": "Символы проекта",
    "diagnostics::Deploy": "Все диагностики",
    "editor::GoToDiagnostic": "Следующая диагностика",
    "editor::GoToPreviousDiagnostic": "Предыдущая диагностика",
    "editor::ToggleCodeActions": "Code actions",
    "editor::Rename": "Переименовать символ",
    "editor::Format": "Форматировать",
    "git_panel::ToggleFocus": "Git-панель",
    "git::Blame": "Git blame",
    "terminal_panel::Toggle": "Терминал",
    "debugger::Start": "Начать отладку (выбор конфига)",
    "debugger::Continue": "Продолжить",
    "debugger::StepOver": "Шаг через (step over)",
    "debugger::StepInto": "Шаг внутрь (step into)",
    "debugger::StepOut": "Выйти из функции (step out)",
    "debugger::Pause": "Пауза",
    "debugger::Restart": "Перезапустить сессию",
    "debugger::Stop": "Остановить отладку",
    "debug_panel::ToggleFocus": "Панель отладчика",
    "editor::ToggleBreakpoint": "Точка останова",
    "editor::EditLogBreakpoint": "Log-точка / условие",
    "editor::ToggleInlayHints": "Вкл/выкл inlay hints",
    "zed::OpenKeymap": "Редактор всех биндов Zed",
}

# Дефолтные бинды отладчика (base_keymap VSCode, Linux) — их нет в keymap.json.
DEFAULT_DEBUG = [
    ("F4", "Начать отладку (выбор конфига)"),
    ("F5", "Продолжить / перезапустить последний конфиг"),
    ("Shift-F5", "Остановить отладку"),
    ("Ctrl-Shift-F5", "Перезапустить сессию"),
    ("F6", "Пауза"),
    ("F9", "Точка останова"),
    ("Shift-F9", "Log-точка / условие"),
    ("F10", "Шаг через"),
    ("F11", "Шаг внутрь"),
    ("Shift-F11", "Выйти из функции"),
]


def strip_comments(text: str) -> str:
    """Убирает // комментарии вне строк и висячие запятые (JSONC → JSON)."""
    out, i, in_str = [], 0, False
    while i < len(text):
        c = text[i]
        if in_str:
            out.append(c)
            if c == "\\":
                out.append(text[i + 1])
                i += 1
            elif c == '"':
                in_str = False
        elif c == '"':
            in_str = True
            out.append(c)
        elif text.startswith("//", i):
            while i < len(text) and text[i] != "\n":
                i += 1
            continue
        else:
            out.append(c)
        i += 1
    return re.sub(r",(\s*[}\]])", r"\1", "".join(out))


def sections(text: str) -> dict[tuple[int, str], str]:
    """(номер блока, бинд) → раздел по ближайшему сверху `// --- имя ---`.

    Блоки считаются по "context": один и тот же бинд в разных блоках
    (space r b в общем и в Typst-блоке) попадает в свой раздел.
    """
    result, block, current = {}, -1, None
    for line in text.splitlines():
        if re.match(r'\s*"context"\s*:', line):
            block, current = block + 1, None
            continue
        m = re.match(r"\s*//\s*---\s*(.+?)\s*(---.*)?$", line)
        if m:
            # Заголовок до первого двоеточия: «задачи: пикер на всё…» → «задачи».
            current = m.group(1).split(":")[0].rstrip(" -—,")
            continue
        m = re.match(r'\s*"([^"]+)"\s*:', line)
        if m and block >= 0:
            result.setdefault((block, m.group(1)), current)
    return result


def pretty_key(key: str) -> str:
    key = key.replace("space", "␣")
    return re.sub(r"shift-(\w)", lambda m: m.group(1).upper(), key)


def describe(action) -> str | None:
    if action is None:
        return None
    if isinstance(action, list):
        name, arg = action[0], (action[1] if len(action) > 1 else None)
        if name == "task::Spawn":
            return "Задача: " + arg["task_name"] if arg and "task_name" in arg else "Пикер задач"
        if name == "workspace::SendKeystrokes":
            return "Закрыть все терминалы" if "ctrl-w a" in arg else f"Клавиши: {arg}"
        return name
    return ACTIONS.get(action, action)


def context_note(ctx: str) -> str:
    m = re.search(r"extension == (\w+)", ctx)
    return f"только .{m.group(1)}" if m else ""


def main() -> None:
    raw = KEYMAP.read_text()
    blocks = json.loads(strip_comments(raw))
    where = sections(raw)

    rows: dict[str, list[tuple[str, str]]] = {}
    for index, block in enumerate(blocks):
        note = context_note(block.get("context", ""))
        for key, action in block.get("bindings", {}).items():
            desc = describe(action)
            if desc is None:
                continue
            section = where.get((index, key))
            if note:
                section = f"{section} ({note})" if section else note.capitalize()
            section = section or "Прочее"
            rows.setdefault(section, []).append((pretty_key(key), desc))

    lines = [
        "# Бинды Zed",
        "",
        f"Сгенерировано из `{KEYMAP}` (␣ — пробел/leader, заглавная буква — с Shift).",
        "После ␣ через 200 мс всплывает which-key с подсказками; все бинды Zed — ␣ h k. Превью этой таблицы — ctrl-shift-v.",
        "",
    ]
    for section, items in [*rows.items(), ("Отладчик — дефолтные F-клавиши", DEFAULT_DEBUG)]:
        width = max(len(k) for k, _ in items) + 2
        lines += [f"## {section}", "", f"| {'Клавиши'.ljust(width)} | Действие |", f"|{'-' * (width + 2)}|----------|"]
        lines += [f"| {('`' + k + '`').ljust(width)} | {d} |" for k, d in items]
        lines.append("")

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text("\n".join(lines))
    print(OUT)
    if "--no-open" not in sys.argv:
        subprocess.run(["zeditor", str(OUT)], check=False)


if __name__ == "__main__":
    main()
