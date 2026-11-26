#!/usr/bin/env bash
# tray -- the tray icon off Omarchy: the plugin starts ONE hyprdrive-tray, follows the setting on reload, never respawns a dead one, stops it on unload.
# Protects (owner, 2026-11-26: "a tray icon for hyprdrive so users can easily
# access their settings"; brief: default on, toggling applies live, survives a
# reload, exactly one instance, exits when the plugin goes away, no crash-loop
# respawn). Plain Hyprland only: on Omarchy the bar button is the icon.
# The rig's Hyprland has a private session bus (hl.sh); a stub
# StatusNotifierWatcher (tests/tray/stub_watcher.c) runs on it, so the item's
# registration and its menu are the real D-Bus traffic a bar would see.
# The .so and the helper are staged side by side (the plugin finds the helper
# beside itself); a stub hdpanel stands in for Quit's `hdpanel set ... false`
# (it writes the setting where the config reads it, then reloads).
# Asserts:
#   - started: one hyprdrive-tray of this instance, registered with the watcher;
#     its lock is $XDG_RUNTIME_DIR/hyprdrive/tray.lock
#   - its menu's Open Overview opens the overview (hyprctl submap = hyprdrive)
#   - three reloads with the setting unchanged: still that one pid
#   - setting off + reload: none within 2 s; on + reload: one again (a new pid)
#   - the helper killed (a crash): two reloads later still none (no respawn);
#     off + on brings one back
#   - plugin unload: none within 2 s; load again: one
#   - Quit Tray Icon in its menu: gone, the setting is off, and a reload keeps it off
#   - HYPRDRIVE_INTEGRATION=omarchy: none at all
# Control (--control): the config turns the setting off from the start -- the
# "one helper, registered" checks fail as they must.
source "$(dirname "$0")/lib.sh"
gate_begin tray
TRAY=$ROOT/.build/hyprdrive-tray
[ -x "$TRAY" ] || skip "no $TRAY (run make first)"

# Side by side, hyprtest-readable: the plugin looks for hyprdrive-tray beside its .so.
LIB=$GOUT/lib; mkdir -p "$LIB"; chmod 755 "$LIB"
install -m644 "$SO" "$LIB/hyprdrive.so"
install -m755 "$TRAY" "$LIB/hyprdrive-tray"
# Quit's hdpanel: the setting off where the config reads it, then a reload --
# what the real one does through 40-panel.lua.
cat > "$LIB/hdpanel" <<'SH'
#!/bin/sh
printf '%s\n' "$*" >> "$XDG_RUNTIME_DIR/tray-cmd.log"
[ "$1 $2 $3" = "set plugin:hyprdrive:general:tray_icon false" ] || exit 0
printf 'hl.config({ plugin = { hyprdrive = { general = { tray_icon = false } } } })\n' > "$XDG_RUNTIME_DIR/tray.lua"
exec hyprctl reload
SH
chmod 755 "$LIB/hdpanel"
cc -O1 -o "$GOUT/stub_watcher" "$ROOT/tests/tray/stub_watcher.c" $(pkg-config --cflags --libs gio-2.0 gio-unix-2.0) ||
    { echo "RESULT FAIL could not build the stub watcher"; exit 1; }
chmod 755 "$GOUT/stub_watcher"

CFG=$GOUT/tray.lua
cat > "$CFG" <<LUA
hl.monitor({ output = "HEADLESS-1", mode = "1920x1080@60", position = "0x0", scale = 1 })
hl.monitor({ output = "WL-1", mode = "1920x1080@60", position = "-1920x0", scale = 1 })
hl.config({ general = { gaps_in = 5, gaps_out = 10, border_size = 2, layout = "dwindle" },
            misc = { disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0 } })
hl.plugin.load("$LIB/hyprdrive.so")
$([ "$CONTROL" = 1 ] && echo 'hl.config({ plugin = { hyprdrive = { general = { tray_icon = false } } } })')
-- The gate's switch for the setting ($XDG_RUNTIME_DIR/tray.lua), read on every reload.
local f = io.open((os.getenv("XDG_RUNTIME_DIR") or "") .. "/tray.lua", "r")
if f then f:close(); dofile(os.getenv("XDG_RUNTIME_DIR") .. "/tray.lua") end
LUA
chmod 644 "$CFG"

# This instance's helpers: hyprtest's hyprdrive-tray processes whose
# XDG_RUNTIME_DIR is this rig's (other rigs may run beside it).
tray_pids() {
    local p
    for p in $(pgrep -u hyprtest -x hyprdrive-tray 2>/dev/null); do
        SU sh -c "tr '\\0' '\\n' < /proc/$p/environ" 2>/dev/null | grep -qx "XDG_RUNTIME_DIR=$RT" && echo "$p"
    done
}
ntray() { tray_pids | wc -l; }
ovs() { dbg search | grep -o ' overviews=[0-9]*' | head -1 | cut -d= -f2; }   # open overviews
setting() { # on|off -- the gate's switch, then a reload
    if [ "$1" = off ]; then
        SU sh -c "printf 'hl.config({ plugin = { hyprdrive = { general = { tray_icon = false } } } })\n' > '$RT/tray.lua'"
    else
        SU rm -f "$RT/tray.lua"
    fi
    hq reload >/dev/null 2>&1
}
BUS=
bus_of() { SU sh -c "tr '\\0' '\\n' < /proc/$1/environ" 2>/dev/null | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p'; }
bq() { SU env DBUS_SESSION_BUS_ADDRESS="$BUS" gdbus call --session "$@"; }
registered() { SU cat "$RT/watcher.log" 2>/dev/null | grep -c "org.kde.StatusNotifierItem-$1-1"; }

rig_start --config "$CFG" --env HYPRDRIVE_NO_OMARCHY=1
wait_for 4 '[ "$(ntray)" -ge 1 ]'
P1=$(tray_pids | head -1)
check "started: one hyprdrive-tray of this instance" "$(is "$(ntray)" 1)" "$(ntray) running"
if [ -n "$P1" ]; then
    BUS=$(bus_of "$P1")
    # The watcher on the same bus; XDG_RUNTIME_DIR=$RT so hl.sh stop ends it with the rest.
    SU env XDG_RUNTIME_DIR="$RT" DBUS_SESSION_BUS_ADDRESS="$BUS" setsid "$GOUT/stub_watcher" "$RT/watcher.log" >/dev/null 2>&1 &
    wait_for 4 '[ "$(registered "$P1")" -ge 1 ]'
    check "started: registered with the watcher as org.kde.StatusNotifierItem-$P1-1" "$(ge "$(registered "$P1")" 1)" "$(SU cat "$RT/watcher.log" 2>/dev/null | tr '\n' ' ')"
    check "its lock is \$XDG_RUNTIME_DIR/hyprdrive/tray.lock" "$(SU test -f "$RT/hyprdrive/tray.lock" && echo 1 || echo 0)" "no lock file"
    tip=$(bq --dest "org.kde.StatusNotifierItem-$P1-1" --object-path /StatusNotifierItem --method org.freedesktop.DBus.Properties.Get org.kde.StatusNotifierItem ToolTip 2>&1)
    check "tooltip is Hyprdrive <version>" "$(echo "$tip" | grep -q "Hyprdrive [0-9]" && echo 1 || echo 0)" "$tip"

    # Open Overview, from the menu, for real.
    bq --dest "org.kde.StatusNotifierItem-$P1-1" --object-path /MenuBar --method com.canonical.dbusmenu.Event -- 2 clicked "<''>" 0 >/dev/null 2>&1
    # Open: the plugin's own count (debug search: overviews=N). Not Hyprland's
    # submap -- the overview enters "hyprdrive" only when the config binds that
    # submap, and this gate's config binds nothing (gate fix 2026-11-26).
    wait_for 3 '[ "$(ovs)" = 1 ]'
    check "menu: Open Overview opens the overview" "$(is "$(ovs)" 1)" "overviews=$(ovs)"
    $R overview >/dev/null 2>&1; sleep 0.6
fi

for i in 1 2 3; do hq reload >/dev/null 2>&1; sleep 0.7; done
check "three reloads, setting unchanged: still the same one" "$(is "$(tray_pids | tr '\n' ' ')" "$P1 ")" "pids now: $(tray_pids | tr '\n' ' ')"

setting off
wait_for 2 '[ "$(ntray)" = 0 ]'
check "setting off + reload: gone within 2 s" "$(is "$(ntray)" 0)" "$(ntray) running"
setting on
wait_for 3 '[ "$(ntray)" = 1 ]'
P2=$(tray_pids | head -1)
check "setting on + reload: one again, a new one" "$( [ "$(ntray)" = 1 ] && [ "$P2" != "$P1" ] && echo 1 || echo 0)" "$(ntray) running, pid $P2 (was $P1)"

# A crash: the helper gone without the plugin closing its lifeline.
[ -n "$P2" ] && SU kill -9 "$P2" 2>/dev/null
sleep 0.5
hq reload >/dev/null 2>&1; sleep 1; hq reload >/dev/null 2>&1; sleep 1.5
check "helper killed: two reloads later, not respawned (no crash loop)" "$(is "$(ntray)" 0)" "$(ntray) running"
setting off; sleep 0.5; setting on
wait_for 3 '[ "$(ntray)" = 1 ]'
check "...and off + on brings one back" "$(is "$(ntray)" 1)" "$(ntray) running"

hq plugin unload "$LIB/hyprdrive.so" >/dev/null 2>&1
wait_for 2 '[ "$(ntray)" = 0 ]'
check "plugin unload: gone within 2 s" "$(is "$(ntray)" 0)" "$(ntray) running"
hq plugin load "$LIB/hyprdrive.so" >/dev/null 2>&1
wait_for 4 '[ "$(ntray)" = 1 ]'
check "plugin load again: one" "$(is "$(ntray)" 1)" "$(ntray) running"

P3=$(tray_pids | head -1)
if [ -n "$P3" ] && [ -n "$BUS" ]; then
    bq --dest "org.kde.StatusNotifierItem-$P3-1" --object-path /MenuBar --method com.canonical.dbusmenu.Event -- 7 clicked "<''>" 0 >/dev/null 2>&1
    wait_for 3 '[ "$(ntray)" = 0 ]'
    check "menu: Quit Tray Icon: gone" "$(is "$(ntray)" 0)" "$(ntray) running"
    check "...through hdpanel set plugin:hyprdrive:general:tray_icon false" \
        "$(SU cat "$RT/tray-cmd.log" 2>/dev/null | grep -qx 'set plugin:hyprdrive:general:tray_icon false' && echo 1 || echo 0)" "$(SU cat "$RT/tray-cmd.log" 2>/dev/null)"
    hq reload >/dev/null 2>&1; sleep 1.5
    check "...and a reload keeps it off" "$(is "$(ntray)" 0)" "$(ntray) running"
fi
rig_stop
check "exit without a core dump" "$(is "$CORES" 0)" "$(head -2 "$GOUT/stop.log" | tr '\n' ' ')"
check "nothing of this instance left after exit" "$(is "$(ntray)" 0)" "$(ntray) running"

if [ "$CONTROL" != 1 ]; then
    rig_start --config "$CFG" --env HYPRDRIVE_INTEGRATION=omarchy
    sleep 2.5
    check "Omarchy (forced): no helper -- the bar button is the icon there" "$(is "$(ntray)" 0)" "$(ntray) running"
fi
gate_end
