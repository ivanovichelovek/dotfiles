#!/usr/bin/env python3
"""Открыть ссылку в Zen и пристыковать браузер вкладкой к колонке Zed (niri).

Zed не умеет встраивать браузер, поэтому «вкладка» делается средствами niri:
окно Zen вливается в колонку окна Zed, колонка переключается в режим вкладок
(set-column-display tabbed). Mod+Shift+W — вкладки ↔ обычный сплит.

Браузер — отдельный экземпляр Zen с собственным профилем
(~/.local/share/zed-zen-profile): основной профиль с его вкладками и сессией
не трогается, а этот стартует чистым (см. user.js там же). Окна экземпляра
получают app-id «zed-zen» (--name): по нему скрипт их находит, и правило
niri «zen → web» на них не действует.

  - окно zed-zen уже есть → ссылка открывается в нём новой вкладкой;
  - нет → запускается экземпляр;
  в обоих случаях окно затем вливается в колонку Zed.

Использование: zen-open.py <url>   (запускать, пока в фокусе окно Zed)
"""
import json
import subprocess
import sys
import time
from pathlib import Path

APP_ID = "zed-zen"
PROFILE = Path.home() / ".local/share/zed-zen-profile"
ZEN = ["zen-browser", "--name", APP_ID, "--profile", str(PROFILE)]


def niri(*args: str) -> None:
    subprocess.run(["niri", "msg", "action", *args], check=True, stdout=subprocess.DEVNULL)


def query(what: str):
    return json.loads(subprocess.run(["niri", "msg", "-j", what], check=True, capture_output=True, text=True).stdout)


def windows() -> dict[int, dict]:
    return {w["id"]: w for w in query("windows")}


def column(window) -> int | None:
    pos = (window.get("layout") or {}).get("pos_in_scrolling_layout")
    return pos[0] if pos else None


def browser_windows() -> list[dict]:
    return [w for w in windows().values() if w["app_id"] == APP_ID]


def spawn(*args: str) -> None:
    subprocess.Popen([*ZEN, *args], start_new_session=True,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def dock(browser_id: int, zed_id: int) -> None:
    """Влить окно браузера в колонку Zed и включить вкладки."""
    zed = windows()[zed_id]
    browser = windows()[browser_id]
    if browser["workspace_id"] != zed["workspace_id"]:
        workspace = next(w for w in query("workspaces") if w["id"] == zed["workspace_id"])
        target = workspace["name"] or str(workspace["idx"])
        niri("move-window-to-workspace", "--window-id", str(browser_id), "--focus", "false", target)
    niri("focus-window", "--id", str(browser_id))
    current = windows()
    zed_col, browser_col = column(current[zed_id]), column(current[browser_id])
    if browser_col != zed_col:
        # Если браузер уже стоит в колонке вместе с другими окнами (не своей),
        # сначала выносим его в отдельную колонку.
        same_column = [w for w in current.values()
                       if w["workspace_id"] == zed["workspace_id"] and column(w) == browser_col]
        if len(same_column) > 1:
            niri("expel-window-from-column")
            current = windows()
            zed_col, browser_col = column(current[zed_id]), column(current[browser_id])
        # Колонку браузера — сразу правее Zed, затем вливаем её влево.
        niri("move-column-to-index", str(zed_col if browser_col < zed_col else zed_col + 1))
        niri("consume-or-expel-window-left")
    niri("set-column-display", "tabbed")


def main() -> int:
    url = sys.argv[1]
    zed = query("focused-window")
    if not zed or zed["app_id"] != "dev.zed.Zed" or column(zed) is None:
        # Не из Zed (или Zed плавающий) — просто открыть в том же профиле.
        spawn(url)
        return 0

    existing = browser_windows()
    if existing:
        browser_id = existing[0]["id"]
        niri("focus-window", "--id", str(browser_id))
        spawn(url)  # уходит в уже запущенный экземпляр новой вкладкой
    else:
        PROFILE.mkdir(parents=True, exist_ok=True)
        spawn("--new-instance", url)
        browser_id = None
        for _ in range(200):  # до 20 с: холодный старт Zen бывает долгим
            time.sleep(0.1)
            if fresh := browser_windows():
                browser_id = fresh[0]["id"]
                break
        if browser_id is None:
            print("Zen не открыл окно за 20 с", file=sys.stderr)
            return 1

    dock(browser_id, zed["id"])
    return 0


if __name__ == "__main__":
    sys.exit(main())
