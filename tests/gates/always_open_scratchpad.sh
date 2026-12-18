#!/usr/bin/env bash
# always_open_scratchpad -- the dock menu's "Always Open in" row has a Scratchpad chip: a listed app's new main windows open on the scratchpad, shown and focused.
#
# Owner, fedora, 2026-12-18: "dock context menu feature needed: open in ->
# scratchpad" (his pick: a third "Always Open in" chip). Exclusive with the
# Empty Workspace chip and with Get Info's Never Move to Scratchpad.
#
# Fixture: autohide off, a state dir of its own, one "other" window and one
# kitty window on desktop 1.
#   1. kitty's menu shows the Scratchpad chip, off; a click turns it on (the
#      menu stays up), and kitty is in `scratchpad-apps`
#   2. the Empty Workspace chip: on, and Scratchpad off (exclusive)
#   3. the Scratchpad chip again: on, and Empty Workspace off
#   4. a new kitty window: on special:scratchpad, the scratchpad shown, it
#      focused; the first kitty stays on desktop 1
#   5. Get Info's Never Move to Scratchpad (by its list): ticking it takes
#      kitty off `scratchpad-apps` -- checked on the files, through the chip
#      toggles' own store (the chip reads off after the menu reopens)
source "$(dirname "$0")/lib.sh"
gate_begin aos
rig_start --env "XDG_STATE_HOME=/tmp/hl-$HL_NAME/state"
SU mkdir -p "/tmp/hl-$HL_NAME/state/hyprdrive"
ST=/tmp/hl-$HL_NAME/state/hyprdrive
cfg '{plugin={hyprdrive={dock={autohide=false}}}}'
go 1
dm() { dbg dockmenu; }
centre() { set -- $(echo "$1" | tr ',x' '  '); echo "$(( $1 + $3 / 2 )) $(( $2 + $4 / 2 ))"; }
box_of() { dm | grep -o "$1 [-0-9]*,[-0-9]* [0-9]*x[0-9]*" | head -1 | awk '{print $(NF-1), $NF}'; }
chip() { dm | grep '"Always Open in"' | grep -o "| $1 [-0-9]*,[-0-9]* [0-9]*x[0-9]*[a-z ]*" | head -1; }
chipbox() { chip "$1" | grep -o '[-0-9]*,[-0-9]* [0-9]*x[0-9]*' | head -1; }
chipon() { chip "$1" | grep -q ' on' && echo 1 || echo 0; }
park() { $R ptr move $1 $2 >/dev/null; sleep 1.2; }
esc() { $R ptr move 700 300 >/dev/null; sleep 0.3; $R ptr click left >/dev/null; sleep 0.8; }
listed() { SU cat "$ST/$1" 2>/dev/null | grep -qx kitty && echo 1 || echo 0; }
sp() { J monitors | jq -r '.[0].specialWorkspace.name'; }
menu_on_kitty() { park $(centre "$(box_of 'icon kitty')"); $R ptr click right >/dev/null; sleep 0.8; }
kitty_launch() { ev 'hl.dispatch(hl.dsp.exec_cmd("kitty -o remember_window_size=no -o initial_window_width=800 -o initial_window_height=500"))'; }

kw other 700 450
kitty_launch; wait_for 6 '[ -n "$(addr_of kitty)" ]'; sleep 1.5
K1=$(addr_of kitty)

menu_on_kitty
check "1a: kitty's menu has a Scratchpad chip, off" "$([ -n "$(chipbox Scratchpad)" ] && [ "$(chipon Scratchpad)" = 0 ] && echo 1)" "$(dm | grep 'Always Open in')"
park $(centre "$(chipbox Scratchpad)")
$R ptr click left >/dev/null; sleep 0.6
check "1b: clicked: the chip on, the menu still up, kitty in scratchpad-apps" "$([ "$(chipon Scratchpad)" = 1 ] && [ "$(listed scratchpad-apps)" = 1 ] && echo 1)" "$(dm | grep 'Always Open in') | list=$(listed scratchpad-apps)"

park $(centre "$(chipbox 'Empty Workspace')")
$R ptr click left >/dev/null; sleep 0.6
check "2: Empty Workspace on: Scratchpad off (exclusive)" "$([ "$(chipon 'Empty Workspace')" = 1 ] && [ "$(chipon Scratchpad)" = 0 ] && [ "$(listed scratchpad-apps)" = 0 ] && echo 1)" "$(dm | grep 'Always Open in')"

park $(centre "$(chipbox Scratchpad)")
$R ptr click left >/dev/null; sleep 0.6
check "3: Scratchpad on again: Empty Workspace off" "$([ "$(chipon Scratchpad)" = 1 ] && [ "$(chipon 'Empty Workspace')" = 0 ] && [ "$(listed empty-desktop-apps)" = 0 ] && echo 1)" "$(dm | grep 'Always Open in')"
esc

kitty_launch; wait_for 6 '[ "$(J clients | jq "[.[] | select(.class == \"kitty\")] | length")" = 2 ]'; sleep 1.5
K2=$(J clients | jq -r ".[] | select(.class == \"kitty\" and .address != \"$K1\") | .address" | head -1)
WS2=$(J clients | jq -r ".[] | select(.address == \"$K2\") | .workspace.name")
WS1=$(J clients | jq -r ".[] | select(.address == \"$K1\") | .workspace.id")
FOC=$(J activewindow | jq -r .address)
check "4: a new kitty window: on the scratchpad, shown, focused; the first stays on desktop 1" "$([ "$WS2" = special:scratchpad ] && [ "$(sp)" = special:scratchpad ] && [ "$FOC" = "$K2" ] && [ "$WS1" = 1 ] && echo 1)" "new on $WS2, sp=$(sp), focus=$FOC (new $K2), first on $WS1"
ev 'hl.dispatch(hl.dsp.workspace.toggle_special("scratchpad"))'; sleep 0.8

# 5. Get Info's Never Move to Scratchpad, ticked from its menu row
menu_on_kitty
GI=$(dm | grep '"Get Info"' | grep -o '[-0-9]*,[-0-9]* [0-9]*x[0-9]*' | head -1)
park $(centre "$GI"); $R ptr click left >/dev/null; sleep 0.8
NV=$(dm | grep '"Never Move to Scratchpad"' | grep -o '[-0-9]*,[-0-9]* [0-9]*x[0-9]*' | head -1)
if [ -n "$NV" ]; then park $(centre "$NV"); $R ptr click left >/dev/null; sleep 0.6; fi
check "5: Never Move to Scratchpad ticked: kitty off scratchpad-apps" "$([ -n "$NV" ] && [ "$(listed scratchpad-never-apps)" = 1 ] && [ "$(listed scratchpad-apps)" = 0 ] && echo 1)" "never row=$NV never=$(listed scratchpad-never-apps) always=$(listed scratchpad-apps)"
esc
gate_end
