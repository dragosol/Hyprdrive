#!/usr/bin/env bash
# scratchpad_slide_clears -- a scratchpad on Mosaic's infinite canvas sliding away carries every window that was in view off the screen (general:scratchpad_slide_clears).
#
# Owner, fedora, 2026-12-18: "when scratchpad animates away (slides down) it
# doesn't slide all the windows down all the way because they extend past the
# top end of the screen, so they need to go down further or faster".
# Hyprland slides a special one screen away and fades it on the same clock: a
# window hanging over the top edge stopped on screen, fading.
#
# Steps (one rig, infinite canvas, his specialWorkspace slidevert animation
# slowed to 2 s so frames can be taken,
# four 900x700 windows in special:scratchpad, one hanging over the top):
#   0. shown, a scratchpad window hangs over the top edge (in view, partly)
#   1. hidden: the slide is extended by at least that overhang (trace), and
#      the frames of the slide are kept in /tmp/hdg-spsc-frames for a look
#   2. 1.5 s later the scratchpad is hidden and nothing of it is drawn
#      (the screen matches the desktop shot before it was shown)
#   3. general:scratchpad_slide_clears = false: no extension (as before)
# Control: the build before this change: 1 fails there.
source "$(dirname "$0")/lib.sh"
gate_begin spsc
rig_start
cfg '{general={layout="mosaic"}, plugin={hyprdrive={mosaic={spawn_at_cursor=false, infinite_canvas=true, canvas_directions="all"}}}}'
ev 'hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })'
ev 'hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 20, bezier = "easeOutQuint", style = "slidevert" })'
go 1
F=$GOUT/frames; mkdir -p "$F"; chmod 755 "$F"
KEEP=/tmp/hdg-spsc-frames; rm -rf "$KEEP"; mkdir -p "$KEEP"
sp() { J monitors | jq -r '.[0].specialWorkspace.name'; }
toggle() { ev 'hl.dispatch(hl.dsp.workspace.toggle_special("scratchpad"))'; }
top_of() { win "$1" '.at[1]'; }

$R ptr move 960 540 >/dev/null
for c in spa spb spc spd; do kexec $c 900 700; done; settle 4 geom
for c in spa spb spc spd; do ev "hl.dispatch(hl.dsp.window.move({ window = [[address:$(addr_of $c)]], workspace = \"special:scratchpad\", follow = false }))"; done
sleep 0.8
shot "$F/desk.png"
toggle; settle 4 geom
TOPS=""; MINY=0; for c in spa spb spc spd; do y=$(top_of $c); TOPS="$TOPS $c=$y"; [ "$y" -lt "$MINY" ] && [ "$y" -gt -700 ] && MINY=$y; done
check "0: shown, a scratchpad window hangs over the top edge" "$([ "$(sp)" = special:scratchpad ] && [ "$MINY" -lt -20 ] && echo 1)" "sp=$(sp)$TOPS"

$R shot "$KEEP/shown.png" HEADLESS-1 >/dev/null 2>&1
trace_on
toggle
for t in 0.15 0.35 0.6 1.0 1.6; do ( sleep $t; $R shot "$KEEP/t$t.png" HEADLESS-1 >/dev/null 2>&1 ) & done
wait
EXT=$(trace | grep "slide extended" | tail -1 | grep -o '(+[0-9]*)' | tr -dc 0-9)
check "1: hiding: the slide is extended by the overhang (>= $(( -MINY )))" "$([ -n "$EXT" ] && [ "$EXT" -ge $(( -MINY )) ] && echo 1)" "ext=$EXT $(trace | grep 'slide extended' | tail -1)"
sleep 3
shot "$F/after.png"
D=$(pixdiff "$F/desk.png" "$F/after.png" 2>/dev/null | tail -1)
check "2: the slide over: the scratchpad hidden, the screen as before it was shown" "$([ "$(sp)" = "" ] || [ "$(sp)" = null ]; [ $? = 0 ] && echo 1)" "sp=$(sp) diff=$D"

cfg '{plugin={hyprdrive={general={scratchpad_slide_clears=false}}}}'; sleep 0.3
toggle; settle 4 geom
N0=$(trace | grep -c "slide extended")
toggle; sleep 3
N1=$(trace | grep -c "slide extended")
check "3: scratchpad_slide_clears off: no extension" "$(is "$N1" "$N0")" "before=$N0 after=$N1"
gate_end
