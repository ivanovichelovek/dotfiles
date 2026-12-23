#!/usr/bin/env python3
"""cph — аналог Competitive Programming Helper для Zed (через tasks.json).

Раскладка тестов: <dir>/tests/<stem>/<N>.in и <N>.out рядом с исходником,
где <stem> — имя файла без расширения (A1.cpp -> tests/A1/).

  cph.py test   FILE [N...]      компиляция + прогон тестов (все или выбранные)
  cph.py run    FILE             компиляция + интерактивный запуск
  cph.py new    FILE             создать следующий пустой тест и открыть в Zed
  cph.py edit   FILE             открыть все файлы тестов в Zed
  cph.py listen [DIR]            приём задач из Competitive Companion (порт 27121)
  cph.py stress FILE [-n N]      стресс: <stem>_gen.* + <stem>_brute.* против FILE

Переменные окружения: CPH_CXX (clang++), CPH_CXXFLAGS, CPH_TL (сек, 2),
CPH_PORT (27121), CPH_EXT (cpp — расширение новых файлов в listen).
"""

import hashlib
import json
import os
import re
import tempfile
import shlex
import shutil
import subprocess
import sys
import time
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

CXX = os.environ.get("CPH_CXX", "clang++")
CXXFLAGS = shlex.split(
    os.environ.get(
        "CPH_CXXFLAGS",
        "-std=c++23 -O2 -Wall -Wextra -Wshadow -DLOCAL -fsanitize=address,undefined -fno-sanitize-recover=all -g",
    )
)
DEFAULT_TL = float(os.environ.get("CPH_TL", "2"))
PORT = int(os.environ.get("CPH_PORT", "27121"))
NEW_EXT = os.environ.get("CPH_EXT", "cpp")
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "cph"
EDITOR = shutil.which("zeditor") or shutil.which("zed")

TTY = sys.stdout.isatty() or os.environ.get("ZED_TERM") or os.environ.get("CPH_COLOR")
def c(code, s):
    return f"\033[{code}m{s}\033[0m" if TTY else s
GREEN, RED, YELLOW, BLUE, DIM, BOLD = "32;1", "31;1", "33;1", "34;1", "2", "1"

TEMPLATE = """#include <bits/stdc++.h>
using namespace std;

void solve() {
}

int main() {
  ios::sync_with_stdio(false);
  cin.tie(nullptr);
  int t = 1;
  // cin >> t;
  while (t--) solve();
}
"""


# ---------------------------------------------------------------- compile ---

def compile_src(src: Path) -> list[str] | None:
    """Возвращает команду запуска или None при ошибке компиляции."""
    ext = src.suffix
    if ext == ".py":
        return [sys.executable, str(src)]
    if ext not in (".cpp", ".cc", ".cxx", ".c"):
        sys.exit(f"Неизвестный тип файла: {src}")
    CACHE.mkdir(parents=True, exist_ok=True)
    compiler = CXX if ext != ".c" else CXX.replace("++", "")
    flags = CXXFLAGS if ext != ".c" else [f for f in CXXFLAGS if not f.startswith("-std=c++")]
    key = hashlib.sha1(
        (str(src.resolve()) + src.read_text(errors="replace") + compiler + " ".join(flags)).encode()
    ).hexdigest()[:16]
    binary = CACHE / f"{src.stem}-{key}"
    if binary.exists():
        return [str(binary)]
    print(c(DIM, f"$ {compiler} {' '.join(flags)} {src.name}"), flush=True)
    t0 = time.monotonic()
    r = subprocess.run([compiler, *flags, str(src), "-o", str(binary)])
    if r.returncode != 0:
        print(c(RED, "Compilation error"))
        return None
    for old in CACHE.glob(f"{src.stem}-*"):  # чистим старые бинарники этого файла
        if old != binary:
            old.unlink(missing_ok=True)
    print(c(DIM, f"compiled in {time.monotonic() - t0:.1f}s"))
    return [str(binary)]


# ------------------------------------------------------------------- run ---

def run_once(cmd, inp: bytes, tl: float):
    """-> (stdout, stderr, exitcode | None при TL, time, maxrss_mb)"""
    env = dict(os.environ, ASAN_OPTIONS="detect_leaks=0:" + os.environ.get("ASAN_OPTIONS", ""))
    with tempfile.TemporaryFile() as fi, tempfile.TemporaryFile() as fo, tempfile.TemporaryFile() as fe:
        fi.write(inp)
        fi.seek(0)
        t0 = time.monotonic()
        p = subprocess.Popen(cmd, stdin=fi, stdout=fo, stderr=fe, env=env)
        deadline = t0 + tl * 2 + 1  # запас сверх TL: показываем реальное время
        code, ru = None, None
        while True:
            pid, status, ru = os.wait4(p.pid, os.WNOHANG)
            if pid:
                code = os.waitstatus_to_exitcode(status)
                break
            if time.monotonic() > deadline:
                p.kill()
                _, _, ru = os.wait4(p.pid, 0)
                break
            time.sleep(0.002)
        dt = time.monotonic() - t0
        p.returncode = code if code is not None else -9  # чтобы Popen не ждал повторно
        fo.seek(0)
        fe.seek(0)
        return fo.read(), fe.read(), code, dt, ru.ru_maxrss / 1024


def tokens_equal(a: str, b: str) -> bool:
    ta, tb = a.split(), b.split()
    if len(ta) != len(tb):
        return False
    for x, y in zip(ta, tb):
        if x == y:
            continue
        try:  # вещественные числа с точностью 1e-6
            fx, fy = float(x), float(y)
        except ValueError:
            return False
        if not ("." in x or "." in y or "e" in x.lower()):
            return False
        if abs(fx - fy) > 1e-6 * max(1.0, abs(fy)):
            return False
    return True


def show_block(title, text, limit=40):
    lines = text.rstrip("\n").split("\n")
    print(c(DIM, f"  {title}:"))
    for ln in lines[:limit]:
        print("    " + ln)
    if len(lines) > limit:
        print(c(DIM, f"    ... ещё {len(lines) - limit} строк"))


def show_diff(expected, got, limit=40):
    el, gl = expected.rstrip().split("\n"), got.rstrip().split("\n")
    w = min(max((len(x) for x in el), default=8), 40)
    print(c(DIM, f"  {'expected':<{w}} │ got"))
    for i in range(min(max(len(el), len(gl)), limit)):
        e = el[i] if i < len(el) else ""
        g = gl[i] if i < len(gl) else ""
        same = e.split() == g.split()
        mark = "  " if same else c(RED, "≠ ")
        g_s = g if same else c(RED, g)
        print(f"{mark}{e[:w]:<{w}} │ {g_s}")
    if max(len(el), len(gl)) > limit:
        print(c(DIM, "  ..."))


# ------------------------------------------------------------------ tests ---

def tests_dir(src: Path) -> Path:
    return src.parent / "tests" / src.stem


def list_tests(src: Path) -> list[tuple[str, Path, Path]]:
    d = tests_dir(src)
    if not d.is_dir():
        return []
    ins = sorted(d.glob("*.in"), key=lambda p: [int(t) if t.isdigit() else t
                                                  for t in re.split(r"(\d+)", p.stem)])
    return [(p.stem, p, p.with_suffix(".out")) for p in ins]


def problem_tl(src: Path) -> float:
    meta = tests_dir(src) / "meta.json"
    try:
        return json.loads(meta.read_text()).get("timeLimit", DEFAULT_TL * 1000) / 1000
    except (OSError, ValueError):
        return DEFAULT_TL


def cmd_test(src: Path, only: list[str]) -> int:
    tests = list_tests(src)
    if only:
        tests = [t for t in tests if t[0] in only]
    if not tests:
        print(c(YELLOW, f"Нет тестов в {tests_dir(src)}"))
        print("Запусти `cph listen` и нажми Competitive Companion в браузере,")
        print("или создай тест задачей «CP: New test».")
        return 1
    cmd = compile_src(src)
    if cmd is None:
        return 1
    tl = problem_tl(src)
    print(c(BOLD, f"\n{src.name}: {len(tests)} тест(ов), TL {tl:g}s\n"))
    passed = 0
    for name, fin, fout in tests:
        inp = fin.read_bytes()
        out, err, code, dt, mem = run_once(cmd, inp, tl)
        got = out.decode(errors="replace")
        exp = fout.read_text(errors="replace") if fout.exists() else None
        stat = f"{dt * 1000:6.0f}ms {mem:6.1f}MB"
        if code is None or (code == 0 and dt > tl):
            verdict = c(YELLOW, "TLE")
        elif code != 0:
            verdict = c(RED, f"RE ({code})")
        elif exp is None:
            verdict = c(BLUE, "??")
        elif tokens_equal(got, exp):
            verdict = c(GREEN, "OK")
        else:
            verdict = c(RED, "WA")
        ok = verdict == c(GREEN, "OK")
        passed += ok
        print(f"{c(BOLD, 'Test ' + name):<20} {verdict:<18} {c(DIM, stat)}")
        if not ok:
            show_block("input", inp.decode(errors="replace"), 20)
            if exp is not None and code == 0 and dt <= tl:
                show_diff(exp, got)
            else:
                show_block("output", got)
                if exp is None:
                    print(c(DIM, f"  (нет {fout.name}; сохранить вывод: cph accept)"))
        if err.strip():
            show_block("stderr", err.decode(errors="replace"), 30)
        if not ok:
            print()
    color = GREEN if passed == len(tests) else RED
    print(c(color, f"\n=== {passed}/{len(tests)} passed ==="))
    return 0 if passed == len(tests) else 1


def cmd_accept(src: Path) -> int:
    """Записать текущий вывод программы как .out для тестов без ответа."""
    cmd = compile_src(src)
    if cmd is None:
        return 1
    for name, fin, fout in list_tests(src):
        if not fout.exists():
            out, _, code, _, _ = run_once(cmd, fin.read_bytes(), problem_tl(src))
            if code == 0:
                fout.write_bytes(out)
                print(f"{fout} сохранён")
    return 0


def cmd_run(src: Path) -> int:
    cmd = compile_src(src)
    if cmd is None:
        return 1
    print(c(DIM, "— ввод, затем Ctrl-D —"))
    t0 = time.monotonic()
    code = subprocess.call(cmd)
    print(c(DIM, f"\n— exit {code}, {time.monotonic() - t0:.2f}s —"))
    return code


def open_in_editor(paths):
    if EDITOR:
        subprocess.Popen([EDITOR, *map(str, paths)])
    else:
        print("\n".join(map(str, paths)))


def cmd_new(src: Path) -> int:
    d = tests_dir(src)
    d.mkdir(parents=True, exist_ok=True)
    nums = [int(p.stem) for p in d.glob("*.in") if p.stem.isdigit()]
    n = max(nums, default=0) + 1
    fin, fout = d / f"{n}.in", d / f"{n}.out"
    fin.touch()
    fout.touch()
    print(f"Создан тест {n}: {fin}")
    open_in_editor([fin, fout])
    return 0


def cmd_edit(src: Path) -> int:
    files = [p for _, fi, fo in list_tests(src) for p in (fi, fo) if p.exists()]
    if not files:
        return cmd_new(src)
    open_in_editor(files)
    return 0


# ----------------------------------------------------------------- stress ---

def find_helper(src: Path, suffix: str) -> Path | None:
    for ext in (".cpp", ".py", ".cc", ".c"):
        p = src.parent / f"{src.stem}{suffix}{ext}"
        if p.exists():
            return p
    return None


def cmd_stress(src: Path, iters: int) -> int:
    gen, brute = find_helper(src, "_gen"), find_helper(src, "_brute")
    if not gen or not brute:
        print(c(YELLOW, f"Нужны {src.stem}_gen.(cpp|py) и {src.stem}_brute.(cpp|py) рядом с {src.name}"))
        print("Генератор получает seed первым аргументом и печатает тест в stdout.")
        for p, body in ((src.parent / f"{src.stem}_gen.py",
                         "import random, sys\nrandom.seed(int(sys.argv[1]))\n\nn = random.randint(1, 10)\nprint(n)\nprint(*[random.randint(1, 10) for _ in range(n)])\n"),
                        (src.parent / f"{src.stem}_brute.cpp", TEMPLATE)):
            if not p.exists():
                p.write_text(body)
                print(f"Создан шаблон {p.name}")
        open_in_editor([p for p in (src.parent / f"{src.stem}_gen.py", src.parent / f"{src.stem}_brute.cpp")])
        return 1
    cmds = [compile_src(x) for x in (src, gen, brute)]
    if None in cmds:
        return 1
    main_cmd, gen_cmd, brute_cmd = cmds
    tl = problem_tl(src)
    for i in range(1, iters + 1):
        g = subprocess.run([*gen_cmd, str(i)], capture_output=True)
        if g.returncode != 0:
            print(c(RED, f"Генератор упал на seed {i}"))
            print(g.stderr.decode(errors="replace"))
            return 1
        inp = g.stdout
        b_out, _, b_code, _, _ = run_once(brute_cmd, inp, 60)
        m_out, m_err, m_code, dt, _ = run_once(main_cmd, inp, tl)
        bad = None
        if m_code is None or dt > tl:
            bad = "TLE"
        elif m_code != 0:
            bad = f"RE ({m_code})"
        elif b_code != 0:
            print(c(YELLOW, f"brute упал на seed {i}, пропуск"))
            continue
        elif not tokens_equal(m_out.decode(errors="replace"), b_out.decode(errors="replace")):
            bad = "WA"
        if bad:
            print(f"\r{c(RED, bad)} на seed {i}" + " " * 20)
            d = tests_dir(src)
            d.mkdir(parents=True, exist_ok=True)
            n = max([int(p.stem) for p in d.glob("*.in") if p.stem.isdigit()], default=0) + 1
            (d / f"{n}.in").write_bytes(inp)
            (d / f"{n}.out").write_bytes(b_out)
            show_block("input", inp.decode(errors="replace"), 30)
            show_diff(b_out.decode(errors="replace"), m_out.decode(errors="replace"))
            if m_err.strip():
                show_block("stderr", m_err.decode(errors="replace"), 30)
            print(c(DIM, f"\nТест сохранён как tests/{src.stem}/{n}.in"))
            return 1
        print(f"\r{c(GREEN, 'OK')} {i}/{iters}", end="", flush=True)
    print(c(GREEN, f"\nВсе {iters} тестов совпали с brute"))
    return 0


# ----------------------------------------------------------------- listen ---

def pick_file(root: Path, name: str) -> Path:
    """'A. Title' / 'A1. Title' -> существующий A*.cpp или новый A.cpp."""
    m = re.match(r"\s*(?:Problem\s+)?([A-Za-z]\d*)\b", name)
    letter = m.group(1).upper() if m else re.sub(r"\W+", "_", name).strip("_")[:30]
    exts = (".cpp", ".cc", ".py", ".c")
    exact = [root / f"{letter}{e}" for e in exts if (root / f"{letter}{e}").exists()]
    if exact:
        return exact[0]
    cands = sorted(p for p in root.iterdir()
                   if p.suffix in exts and re.fullmatch(rf"{re.escape(letter)}\d*", p.stem, re.I)
                   and not p.stem.endswith(("_gen", "_brute")))
    if len(cands) == 1:
        return cands[0]
    if len(cands) > 1:
        print(c(YELLOW, f"  несколько кандидатов для {letter}: {[p.name for p in cands]}, беру {cands[0].name}"))
        return cands[0]
    return root / f"{letter}.{NEW_EXT}"


def cmd_listen(root: Path) -> int:
    class Handler(BaseHTTPRequestHandler):
        def do_POST(self):
            body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
            self.send_response(200)
            self.end_headers()
            try:
                data = json.loads(body)
            except ValueError:
                return
            src = pick_file(root, data.get("name", "problem"))
            created = not src.exists()
            if created:
                src.write_text(TEMPLATE if src.suffix != ".py" else "")
            elif src.stat().st_size == 0 and src.suffix != ".py":
                src.write_text(TEMPLATE)
            d = tests_dir(src)
            if d.exists():
                for p in list(d.glob("*.in")) + list(d.glob("*.out")):
                    p.unlink()
            d.mkdir(parents=True, exist_ok=True)
            for i, t in enumerate(data.get("tests", []), 1):
                (d / f"{i}.in").write_text(t["input"])
                (d / f"{i}.out").write_text(t["output"])
            meta = {k: data.get(k) for k in ("name", "group", "url", "timeLimit", "memoryLimit")}
            (d / "meta.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2))
            print(f"{c(GREEN, '✓')} {data.get('name')}  →  {src.name}"
                  f"  ({len(data.get('tests', []))} тестов, TL {data.get('timeLimit', 0) / 1000:g}s)"
                  + (c(DIM, "  [создан]") if created else ""), flush=True)
            open_in_editor([src])

        def log_message(self, *a):
            pass

    try:
        srv = HTTPServer(("127.0.0.1", PORT), Handler)
    except OSError as e:
        print(c(RED, f"Порт {PORT} занят ({e}). Уже запущен listen или VS Code cph?"))
        return 1
    print(c(BOLD, f"Жду Competitive Companion на :{PORT}, папка {root}"))
    print(c(DIM, "Ctrl-C — выход"), flush=True)
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
    return 0


# ------------------------------------------------------------------- main ---

def main():
    args = sys.argv[1:]
    if not args or args[0] in ("-h", "--help"):
        print(__doc__)
        return 0
    cmd, rest = args[0], args[1:]
    if cmd == "listen":
        return cmd_listen(Path(rest[0] if rest else ".").resolve())
    if not rest:
        sys.exit(f"cph {cmd}: нужен путь к файлу")
    src = Path(rest[0]).resolve()
    if not src.exists():
        sys.exit(f"Нет файла {src}")
    if cmd == "test":
        return cmd_test(src, rest[1:])
    if cmd == "run":
        return cmd_run(src)
    if cmd == "new":
        return cmd_new(src)
    if cmd == "edit":
        return cmd_edit(src)
    if cmd == "accept":
        return cmd_accept(src)
    if cmd == "stress":
        n = int(rest[rest.index("-n") + 1]) if "-n" in rest else 500
        return cmd_stress(src, n)
    sys.exit(f"Неизвестная команда {cmd}")


if __name__ == "__main__":
    sys.exit(main())
