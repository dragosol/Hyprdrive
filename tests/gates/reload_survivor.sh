#!/usr/bin/env bash
# reload_survivor -- a reload with Mosaic on and windows parked on specials never shown: the compositor lives.
# Protects the owner's rule "never crash the compositor" and the Reload
# Hyprdrive button (1.9.73): fedora's Hyprland died three times at a live
# reload (cores 4566 12-14, 348395 12-16, 4822 12-18), SEGV in
# CConfigManager::postConfigReload emitting into code that was no longer
# mapped. removeAlgo swaps the layout only on live workspaces
# (updateWorkspaceLayouts skips an inert one or one with no monitor); a Mosaic
# object left behind kept its config.reloaded listener into the unloaded .so.
# Asserts, with general:layout = mosaic:
#   0. a window on desktop 1, one parked on special:tray (silent, never shown,
#      as rules.lua parks xembedsniproxy), one on special:scratchpad shown and
#      hidden again, one on desktop 2 then closed
#   1. plugin unload, plugin load (its config reload), then a config reload:
#      the compositor answers after each, hyprdrive listed again
#   2. no core dump at stop
# Also reports (not a check) any "outlives the unload" line of the build's own
# log, which names the workspace a surviving Mosaic object was on.
# Control (--control): the build before the fix -- a survivor's listener runs
# after dlclose and the compositor dies at step 1.
source "$(dirname "$0")/lib.sh"
gate_begin rsv
[ "$CONTROL" = 1 ] && [ -n "${GATE_CONTROL_SO:-}" ] && SO=$GATE_CONTROL_SO
rig_start
cfg '{general={layout="mosaic"}}'; sleep 1
alive() { hq -j monitors >/dev/null 2>&1 && echo 1 || echo 0; }
listed() { hq plugin list 2>/dev/null | grep -q '^Plugin hyprdrive' && echo 1 || echo 0; }

kw desk 700 450
kw tray 300 200
ev "hl.dispatch(hl.dsp.window.move({ window = [[address:$(addr_of tray)]], workspace = \"special:tray\", follow = false }))"; sleep 0.5
kw sp 700 450
ev "hl.dispatch(hl.dsp.window.move({ window = [[address:$(addr_of sp)]], workspace = \"special:scratchpad\", follow = false }))"; sleep 0.5
ev 'hl.dispatch(hl.dsp.workspace.toggle_special("scratchpad"))'; sleep 0.8
ev 'hl.dispatch(hl.dsp.workspace.toggle_special("scratchpad"))'; sleep 0.8
go 2; sleep 0.5; kw gone 600 400
ev "hl.dispatch(hl.dsp.window.close({ window = [[address:$(addr_of gone)]] }))"; sleep 0.8
go 1; sleep 0.5
check "0: windows parked on special:tray and special:scratchpad" \
    "$([ "$(J clients | jq -r '[.[] | select(.workspace.name == "special:tray" or .workspace.name == "special:scratchpad")] | length')" = 2 ] && echo 1)" \
    "$(J clients | jq -c '[.[] | {class, ws: .workspace.name}]')"
echo "workspaces: $(J workspaces | jq -c '[.[] | {name, monitor, windows}]')"

# RSV_CASE (exploring the trigger, 2026-12-19): dpms = the screen asleep at the
# reload; unplug = the only output gone (every workspace without a monitor).
case ${RSV_CASE:-special} in
    dpms)   hq dispatch 'hl.dsp.dpms({ action = "off" })' | head -2 ;;
    unplug) hq output remove HEADLESS-1 | head -2 ;;
esac
sleep 1; echo "case ${RSV_CASE:-special}: monitors $(J monitors all | jq -c '[.[] | {name, dpmsStatus, disabled}]')"
echo "workspaces now: $(J workspaces | jq -c '[.[] | {name, monitor, windows}]')"
hq plugin unload "$LOADED" >/dev/null 2>&1; sleep 1
check "1: unloaded: the compositor answers" "$(alive)" "no answer after the unload"
hq plugin load "$LOADED" >/dev/null 2>&1; sleep 2
check "1: loaded again (its config reload ran): answers, listed" "$(is "$(alive)$(listed)" 11)" "alive/listed $(alive)$(listed)"
hq reload >/dev/null 2>&1; sleep 1.5
check "1: a config reload after: the compositor answers" "$(alive)" "no answer after hyprctl reload"
case ${RSV_CASE:-special} in
    dpms)   hq dispatch 'hl.dsp.dpms({ action = "on" })' >/dev/null ;;
    unplug) hq output create headless HEADLESS-1 >/dev/null ;;
esac; sleep 1
check "1: the screen back: the compositor answers" "$(alive)" "no answer"
echo "survivors: $($R log 4000 2>/dev/null | grep -c 'outlives the unload')"
$R log 4000 2>/dev/null | grep 'outlives the unload' | head -5
gate_end
