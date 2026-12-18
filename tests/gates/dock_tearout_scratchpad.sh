#!/usr/bin/env bash
# dock_tearout_scratchpad -- a window dragged out of a dock preview while a scratchpad is shown joins that scratchpad, which stays shown.
#
# Owner, fedora, 2026-12-18: "when I am in scratchpad and I try to drag an app
# out of dock previews into scratchpad it hides scratchpad instead of allowing
# me to drag it into the scratchpad". The tear-out moved the window to the
# desktop under the scratchpad and focused it there, which hides a special.
#
# Fixture: autohide off; "spx" in special:scratchpad; two "appa" windows on
# desktop 2; desktop 1 shown.
#   1. scratchpad shown, an appa preview dragged up into it and let go: the
#      scratchpad still shown, that window on special:scratchpad, focused
#   2. scratchpad hidden, the other appa preview dragged out: it lands on
#      desktop 1 (as before)
# Control: the build before this change: 1 fails there.
source "$(dirname "$0")/lib.sh"
gate_begin dts
rig_start
cfg '{plugin={hyprdrive={dock={autohide=false}}}}'
dm() { dbg dockmenu; }
centre() { set -- $(echo "$1" | tr ',x' '  '); echo "$(( $1 + $3 / 2 )) $(( $2 + $4 / 2 ))"; }
box_of() { dm | grep -o "$1 [-0-9]*,[-0-9]* [0-9]*x[0-9]*" | head -1 | awk '{print $(NF-1), $NF}'; }
sp() { J monitors | jq -r '.[0].specialWorkspace.name'; }
go 1; kw spx 700 450
ev "hl.dispatch(hl.dsp.window.move({ window = [[address:$(addr_of spx)]], workspace = \"special:scratchpad\", follow = false }))"; sleep 0.5
go 2; kw appa 700 450; kw appa 600 400; sleep 0.8
go 1; sleep 0.8

# drag the first preview cell of appa's pane up to the screen's middle
tear() {
    local IC CELL cx cy
    IC=$(box_of 'icon appa'); [ -n "$IC" ] || { echo "no appa icon"; return 1; }
    $R ptr move $(centre "$IC") >/dev/null; sleep 1.5
    CELL=$(dm | grep '^ cell ' | grep -o '[-0-9]*,[-0-9]* [0-9]*x[0-9]*' | head -1)
    [ -n "$CELL" ] || { echo "no cell"; return 1; }
    read -r cx cy <<< "$(centre "$CELL")"
    TORN=$(dm | grep '^ cell ' | head -1 | sed 's/^ cell "\([^"]*\)".*/\1/')
    $R ptr seq "move $cx $cy" "wait 400" "down" "wait 200" "move $cx $((cy - 120)) 6" "move 960 400 12" "wait 600" "up" "wait 300" >/dev/null
    sleep 1.5
}
ws_of_title() { J clients | jq -r ".[] | select(.class == \"appa\" and .title == \"$1\") | .workspace.name" | head -1; }

ev 'hl.dispatch(hl.dsp.workspace.toggle_special("scratchpad"))'; sleep 1
check "0: the scratchpad is shown" "$(is "$(sp)" special:scratchpad)" "sp=$(sp)"
tear
N_SP=$(J clients | jq '[.[] | select(.class == "appa" and .workspace.name == "special:scratchpad")] | length')
FOC=$(J activewindow | jq -r '"\(.class) \(.workspace.name)"')
check "1: a preview dragged into the shown scratchpad: it stays shown, the window in it, focused" "$([ "$(sp)" = special:scratchpad ] && [ "$N_SP" = 1 ] && [ "$FOC" = "appa special:scratchpad" ] && echo 1)" "sp=$(sp) appa in scratchpad=$N_SP focus=$FOC | $(geom)"

ev 'hl.dispatch(hl.dsp.workspace.toggle_special("scratchpad"))'; sleep 1
N1=$(J clients | jq '[.[] | select(.class == "appa" and .workspace.id == 1)] | length')
tear
N2=$(J clients | jq '[.[] | select(.class == "appa" and .workspace.id == 1)] | length')
check "2: scratchpad hidden: the other preview dragged out lands on desktop 1" "$([ "$(sp)" = "" ] && [ "$N2" = $((N1 + 1)) ] && echo 1)" "sp=$(sp) appa on 1: $N1 -> $N2 | $(geom)"
gate_end
