local wezterm = require("wezterm")
local config = wezterm.config_builder()
local act = wezterm.action

config.font = wezterm.font("JetBrains Mono Nerd Font")
config.font_size = 11.0
-- Softer glyph outlines with light hinting and grayscale antialiasing.
config.freetype_load_target = "Light"
config.freetype_render_target = "Normal"
config.default_cursor_style = "SteadyBar"
config.window_padding = { left = "21.75pt", right = "21.75pt", top = "21.75pt", bottom = "21.75pt" }
config.window_background_opacity = 0.85
config.wayland_window_background_blur = false
config.enable_tab_bar = false
config.window_close_confirmation = "NeverPrompt"
config.default_prog = { "fish" }
config.hide_tab_bar_if_only_one_tab = true
config.use_fancy_tab_bar = false
config.window_decorations = "NONE"
config.adjust_window_size_when_changing_font_size = false
config.exit_behavior = "Close"

-- Noctalia renders this palette on each wallpaper change.
local palette_dir = (os.getenv("XDG_CONFIG_HOME") or (wezterm.home_dir .. "/.config")) .. "/wezterm/colors"
config.color_scheme_dirs = { palette_dir }
-- Apply the full palette explicitly, including the ANSI colors used by shells.
local palette = wezterm.color.load_scheme(palette_dir .. "/Noctalia.toml")
config.colors = palette
wezterm.add_to_config_reload_watch_list(palette_dir .. "/Noctalia.toml")

config.keys = {
	{
		key = "c",
		mods = "CTRL",
		action = wezterm.action_callback(function(window, pane)
			if window:get_selection_text_for_pane(pane) ~= "" then
				window:perform_action(act.CopyTo("Clipboard"), pane)
			else
				window:perform_action(act.SendKey({ key = "c", mods = "CTRL" }), pane)
			end
		end),
	},
	{ key = "f", mods = "CTRL", action = act.Search({ CaseInSensitiveString = "" }) },
	{ key = "f", mods = "CTRL|SHIFT", action = act.Search({ CaseInSensitiveString = "" }) },
	{ key = "PageUp", mods = "NONE", action = act.ScrollByPage(-1) },
	{ key = "PageDown", mods = "NONE", action = act.ScrollByPage(1) },
}
for _, key in ipairs({ "+", "=", "Add" }) do
	table.insert(config.keys, { key = key, mods = "CTRL", action = act.IncreaseFontSize })
end
for _, key in ipairs({ "-", "_", "Subtract" }) do
	table.insert(config.keys, { key = key, mods = "CTRL", action = act.DecreaseFontSize })
end
for _, key in ipairs({ "0", "Numpad0" }) do
	table.insert(config.keys, { key = key, mods = "CTRL", action = act.ResetFontSize })
end
return config
