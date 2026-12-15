#!/usr/bin/env bash
# quick_look -- Space's file preview (core/QuickLook): Sushi, or Omarchy's Folio,
# never takes the focus or moves the pointer, grows out of the item and
# shrinks back into it, and Folio behaves as Sushi does (the same file again
# closes it, another file swaps it in place, one preview at a time).
# Protects (user, 2026-12-15): "when pressing space to preview items ... cursor
# moves to sushi. make sure the new omarchy previewer comes out of the item as
# well on preview ... and it's floating, and it doesn't move cursor to the
# previewer"; "as long as folio is made to behave exactly like sushi is".
# Driven by `hyprdrive:debug quicklook ...`: exactly the calls the stack fan's
# Space makes, with the item's box (the rig's dock is out of a pointer's reach).
# Folio comes from FOLIO_BIN (default /tmp/hdg-folio/prefix/bin/folio; built from
# omacom/folio), Sushi from a session bus started inside the rig.
# Asserts, a kitty `app` focused, the pointer resting on it:
#   F1  folio: show a.txt -> one floating folio-preview, app keeps the focus, pointer unmoved, grew from the item
#   F2  folio: show b.txt (swap) -> still one preview, now b.txt; focus/pointer unchanged
#   F3  folio: toggle b.txt -> closed, shrunk into the item, state cleared
#   F4  folio: spam a b c -> exactly one preview, c.txt
#   F5  folio: show then close at once -> no preview left
#   F6  folio: closed from its own side -> state cleared
#   S1  sushi: show a.txt -> one floating NautilusPreviewer, focus/pointer unchanged, grew
#   S2  sushi: show b.txt -> swapped in place, focus/pointer unchanged
#   S3  sushi: toggle b.txt -> closed, shrunk
# Control (--control): quick_look_keeps_pointer and quick_look_from_item off --
# F1/S1 focus (and S1's pointer) and the grow checks must FAIL.
source "$(dirname "$0")/lib.sh"
gate_begin qlk

FOLIO_BIN=${FOLIO_BIN:-/tmp/hdg-folio/prefix/bin/folio}
QL=$GOUT/ql; rm -rf "$QL"; mkdir -p "$QL/home/.local/bin" "$QL/files"; chmod -R 777 "$QL"
for f in a b c; do echo "quick look $f" > "$QL/files/$f.txt"; done
HAVE_FOLIO=0
if [ -x "$FOLIO_BIN" ]; then
    printf '#!/bin/sh\nexec %s "$@"\n' "$FOLIO_BIN" > "$QL/home/.local/bin/folio"; chmod 755 "$QL/home/.local/bin/folio"; HAVE_FOLIO=1
fi
chmod -R a+rX "$QL"
BUS=$QL/bus
# Sushi's bus: one this gate starts (inside the rig, so Sushi gets its display)
# whose ONLY activatable service is Sushi -- the rig's own bus has none, and
# the stock one would activate every search provider. Hyprland runs without
# the rig's bus and is pointed at this one.
mkdir -p "$QL/services"
[ -f /usr/share/dbus-1/services/org.gnome.NautilusPreviewer.service ] && cp /usr/share/dbus-1/services/org.gnome.NautilusPreviewer.service "$QL/services/"
cat > "$QL/bus.conf" <<XML
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>session</type>
  <keep_umask/>
  <listen>unix:path=$BUS</listen>
  <auth>EXTERNAL</auth>
  <servicedir>$QL/services</servicedir>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
XML
chmod -R a+rX "$QL"
rig_start --no-bus --env HOME="$QL/home" --env DBUS_SESSION_BUS_ADDRESS="unix:path=$BUS" --env HYPRDRIVE_QUICKLOOK_TRACE=1
QLOG=$RT/hyprdrive-quicklook.log
if [ "$CONTROL" = 1 ]; then cfg "{ plugin = { hyprdrive = { quick_look_keeps_pointer = false, quick_look_from_item = false } } }"; fi

# Omarchy focuses apps that ask to be (Sushi presents itself on every file):
# that is what moved the pointer.
cfg "{ misc = { focus_on_activate = true } }"
# The previewers' rules as Hyprdrive ships them (config/hyprdrive/25-rules.lua):
# floating, centred, out of the dock, allowed over fullscreen.
RULES=$(awk '/^hl.window_rule\(\{/{b=""; on=1} on{b=b $0 "\n"} on && /^\}\)/{if (b ~ /folio-preview/) printf "%s", b; on=0}' "$ROOT/config/hyprdrive/25-rules.lua")
[ -n "$RULES" ] || echo "warn: no previewer rules in 25-rules.lua"
hq eval "$RULES" >/dev/null
kw app 900 600; sleep 0.5
$R ptr move 400 300 >/dev/null; sleep 0.3
ITEM="1800 1000 64 64"
ql() { dbg quicklook "$@"; }
npv() { J clients | jq "[.[] | select(.class == \"$1\")] | length"; }
title() { J clients | jq -r ".[] | select(.class == \"$1\") | .title" | head -1; }
floating() { J clients | jq -r ".[] | select(.class == \"$1\") | .floating" | head -1; }
focused() { J activewindow | jq -r .class; }
P0=$(hq cursorpos)
qlog_has() { SU cat "$QLOG" 2>/dev/null | grep -c "$1"; }

# ---------------------------------------------------------------- Folio --
if [ $HAVE_FOLIO = 1 ]; then
    cfg "{ plugin = { hyprdrive = { quick_look_app = \"folio\" } } }"
    G0=$(qlog_has "^grow folio-preview")
    ql show "$QL/files/a.txt" $ITEM >/dev/null
    wait_for 10 "[ \$(npv folio-preview) -ge 1 ]"; sleep 1
    check "F1: one folio preview" "$(is "$(npv folio-preview)" 1)" "n=$(npv folio-preview)"
    check "F1: floating" "$(is "$(floating folio-preview)" true)" "$(floating folio-preview)"
    check "F1: app keeps the focus" "$(is "$(focused)" app)" "focus $(focused)"
    check "F1: pointer unmoved" "$(is "$(hq cursorpos)" "$P0")" "$(hq cursorpos) vs $P0"
    check "F1: grew from the item" "$(is $(( $(qlog_has "^grow folio-preview") - G0 )) 1)" "$(SU tail -3 "$QLOG" 2>/dev/null | tr '\n' ' ')"

    ql show "$QL/files/b.txt" $ITEM >/dev/null
    wait_for 10 "title folio-preview | grep -q b.txt"; sleep 1.2
    check "F2: still one preview after the swap" "$(is "$(npv folio-preview)" 1)" "n=$(npv folio-preview)"
    check "F2: it shows b.txt" "$(title folio-preview | grep -q b.txt && echo 1)" "title $(title folio-preview)"
    check "F2: app keeps the focus" "$(is "$(focused)" app)" "focus $(focused)"
    check "F2: pointer unmoved" "$(is "$(hq cursorpos)" "$P0")" "$(hq cursorpos)"

    S0=$(qlog_has "^shrink into .* done")
    ql toggle "$QL/files/b.txt" $ITEM >/dev/null
    wait_for 5 "[ \$(npv folio-preview) -eq 0 ]"; sleep 0.3
    check "F3: the same file again closes it" "$(is "$(npv folio-preview)" 0)" "n=$(npv folio-preview)"
    check "F3: shrank into the item" "$(is $(( $(qlog_has "^shrink into .* done") - S0 )) 1)" "$(SU tail -3 "$QLOG" 2>/dev/null | tr '\n' ' ')"
    check "F3: state cleared" "$(ql state | grep -q 'shown=$' && echo 1)" "$(ql state)"

    for f in a b c; do ql show "$QL/files/$f.txt" $ITEM >/dev/null; sleep 0.05; done
    wait_for 10 "title folio-preview | grep -q c.txt"; sleep 2.5
    check "F4: spam leaves exactly one preview" "$(is "$(npv folio-preview)" 1)" "n=$(npv folio-preview) $(J clients | jq -c '[.[] | select(.class == "folio-preview") | .title]')"
    check "F4: it is the last file" "$(title folio-preview | grep -q c.txt && echo 1)" "title $(title folio-preview)"
    check "F4: app keeps the focus" "$(is "$(focused)" app)" "focus $(focused)"
    ql close >/dev/null; wait_for 5 "[ \$(npv folio-preview) -eq 0 ]"

    ql show "$QL/files/a.txt" $ITEM >/dev/null; ql close >/dev/null; sleep 4
    check "F5: closed before it mapped -> none left" "$(is "$(npv folio-preview)" 0)" "n=$(npv folio-preview)"

    ql show "$QL/files/a.txt" $ITEM >/dev/null
    wait_for 10 "[ \$(npv folio-preview) -ge 1 ]"; sleep 0.8
    close_win "$(addr_of folio-preview)"; wait_for 5 "[ \$(npv folio-preview) -eq 0 ]"; sleep 0.3
    check "F6: closed from its side -> state cleared" "$(ql state | grep -q 'shown=$' && echo 1)" "$(ql state)"
else
    subskip "F1-F6" "no Folio at $FOLIO_BIN"
fi

# ---------------------------------------------------------------- Sushi --
$R win dbus-daemon --config-file="$QL/bus.conf" --nofork --nopidfile >/dev/null 2>&1
if [ -S "$BUS" ] && [ -f "$QL/services/org.gnome.NautilusPreviewer.service" ]; then
    cfg "{ plugin = { hyprdrive = { quick_look_app = \"sushi\" } } }"
    focus "$(addr_of app)"; $R ptr move 400 300 >/dev/null; sleep 0.3; P0=$(hq cursorpos)
    G0=$(qlog_has "^grow org.gnome.NautilusPreviewer")
    ql show "$QL/files/a.txt" $ITEM >/dev/null
    wait_for 15 "[ \$(npv org.gnome.NautilusPreviewer) -ge 1 ]"; sleep 1.5
    check "S1: one Sushi preview" "$(is "$(npv org.gnome.NautilusPreviewer)" 1)" "n=$(npv org.gnome.NautilusPreviewer)"
    check "S1: floating" "$(is "$(floating org.gnome.NautilusPreviewer)" true)" "$(floating org.gnome.NautilusPreviewer)"
    check "S1: app keeps the focus" "$(is "$(focused)" app)" "focus $(focused)"
    check "S1: pointer unmoved" "$(is "$(hq cursorpos)" "$P0")" "$(hq cursorpos) vs $P0"
    check "S1: grew from the item" "$(is $(( $(qlog_has "^grow org.gnome.NautilusPreviewer") - G0 )) 1)" "$(SU tail -3 "$QLOG" 2>/dev/null | tr '\n' ' ')"

    ql show "$QL/files/b.txt" $ITEM >/dev/null; sleep 1.5
    check "S2: swapped in place (one window)" "$(is "$(npv org.gnome.NautilusPreviewer)" 1)" "n=$(npv org.gnome.NautilusPreviewer)"
    check "S2: app keeps the focus" "$(is "$(focused)" app)" "focus $(focused)"
    check "S2: pointer unmoved" "$(is "$(hq cursorpos)" "$P0")" "$(hq cursorpos) vs $P0"

    S0=$(qlog_has "^shrink into .* done")
    ql toggle "$QL/files/b.txt" $ITEM >/dev/null
    wait_for 5 "[ \$(npv org.gnome.NautilusPreviewer) -eq 0 ]"; sleep 0.3
    check "S3: the same file again closes it" "$(is "$(npv org.gnome.NautilusPreviewer)" 0)" "n=$(npv org.gnome.NautilusPreviewer)"
    check "S3: shrank into the item" "$(is $(( $(qlog_has "^shrink into .* done") - S0 )) 1)" "$(SU tail -3 "$QLOG" 2>/dev/null | tr '\n' ' ')"
else
    subskip "S1-S3" "no session bus or no Sushi"
fi
SU cp "$QLOG" "$GOUT/quicklook.log" 2>/dev/null || true
gate_end
