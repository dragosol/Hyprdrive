#!/usr/bin/env bash
# zoom_in_lands_on_pick -- zooming back in, the window under the pointer is focused, fully in view, and still under the pointer.
#
# Owner, fedora, 2026-12-18: "sometimes when zooming back in from zoomed out
# mode, the app my mouse lands over to focus doesn't fully come into view
# (either through clicking or untoggling zoomout)".
#
# Fixture: infinite canvas, all directions, six 1100x800 windows (the canvas
# well past the 1920x1080 screen); czA focused first.
#   For each of several windows X, by Super-release and by click:
#     zoomed out, the pointer onto X's drawn box (its middle), zoom back in.
#     -> the focused window is X, X's box lies inside the screen, and the
#        pointer is inside X's box (so focus-follows-mouse keeps it).
source "$(dirname "$0")/lib.sh"
gate_begin zilp
rig_start
cfg '{general={layout="mosaic"}, plugin={hyprdrive={mosaic={spawn_at_cursor=false, infinite_canvas=true, canvas_directions="all"}}}}'
go 1
W6="zia zib zic zid zie zif"
drawn() { dbg windows | awk -v C="$1" '$1==C {for(i=1;i<=NF;i++){if($i=="pos")p=$(i+1); if($i=="size")s=$(i+1)}; split(p,a,"/"); split(s,b,"/"); split(a[1],xy,","); split(b[1],wh,"x"); print xy[1], xy[2], wh[1], wh[2]; exit}'; }
$R ptr move 960 540 >/dev/null
for c in $W6; do kexec $c 1100 800; done; settle 4 geom
focus "$(addr_of zia)"; sleep 0.8

# A point of the screen no window is drawn over (for the click that zooms out).
empty_spot() {
    local boxes; boxes=$(for c in $W6; do drawn $c; done)
    for p in "6 540" "1913 540" "960 6" "960 1000" "6 6" "1913 6" "6 1000" "1913 1000" "480 540" "1440 540" "960 300" "960 800"; do
        local px=${p% *} py=${p#* } hit=0
        while read -r x y w h; do [ -n "$h" ] && [ $px -ge $((x - 4)) ] && [ $px -le $((x + w + 4)) ] && [ $py -ge $((y - 4)) ] && [ $py -le $((y + h + 4)) ] && hit=1; done <<< "$boxes"
        [ $hit = 0 ] && { echo "$p"; return; }
    done
}
trial() { # how target
    local how=$1 t=$2 x y w h px py
    $R ptr move 960 540 >/dev/null; sleep 0.2
    if [ "$how" = super ]; then
        $R down Super >/dev/null; $R ptr move 990 560 >/dev/null; sleep 0.1; $R ptr move 1020 580 >/dev/null; sleep 1.4
    else
        local e; e=$(empty_spot); [ -n "$e" ] || { check "$how onto $t: an empty spot to click" 0 "$(dbg windows | tr '\n' ' ')"; return; }
        $R ptr move ${e% *} ${e#* } >/dev/null; sleep 0.2; $R ptr seq "down" "wait 40" "up" >/dev/null 2>&1; sleep 1.4
    fi
    read -r x y w h <<< "$(drawn $t)"; px=$((x + w / 2)); py=$((y + h / 2))
    $R ptr move $px $py >/dev/null; sleep 0.1; $R ptr move $((px + 2)) $((py + 2)) >/dev/null; sleep 0.4
    if [ "$how" = super ]; then $R up Super >/dev/null; else $R ptr seq "down" "wait 40" "up" >/dev/null 2>&1; fi
    sleep 1.6
    local F; F=$(J activewindow | jq -r .class)
    read -r x y w h <<< "$(drawn $t)"
    local CX CY; read -r CX CY <<< "$(J cursorpos 2>/dev/null | jq -r '"\(.x) \(.y)"')"
    local inview=0 under=0
    [ "$x" -ge 0 ] && [ "$y" -ge 0 ] && [ $((x + w)) -le 1920 ] && [ $((y + h)) -le 1080 ] && inview=1
    [ "${CX%.*}" -ge "$x" ] && [ "${CX%.*}" -le $((x + w)) ] && [ "${CY%.*}" -ge "$y" ] && [ "${CY%.*}" -le $((y + h)) ] && under=1
    check "$how onto $t: focused, fully in view, under the pointer" "$([ "$F" = "$t" ] && [ $inview = 1 ] && [ $under = 1 ] && echo 1)" "focus=$F box=$x,$y ${w}x$h inview=$inview cursor=$CX,$CY under=$under"
}
for t in zif zic zie zib; do trial super $t; done
for t in zid zia zif; do trial click $t; done
gate_end
