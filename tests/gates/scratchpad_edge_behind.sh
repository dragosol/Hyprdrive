#!/usr/bin/env bash
# scratchpad_edge_behind -- a click on a scratchpad window, over the edge of a window on the desktop behind, stays in the scratchpad.
#
# Owner, fedora, 2026-12-18: "the reason clicks on a scratchpad window hide
# the scratchpad is because the window resize option for windows on the
# desktop behind scratchpad are bleeding through". Mosaic's edge zones (drag
# a tiled window's edge to resize it) were asked of every window on a visible
# desktop, the one behind a shown scratchpad too: the press began a resize of
# the window behind, which focused it and hid the scratchpad.
#
# Fixture: Mosaic; desktop 1 holds two windows side by side (the gap between
# them is both one's right edge zone and the other's left); the scratchpad
# holds one large window drawn over that gap.
# Steps:
#   0. the scratchpad is shown, its window covering the gap behind
#   1. a click on the scratchpad window right over the gap: the scratchpad is
#      still shown, its window focused, no resize begun (the desktop windows
#      keep their sizes)
#   3. the scratchpad hidden: the same spot is the desktop windows' edge zone
#      again -- a drag there resizes them
# Control: the build before the fix fails 1.
source "$(dirname "$0")/lib.sh"
gate_begin speb
rig_start
cfg '{general={layout="mosaic"}, plugin={hyprdrive={dock={autohide=true}}}}'
go 1
sp() { J monitors | jq -r '.[0].specialWorkspace.name'; }
box() { J clients | jq -r ".[] | select(.class == \"$1\") | \"\(.at[0]) \(.at[1]) \(.size[0]) \(.size[1])\""; }
$R ptr move 960 540 >/dev/null
kexec dla 800 700; kexec dlb 800 700; settle 4 geom
kexec spw 1700 950; settle 4 geom
ev "hl.dispatch(hl.dsp.window.move({ window = [[address:$(addr_of spw)]], workspace = \"special:scratchpad\", follow = false }))"; sleep 0.6
ev 'hl.dispatch(hl.dsp.workspace.toggle_special("scratchpad"))'; settle 4 geom
read -r AX AY AW AH <<< "$(box dla)"; read -r BX BY BW BH <<< "$(box dlb)"; read -r SX SY SW SH <<< "$(box spw)"
# The gap between the two desktop windows, at their middle height.
if [ "$AX" -lt "$BX" ]; then GX=$(( (AX + AW + BX) / 2 )); else GX=$(( (BX + BW + AX) / 2 )); fi
GY=$(( AY + AH / 2 ))
COVER=$([ "$(sp)" = special:scratchpad ] && [ $GX -gt $((SX + 20)) ] && [ $GX -lt $((SX + SW - 20)) ] && [ $GY -gt $((SY + 20)) ] && [ $GY -lt $((SY + SH - 20)) ] && echo 1)
check "0: scratchpad shown, its window over the gap behind" "$COVER" "sp=$(sp) dla=$AX,$AY ${AW}x$AH dlb=$BX,$BY ${BW}x$BH spw=$SX,$SY ${SW}x$SH gap=$GX,$GY"

# 1.
$R ptr move $GX $GY >/dev/null; sleep 0.5
$R ptr seq "down" "wait 60" "move $((GX + 60)) $GY" "wait 60" "up" >/dev/null 2>&1; sleep 0.8
read -r AX2 AY2 AW2 AH2 <<< "$(box dla)"; read -r BX2 BY2 BW2 BH2 <<< "$(box dlb)"
check "1: a click on the scratchpad window over the gap: the scratchpad still shown" "$(is "$(sp)" special:scratchpad)" "sp=$(sp)"
check "1: ... its window focused" "$(is "$(J activewindow | jq -r .class)" spw)" "active=$(J activewindow | jq -r .class)"
check "1: ... no desktop window resized" "$([ "$AW2" = "$AW" ] && [ "$BW2" = "$BW" ] && echo 1)" "dla ${AW}->${AW2} dlb ${BW}->${BW2}"

# 3.
ev 'hl.dispatch(hl.dsp.workspace.toggle_special("scratchpad"))'; sleep 1.0
read -r AX AY AW AH <<< "$(box dla)"; read -r BX BY BW BH <<< "$(box dlb)"
if [ "$AX" -lt "$BX" ]; then GX=$(( (AX + AW + BX) / 2 )); else GX=$(( (BX + BW + AX) / 2 )); fi
$R ptr move $GX $GY >/dev/null; sleep 0.4; $R ptr move $((GX + 1)) $GY >/dev/null; sleep 0.4
# Outward from the focused one (its edge is asked first): it grows.
DX=80; [ "$(J activewindow | jq -r .class)" = "$([ "$AX" -lt "$BX" ] && echo dlb || echo dla)" ] && DX=-80
$R ptr seq "down" "wait 60" "move $((GX + DX / 4)) $GY" "wait 60" "move $((GX + DX / 2)) $GY" "wait 60" "move $((GX + DX)) $GY" "wait 200" "up" >/dev/null 2>&1; sleep 0.3
$R ptr move $((GX + DX + 3)) $((GY + 3)) >/dev/null; sleep 1.2
read -r AX2 AY2 AW2 AH2 <<< "$(box dla)"; read -r BX2 BY2 BW2 BH2 <<< "$(box dlb)"
check "3: scratchpad hidden: a drag on the gap resizes the desktop windows" "$([ "$(sp)" != special:scratchpad ] && { [ "$AW2" != "$AW" ] || [ "$BW2" != "$BW" ]; } && echo 1)" "sp=$(sp) dla ${AW}->${AW2} dlb ${BW}->${BW2}"

gate_end
