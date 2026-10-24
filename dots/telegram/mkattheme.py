"""Turn the keys of a reference .attheme into a Noctalia template, a role per
key by its name (Telegram's naming is regular), falling back on the role its
colour played in the reference."""
import re, sys

# python3 mkattheme.py reference-keys.attheme colors.attheme
#   reference-keys.attheme: a theme from @my_themes_bot, its background cut off
src, dst = sys.argv[1], sys.argv[2]
raw = open(src, "rb").read().split(b"\nWPS")[0].decode()
FG, ACC, BG = "d3b8b3", "832121", "260808"

TEXTY = re.compile(r"(text|title|icon|name|fg|line|link|clock|views|hint|placeholder|check$|send|menu|time|date|status|subtitle|label|cursor|arrow|tick|search$|selector$|caption|duration|message$|loader$|counterText)", re.I)
FILLY = re.compile(r"(background|bubble|bg$|shadow|circle|unreadCounter$|counterBackground|panel$|track$|thumb$|fill$|divider|button$)", re.I)
QUIET = ("Gray", "gray", "Placeholder", "Hint", "hint", "Time", "Date", "Status",
         "SubText", "Subtitle", "Secondary", "Muted", "Archived", "Views", "Clock")
ACCENT_FILL = ("actionBackground", "unreadCounter", "Checked", "checkbox", "radio",
               "featuredStickers_addButton", "goDownButtonCounterBackground",
               "chats_onlineCircle", "fill", "Fill", "chats_sentCheck", "Active")
STROKE = ("Progress", "Seekbar", "Link", "link", "chats_verified", "chats_pinned",
          "switchTrackChecked", "Cursor", "Handle", "radioBackgroundChecked",
          "checkboxSquareBackground", "fastScrollActive", "chat_outPreviewLine",
          "chat_inPreviewLine", "chat_inReplyLine", "chat_outReplyLine", "Unread")
BARS = ("actionBar", "chat_messagePanel", "chat_emojiPanel", "dialogBackground",
        "Submenu", "chats_menuBackground", "chat_topPanel", "inappPlayer",
        "returnToCall", "chat_searchPanel", "chat_attach")

OVERRIDES = {
    "chats_message": "on_surface_variant",
    "chats_draft": "error",
    "chat_emojiSearchBackground": "surface_container_highest",
    "dialogSearchBackground": "surface_container_highest",
    "chats_unreadCounterText": "on_primary_container",
    "chats_unreadCounterMuted": "surface_container_highest",
    "chats_actionIcon": "on_primary_container",
}


def role(key, rgb):
    if key in OVERRIDES:
        return OVERRIDES[key]
    out = "Out" in key or key.startswith("chat_out")
    filly = bool(FILLY.search(key)) and not key.lower().endswith(("text", "icon", "title"))
    texty = not filly and (bool(TEXTY.search(key)) or rgb == FG)
    if key in ("windowBackgroundWhite", "chats_menuBackground"):
        return "surface_container"
    if key.startswith("windowBackgroundGray") or key in ("graySection",):
        return "surface_container_low"
    if key.startswith("chat_outBubble"):
        return "primary_container"
    if key.startswith("chat_inBubble"):
        return "surface_container_high"
    if not filly and ("Link" in key or "link" in key):
        return "primary"        # in both bubbles: a link must stand out
    if not filly and any(s in key for s in STROKE):
        return "on_primary_container" if out else "primary"
    if texty:
        if out:
            return "on_primary_container"
        if any(q.lower() in key.lower() for q in QUIET):
            return "on_surface_variant"
        return "on_surface"
    if any(b in key for b in BARS):
        return "surface_container_high"
    if any(a in key for a in ACCENT_FILL) or (filly and rgb == FG):
        return "primary_container"
    return "primary_container" if rgb == ACC else "surface_container"

lines = []
for line in raw.splitlines():
    if "=" not in line:
        continue
    key, value = line.split("=", 1)
    if not value.lstrip("-").isdigit():
        lines.append(line)
        continue
    n = int(value) & 0xFFFFFFFF
    alpha, rgb = f"{n >> 24:02x}", f"{n & 0xFFFFFF:06x}"
    if rgb not in (FG, ACC, BG):
        lines.append(f"{key}=#{n:08x}")          # black, white, red: as they are
        continue
    lines.append(f"{key}=#{alpha}{{{{colors.{role(key, rgb)}.default.hex_stripped}}}}")
open(dst, "w").write("\n".join(lines) + "\n")
print(len(lines), "keys")
