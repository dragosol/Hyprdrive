#!/usr/bin/env bash
# scratchpad_zoom_toggle -- zoomed out in a scratchpad, Super+S hiding and showing it again shows its windows zoomed out AND scaled, not cropped.
#
# Owner, fedora, 2026-12-18: "open scratchpad with windows ... while holding
# super move cursor to zoom out, then while still holding super, do super+s
# a couple of times ... the scratchpad opens with windows zoomed out (this is
# correct), but cropped to their original non-zoomed out scale".
# Cause: showing a special, Hyprland sets each of its windows to its move
# animation (setAnimationsToMove), clearing the "animating in" bit the zoom
# draws with -- surfaces cropped to the small box instead of scaled into it.
#
# Steps (one rig, infinite canvas, four 900x700 windows in the scratchpad):
#   0. the scratchpad is shown, a window of it off screen
#   1. Super held and moved: zoomed out (frame z0)
#   2. Super still held, the scratchpad hidden and shown twice: each time it
#      is shown, the frame is the zoomed-out frame z0 again (under 1000
#      changed pixels; cropped, the old build changed ~8900)
# Control: the build before the fix fails 2.
source "$(dirname "$0")/lib.sh"
gate_begin spzt
rig_start
cfg '{general={layout="mosaic"}, plugin={hyprdrive={mosaic={spawn_at_cursor=false, infinite_canvas=true, canvas_directions="all"}}}}'
go 1
F=$GOUT/frames; mkdir -p "$F"; chmod 755 "$F"

sp() { J monitors | jq -r '.[0].specialWorkspace.name'; }
drawn() { dbg windows | awk -v C="$1" '$1==C {for(i=1;i<=NF;i++){if($i=="pos")p=$(i+1); if($i=="size")s=$(i+1)}; split(p,a,"/"); split(s,b,"/"); split(a[1],xy,","); split(b[1],wh,"x"); print xy[1], xy[2], wh[1], wh[2]; exit}'; }
inside() { local x y w h; read -r x y w h <<< "$1"; [ -n "$h" ] && [ "$x" -ge 0 ] && [ "$y" -ge 0 ] && [ $((x + w)) -le 1920 ] && [ $((y + h)) -le 1080 ] && echo 1 || echo 0; }
alldrawn() { Z=""; zin=1; for c in spa spb spc spd; do local d; d=$(drawn $c); Z="$Z $c=${d// /,}"; [ "$(inside "$d")" = 1 ] || zin=0; done; }
zoom_out() { $R ptr move 960 540 >/dev/null; sleep 0.3; $R down Super >/dev/null; $R ptr move 990 560 >/dev/null; sleep 0.1; $R ptr move 1020 580 >/dev/null; sleep 1.6; }

$R ptr move 960 540 >/dev/null
for c in spa spb spc spd; do kexec $c 900 700; done; settle 4 geom
for c in spa spb spc spd; do ev "hl.dispatch(hl.dsp.window.move({ window = [[address:$(addr_of $c)]], workspace = \"special:scratchpad\", follow = false }))"; done
sleep 0.6
ev 'hl.dispatch(hl.dsp.workspace.toggle_special("scratchpad"))'; settle 4 geom
alldrawn
check "0: scratchpad shown, a window of it off screen" "$([ "$(sp)" = special:scratchpad ] && [ $zin = 0 ] && echo 1)" "sp=$(sp) $Z | $(geom)"

zoom_out
alldrawn; shot "$F/z0.png"
check "1: zoomed out" "$zin" "$Z"
for i in 1 2 3 4; do
    ev 'hl.dispatch(hl.dsp.workspace.toggle_special("scratchpad"))'; sleep 1.2
    [ $((i % 2)) = 0 ] || continue
    shot "$F/t$i.png"; read -r n big <<< "$(pixdiff "$F/z0.png" "$F/t$i.png")"
    check "2: shown again ($((i / 2))): drawn as zoomed out before (scaled, not cropped)" "$([ "$(sp)" = special:scratchpad ] && [ "${n:-999999}" -lt 1000 ] && echo 1)" "sp=$(sp) changed=$n largest blob=$big"
done
$R up Super >/dev/null; sleep 1
gate_end
