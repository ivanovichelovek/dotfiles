#!/usr/bin/env python3
"""Render a template for the account running this program."""
import json
from pathlib import Path
import sys
import tomllib

source, target = map(Path, sys.argv[1:])
home = str(Path.home())
text = source.read_text()
if source.suffix in (".json", ".toml"):
    text = text.replace("@HOME@", json.dumps(home, ensure_ascii=False)[1:-1])
    if source.suffix == ".toml":
        fallback = Path("/usr/share/noctalia/assets/noctalia-wallpaper.png")
        if fallback.is_file():
            for line in text.splitlines():
                if line.startswith("path = "):
                    path = tomllib.loads(line)["path"]
                    if path.startswith(home + "/Pictures/Wallpapers/") and not Path(path).is_file():
                        text = text.replace(line, f'path = "{fallback}"')
        tomllib.loads(text)
    else:
        json.loads(text)
elif source.suffix == ".desktop":
    escaped = "".join(chr(92) * 2 + c if c in '"$`' else c for c in home)
    text = text.replace("@HOME@", escaped.replace("%", "%%"))
else:
    sys.exit(f"Unknown template format: {source}")
with target.open("x") as out:
    out.write(text)
