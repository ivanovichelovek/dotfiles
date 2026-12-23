-- Renders $XDG_RUNTIME_DIR/focused-app.json, written by ~/.local/bin/focused-app-watch:
-- { label = program name, app_id = niri app id, title = window title }.
-- Polling a tmpfs file is cheap and keeps all the /proc and terminal logic in Python.

local MAX_CHARS = 40
local path = (noctalia.getenv("XDG_RUNTIME_DIR") or "/run/user/1000") .. "/focused-app.json"

local lastRaw = nil
local iconCache = {}

local function iconFor(appId)
  if appId == nil or appId == "" or noctalia.appIconPath == nil then
    return nil
  end
  local cached = iconCache[appId]
  if cached == nil then
    cached = noctalia.appIconPath(appId, 16) or false
    iconCache[appId] = cached
  end
  return cached or nil
end

local function shorten(s)
  if utf8.len(s) ~= nil and utf8.len(s) > MAX_CHARS then
    return string.sub(s, 1, utf8.offset(s, MAX_CHARS) - 1) .. "…"
  end
  return s
end

local function refresh()
  local raw = noctalia.readFile(path)
  if raw == lastRaw then
    return
  end
  lastRaw = raw
  local data = raw and noctalia.json.decode(raw)
  if type(data) ~= "table" or (data.label or "") == "" then
    barWidget.setVisible(false)
    return
  end
  barWidget.setVisible(true)
  local icon = iconFor(data.app_id)
  if icon then
    barWidget.setImage(icon, false, 16)
  else
    barWidget.setGlyph("app-window")
  end
  barWidget.setText(shorten(data.label))
  if data.title and data.title ~= "" then
    barWidget.setTooltip(data.title)
  else
    barWidget.clearTooltip()
  end
end

local function safeRefresh()
  local ok, err = pcall(refresh)
  if not ok then
    noctalia.writeFile("/tmp/focused-app-widget.err", tostring(err))
  end
end

function update()
  safeRefresh()
end

noctalia.setUpdateInterval(250)
safeRefresh()
