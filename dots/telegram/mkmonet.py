"""A Telegram-for-Android theme in Monet references (n1_900, a1_300 …) for
clients that resolve them against the system palette — AyuGram, exteraGram.
Android builds that palette from the phone's own wallpaper, so the theme
follows it with nothing regenerated.

Base: the client's own monet_dark.attheme, for the keys only it has; on top,
the roles colors.attheme gives each key, turned into system tones the way the
desktop theme is built: a tinted dark grey, not black, and an accent bright
enough that links stand out.

    python3 mkmonet.py colors.attheme ayugram-monet-dark.attheme noctalia-monet.attheme

ayugram-monet-dark.attheme is assets/monet_dark.attheme from AyuGram 12.5.1.
"""
import re
import sys

roles_file, base_file, out_file = sys.argv[1:4]

TONES = {
    "surface_container_lowest": "n1_900",
    "surface_container_low": "n1_900",
    "surface_container": "n2_900",
    "surface_container_high": "n2_800",
    "surface_container_highest": "n2_700",
    "on_surface": "n1_50",
    "on_surface_variant": "n2_200",
    "primary": "a1_300",
    "primary_container": "a1_700",
    "on_primary_container": "a1_100",
    "error": "mRed200",
}

base = {}
order = []
for line in open(base_file).read().splitlines():
    if "=" in line:
        key, value = line.split("=", 1)
        base[key] = value
        order.append(key)

pattern = re.compile(r"^#([0-9a-f]{2})\{\{colors\.([a-z_]+)\.default\.hex_stripped\}\}$")
changed = 0
for line in open(roles_file).read().splitlines():
    if "=" not in line:
        continue
    key, value = line.split("=", 1)
    m = pattern.match(value)
    if not m:
        continue
    alpha, role = int(m.group(1), 16), m.group(2)
    tone = TONES.get(role)
    if tone is None:
        continue
    if alpha == 0:
        value = "0"
    elif alpha < 0xF8:
        value = f"{tone} (a={max(1, round(alpha / 255 * 100))})"
    else:
        value = tone
    if key not in base:
        order.append(key)
    base[key] = value
    changed += 1

# The chat background: the client's own is n1_900 darkened further, which
# reads as black. A four-colour gradient of the palette's dark tones instead —
# tinted by the wallpaper, as the desktop's chat background is the wallpaper.
# Incoming bubbles a step darker than that, so they still stand off it.
CHAT = {
    "chat_wallpaper": "a1_800",
    "chat_wallpaper_gradient_to": "a3_800",
    "key_chat_wallpaper_gradient_to2": "a2_800",
    "key_chat_wallpaper_gradient_to3": "n2_800",
    "chat_inBubble": "n2_900 (a=90)",
    "chat_inBubbleSelected": "n2_900 (a=80)",
}
for key, value in CHAT.items():
    if key not in base:
        order.append(key)
    base[key] = value

with open(out_file, "w") as fh:
    for key in order:
        fh.write(f"{key}={base[key]}\n")
print(f"{len(order)} keys, {changed} from the desktop roles")
