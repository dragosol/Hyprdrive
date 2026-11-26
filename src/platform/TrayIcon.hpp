#pragma once

// THE TRAY ICON (owner, 2026-11-26: "a tray icon for hyprdrive so users can
// easily access their settings"). Setting: plugin:hyprdrive:general:tray_icon,
// on by default (Settings > General > Tray).
//
// Plain Hyprland: the icon is ui/tray/hyprdrive-tray, a StatusNotifierItem
// process of its own (D-Bus stays off the compositor thread), installed beside
// this .so. This module only starts it and stops it:
//   - started with its stdin on the read end of a pipe whose write end is held
//     here (close-on-exec, so nothing else Hyprland starts inherits it); the
//     helper exits on EOF, so closing that fd stops it, and an unloaded plugin
//     or a compositor that is gone -- crashed or not -- stops it too;
//   - reconciled on every config.reloaded (hdpanel reloads when the setting
//     changes: hdpanel KEY_META reload=True) and once shortly after load (a
//     bare `hyprctl plugin load` does not reload);
//   - NEVER respawned because it exited: a helper that crashed or quit stays
//     gone until the setting is turned off and on, the theme colour changes or
//     the plugin is loaded again. No crash loop.
// It is started with the theme's text colour (--color), and again when that
// changes, so the mark follows light and dark themes.
//
// Omarchy: nothing here runs. The bar button (ui/Panel.qml) is the icon, with
// its own menu, and it reads the same setting.
//
// HYPRDRIVE_TRAY=0 in the compositor's environment: never start it (test rigs
// that share the session bus with a real desktop).

namespace Hyprdrive::TrayIcon {
    // After registerConfig() and Integration::init().
    void init();
    void shutdown();
}
