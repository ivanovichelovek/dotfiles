#!/usr/bin/env python3
"""Офлайн-поиск по cppreference (space o c): символ → локальный HTML.

Живой en.cppreference.com закрыт проверкой Cloudflare («Enable JavaScript and
cookies»), w3m её не проходит. Поэтому ищем в офлайн-копии html-book
(github.com/PeterFeicht/cppreference-doc) в ~/.local/share/cppreference
по её doxygen-индексу.

Использование:
  cppref.py <запрос>   печатает путь к файлу (при нескольких совпадениях — меню)
  cppref.py --url URL  переводит ссылку cppreference.com в локальный файл
Запрос: std::vector, vector, vector::push_back, push_back, memcpy, <header>.
"""
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path.home() / ".local/share/cppreference"
REF = ROOT / "reference"
TAGS = ROOT / "cppreference-doxygen-local.tag.xml"


def html(rel: str) -> Path:
    rel = rel if rel.endswith(".html") else rel + ".html"
    return REF / (rel if rel.startswith("en/") else "en/" + rel)


def entries() -> list[tuple[str, Path]]:
    """(полное имя, файл) для классов, заголовков и их членов."""
    out = []
    for compound in ET.parse(TAGS).getroot():
        name = compound.findtext("name")
        filename = compound.findtext("filename")
        kind = compound.get("kind")
        if kind == "file":
            name = f"<{name}>"
        if filename:
            out.append((name, html(filename)))
        prefix = "" if kind == "file" else name + "::"
        for member in compound.findall("member"):
            anchor = member.findtext("anchorfile")
            if anchor:
                out.append((prefix + member.findtext("name"), html(anchor)))
    # Одно имя может встречаться несколько раз (перегрузки) — дедуп.
    seen, unique = set(), []
    for name, path in out:
        if (name, path) not in seen and path.exists():
            seen.add((name, path))
            unique.append((name, path))
    return unique


def search(query: str) -> list[tuple[str, Path]]:
    q = re.sub(r"\s+", "", query).removeprefix("std::")
    all_entries = entries()

    def bare(name: str) -> str:
        return name.removeprefix("std::")

    tiers = [
        [e for e in all_entries if bare(e[0]) == q],
        [e for e in all_entries if bare(e[0]).endswith("::" + q)],
        [e for e in all_entries if q.lower() in bare(e[0]).lower()],
    ]
    for tier in tiers:
        if tier:
            # Один и тот же файл под разными именами показываем один раз.
            by_path = {}
            for name, path in sorted(tier, key=lambda e: (len(e[0]), e[0])):
                by_path.setdefault(path, name)
            return [(name, path) for path, name in by_path.items()]
    return []


def choose(matches: list[tuple[str, Path]]) -> Path | None:
    if len(matches) == 1:
        return matches[0][1]
    shown = matches[:40]
    with open("/dev/tty", "w") as tty:
        for i, (name, path) in enumerate(shown, 1):
            print(f"{i:3}. {name:45} {path.relative_to(REF / 'en')}", file=tty)
        if len(matches) > len(shown):
            print(f"… ещё {len(matches) - len(shown)}, уточните запрос", file=tty)
        print("Номер (Enter — первый): ", end="", file=tty, flush=True)
    with open("/dev/tty") as tty_in:
        answer = tty_in.readline().strip()
    if not answer:
        return shown[0][1]
    return shown[int(answer) - 1][1] if answer.isdigit() and 0 < int(answer) <= len(shown) else None


def from_url(url: str) -> Path | None:
    m = re.match(r"https?://(?:en\.)?cppreference\.com/w/([^#?]+?)(?:\.html)?(?:[#?].*)?$", url)
    if not m:
        return None
    path = html(m.group(1))
    return path if path.exists() else None


def main() -> int:
    if not TAGS.exists():
        print(f"нет офлайн-cppreference в {ROOT}", file=sys.stderr)
        return 1
    if len(sys.argv) == 3 and sys.argv[1] == "--url":
        path = from_url(sys.argv[2])
    else:
        matches = search(" ".join(sys.argv[1:]))
        if not matches:
            print(f"cppreference: ничего не найдено по «{' '.join(sys.argv[1:])}»", file=sys.stderr)
            return 1
        path = choose(matches)
    if not path:
        return 1
    print(path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
