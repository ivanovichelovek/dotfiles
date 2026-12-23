"""Resolve every palette key against a .tdesktop-theme the way Telegram does:
the theme's own value, else the palette default — which may name another key,
or offer a fallback chain "#xxxxxx | otherKey"."""
import re, sys, zipfile, collections
palettes, theme = sys.argv[1:-1], sys.argv[-1]
default = {}
for path in palettes:
    for line in open(path, encoding="utf-8"):
        m = re.match(r"^(\w+):\s*([^;/]+?)\s*;", line)
        if m:
            default[m.group(1)] = m.group(2)
text = zipfile.ZipFile(theme).read("colors.tdesktop-theme").decode()
given = dict(re.findall(r"^(\w+):\s*(#[0-9a-fA-F]{6,8}|\w+);", text, re.M))
def resolve(key, seen=()):
    if key in seen:
        return None
    if key in given:
        v = given[key]
        return v.lower() if v.startswith("#") else resolve(v, seen + (key,))
    v = default.get(key)
    if v is None:
        return None
    # "#color | fallbackKey": the theme decides through the key when it has it
    parts = [p.strip() for p in v.split("|")]
    if len(parts) > 1 and parts[1] in given or (len(parts) > 1 and parts[1] in default):
        r = resolve(parts[1], seen + (key,))
        if r:
            return r
    first = parts[0]
    if first.startswith("#"):
        return None          # the palette's own colour: not ours
    m = re.match(r"(\w+)", first)
    return resolve(m.group(1), seen + (key,)) if m else None
tint = given.get("windowShadowFgFallback", "").lower()
groups = collections.defaultdict(list)
for key in sorted(default):
    if key in given:
        continue
    r = resolve(key)
    if not r:
        continue
    if r == "#00000000":
        groups["clear 00"].append(key)
    elif r == tint:
        groups["TINT"].append(key)
    elif r.endswith("ee"):
        groups["floating ee"].append(key)
for g, ks in groups.items():
    print(f"== {g} ({len(ks)})")
    print(" ".join(ks))
