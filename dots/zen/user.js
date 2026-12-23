// Zen: a see-through window. Linked into the profile as user.js, which Zen
// reads on every start (about:config shows the result).

// Zen's own UI — sidebar, toolbars, the frame around the page — drawn with
// alpha, so the desktop shows through; niri blurs it (config.d/90-user-extra).
user_pref("zen.widget.linux.transparency", true);
user_pref("widget.transparent_windows", true);

// Keep webpage backgrounds opaque. user.js reapplies this on every start.
user_pref("browser.tabs.allow_transparent_browser", false);

// userChrome.css / userContent.css from the profile's chrome/ folder.
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
