#!/usr/bin/env bash
# search_results_text -- the search results' own text size (larger, custom 150%) grows the rows with the text: no heading meets its first row, nothing is clipped, the preview keeps its lines.
# Protects search:results_text_size / search:results_text_scale
# (TextScale::resultsScale, src/core/TextScale.hpp) and every reader of
# overviewResultsT(): layoutSearch's rows, headings, gaps and pane
# (src/search/SearchView.cpp, drawn at SSearchLayout::bodyScale), the row cap,
# the band and the budget (src/search/SearchBand.hpp, UiScale::resultsBudgetL),
# the column widths (OverviewSearchStep.cpp). Issue #19: on 1920x1080 at 1.6
# the results' rows read small next to the pill; the general text size could
# not help, capped at 14/12 because the rows were a fixed height.
# State from `hyprdrive:debug search` (search.lib): rk=, container=, and the
# results' text as last drawn, rendered px:
#     text KIND box x,y,w,h in x,y,w,h   (h heading in its card, r row name / d
#                                         description in its row, i preview line
#                                         in the preview pane)
# Fixtures: HEADLESS-1 at 1920x1080 and 2880x1800, both scale 1.6 (1200x675
# and 1800x1125 logical); a one-line kitty panel on the top edge; gsalpha and
# gsbeta on desktop 1 (gsbeta focused); overview scale 0.84, horizontal; the
# query "gs" (the two fixture apps, so a heading, rows and the preview).
# Asserts, per geometry, at default, larger and custom 1.5:
#   SIZE rk:       the factor is the preset's (1, 1.3, 1.5)
#   SIZE heading:  every heading's text ends above its card's first row
#   SIZE rows:     every row name and description lies inside its row
#   SIZE preview:  every preview line lies inside the pane; at least 5 lines,
#                  and as many as at default when the card has default's rows
#   SIZE screen:   the results card is on screen, above the strip plate
#   SIZE size:     a row's text is taller than at default (shorter at small)
# Control (--control --control-so <a build whose rows do not grow: this
# tree with search_controls/results_rows_fixed.patch applied>): the text grows
# in fixed rows -- larger and 150% must fail heading (and preview).
source "$(dirname "$0")/lib.sh"
control_build "this tree with tests/gates/search_controls/results_rows_fixed.patch"
gate_begin rt
source "$GATES_DIR/search.lib"
M=HEADLESS-1
GEOMS=${GEOMS:-"1920x1080:1.6 2880x1800:1.6"}
SIZES=${SIZES:-"default:1 larger:1 custom:1.5"}
WANTRK() { case $1 in default) echo 1.000 ;; small) echo 0.900 ;; large) echo 1.150 ;; larger) echo 1.300 ;; custom) printf '%.3f' "$2" ;; esac; }
plate() { dbg stripclean | grep -m1 -o 'plate=[0-9-]*,[0-9-]* [0-9]*x[0-9]*' | tr '=,x' '   ' | awk '{print $2, $3, $4, $5}'; }
texts() { echo "$SN" | grep -A999 "^  mon $M " | grep '^    text ' | sed 's/^    text //; s/ box / /; s/ in / /; s/,/ /g'; }   # K x y w h ix iy iw ih
# The checks over the texts, one awk: prints "heading|rows|preview|NI|ROWH|NH|NR"
# (NI preview lines, ROWH the tallest row name, NH headings, NR the most rows in a card)
textcheck() {
    texts | awk '
        { k=$1; y=$3; h=$5; ix=$6; iy=$7; ih=$9
          if (k == "h") { nh++; hx[nh]=ix; hb[nh]=y+h }
          else if (k == "r" || k == "d") { if (y < iy || y + h > iy + ih) bad_r = bad_r " " k "@" y "+" h ">" iy "+" ih
                                           if (k == "r") { if (!(ix in top) || iy < top[ix]) top[ix]=iy; if (h > rh) rh=h; if (++rows[ix] > nr) nr=rows[ix] } }
          else if (k == "i") { ni++; if (y + h > iy + ih) bad_i = bad_i " " y "+" h ">" iy "+" ih } }
        END { for (i = 1; i <= nh; i++) { t = (hx[i] in top) ? top[hx[i]] : 1e9; if (hb[i] > t) bad_h = bad_h " " hb[i] ">" t }
              printf "%s|%s|%s|%d|%d|%d|%d\n", (bad_h == "" ? "ok" : bad_h), (bad_r == "" ? "ok" : bad_r), (bad_i == "" ? "ok" : bad_i), ni, rh, nh, nr }'
}
bx() { echo "$1" | cut -d, -f"$2"; }

search_start
cfg "{plugin={hyprdrive={scale=0.84,layout=\"horizontal\",workspace_gap=40,anim_scale=1.053}}}" >/dev/null
$R eval "hl.monitor({ output = '$M', mode = '1920x1080@60', position = '0x0', scale = 1.6 })" >/dev/null; sleep 1
$R win kitty +kitten panel --edge=top --lines=1 sleep 9999 >/dev/null; sleep 2
go 1; kw gsalpha 700 450; kw gsbeta 700 450; sleep 0.5
focus "$(addr_of gsbeta)"; settle 3 geom

for G in $GEOMS; do
    MODE=${G%%:*}; SCL=${G#*:}
    $R eval "hl.monitor({ output = '$M', mode = '${MODE}@60', position = '0x0', scale = ${SCL} })" >/dev/null; sleep 1.5
    go 1; focus "$(addr_of gsbeta)"; $R ptr move 5 5 >/dev/null; settle 4 geom
    H=$(J monitors | jq '.[0].height')
    NI0=0; RH0=0; NR0=0
    for SZ in $SIZES; do
        NAME=${SZ%%:*}; VAL=${SZ#*:}; TAG="$MODE $NAME${VAL:+ $VAL}"; [ "$NAME" = custom ] || TAG="$MODE $NAME"
        cfg "{plugin={hyprdrive={search={results_text_size=\"$NAME\",results_text_scale=$VAL}}}}" >/dev/null
        $R overview >/dev/null
        until_s 5 '[ "$(sk overviews)" = 1 ] && [ "$(mk $M drawable)" = 1 ]'; settle_s $M 5
        $R type gs >/dev/null; until_s 4 '[ "$(mk $M hits)" -ge 1 ] 2>/dev/null'; settle_s $M 5; sleep 0.8; snap
        echo "$SN" > "$GOUT/${MODE}-${NAME}.snap"
        [ -n "${SHEETS:-}" ] && shot "$SHEETS/${MODE}-${NAME}${VAL:+-$VAL}.png"
        IFS='|' read -r HEAD ROWS PREV NI RH NH NR <<< "$(textcheck)"
        C=$(mk $M container); PL=($(plate))
        check "$TAG rk: the preset's factor" "$(is "$(mk $M rk)" "$(WANTRK "$NAME" "$VAL")")" "rk $(mk $M rk)"
        check "$TAG heading: each heading ends above its first row" "$( [ "$NH" -ge 1 ] && [ "$HEAD" = ok ] && echo 1 || echo 0)" "headings $NH, overlaps:$HEAD"
        check "$TAG rows: names and descriptions inside their rows" "$(is "$ROWS" ok)" "clipped:$ROWS"
        if [ "$NAME" = default ]; then NI0=$NI; RH0=$RH; NR0=$NR; fi
        # The pane is as tall as the card's rows, so it keeps default's lines
        # whenever the card keeps default's rows; on a screen too short for
        # them (1200x675 at 150%) it still shows its heading block and a detail.
        check "$TAG preview: inside the pane, $NI lines at $NR rows (default $NI0 at $NR0)" \
            "$( [ "$PREV" = ok ] && [ "$NI" -ge 5 ] && { [ "$NR" -lt "$NR0" ] || [ "$NI" -ge "$NI0" ]; } && echo 1 || echo 0)" \
            "lines $NI at $NR rows vs default $NI0 at $NR0, past the pane:$PREV"
        check "$TAG screen: results on screen, above the strip" \
            "$( [ "$(bx "$C" 3)" -gt 0 ] && [ "$(bx "$C" 2)" -ge 0 ] && [ $(( $(bx "$C" 2) + $(bx "$C" 4) )) -le "${PL[1]:-0}" ] && [ $(( $(bx "$C" 2) + $(bx "$C" 4) )) -le "$H" ] && echo 1 || echo 0)" \
            "results $C plate ${PL[*]} height $H"
        case $NAME in
            small) check "$TAG size: row text shorter than default" "$(le "$RH" $(( RH0 - 1 )))" "row text $RH px, default $RH0" ;;
            default) ;;
            *) check "$TAG size: row text taller than default" "$(ge "$RH" $(( RH0 + 1 )))" "row text $RH px, default $RH0" ;;
        esac
        $R tap Escape >/dev/null; sleep 0.3; $R tap Escape >/dev/null; sleep 0.6
        until_s 4 '[ "$(sk overviews)" = 0 ]' || { $R overview >/dev/null; sleep 1; }
    done
done
gate_end
