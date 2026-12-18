#!/usr/bin/env bash
# dock_zoom_reveal_now -- zooming the canvas out brings an autohidden dock out at once, and zooming back in sends it away at once, without the show/hide delays (dock:show_while_zoomed).
#
# Owner, fedora, 2026-12-18: "when zooming out there still seems to be a
# delay on the dock revealing itself". The zoom's hold went through the show
# delay meant for a pointer brushing the screen's edge.
#
# Fixture: autohide on, show_delay_ms = hide_delay_ms = 600 (long, so the difference is plain
# under the rig's timing), four 900x700 windows on the infinite canvas.
#   1. a click on empty space zooms out: the dock's icons are reported (the
#      pill is out, at least partly) within 200 ms of the click
#   2. zoomed back in, the dock goes away at once too: gone within 450 ms
#      (its slide; the 600 ms hide delay would come first)
# Control: the build before this change: 1 and 2 fail there (the 600 ms delays).
source "$(dirname "$0")/lib.sh"
gate_begin dzrn
rig_start
cfg '{general={layout="mosaic"}, plugin={hyprdrive={dock={autohide=true, show_delay_ms=600, hide_delay_ms=600}, mosaic={spawn_at_cursor=false, infinite_canvas=true, canvas_directions="all"}}}}'
go 1
W4="dza dzb dzc dzd"
docked() { dbg dockmenu | grep -c ' icon '; }
$R ptr move 960 540 >/dev/null
for c in $W4; do kexec $c 900 700; done; settle 4 geom
sleep 1
check "0: the dock is away before the zoom" "$(is "$(docked)" 0)" "icons=$(docked)"

$R ptr move 20 540 >/dev/null; sleep 0.2
$R ptr seq "down" "wait 30" "up" >/dev/null 2>&1; T0=$(date +%s%N)   # timed from the click landed (the rig command itself takes ~380 ms)
MS=-1
for i in $(seq 1 60); do
    if [ "$(docked)" -gt 0 ]; then MS=$(( ($(date +%s%N) - T0) / 1000000 )); break; fi
    sleep 0.02
done
check "1: zoomed out: the dock out within 200 ms" "$([ "$MS" -ge 0 ] && [ "$MS" -le 200 ] && echo 1)" "dock out after ${MS} ms"

sleep 1; $R ptr move 20 540 >/dev/null; $R ptr seq "down" "wait 30" "up" >/dev/null 2>&1; T1=$(date +%s%N)
GONE=-1
for i in $(seq 1 100); do
    if [ "$(docked)" = 0 ]; then GONE=$(( ($(date +%s%N) - T1) / 1000000 )); break; fi
    sleep 0.02
done
check "2: zoomed back in: the dock away again, without the hide delay (gone within 450 ms)" "$([ "$GONE" -ge 0 ] && [ "$GONE" -le 450 ] && echo 1)" "dock gone after ${GONE} ms"
gate_end
