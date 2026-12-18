#!/usr/bin/env bash
# dock_hide_app -- Get Info's "Hide from Dock": the app never shows in the dock, pinned or running, until the settings panel shows it again.
# Protects (owner, 2026-12-18: "add an app blacklist in dock settings and dock
# right click context menu where it completely hides the app (not just in a
# different desktop but just never shows it)"). A per-app check in Get Info,
# off by default, stored as the other Get Info lists are
# ($XDG_STATE_HOME/hyprdrive/dock-hidden-apps, 0600). The settings panel's
# Dock > Hidden from Dock list shows it and its Show button
# (`hdpanel dock-hidden unhide ID`) takes it off.
# Fixtures: kitty (class kitty: a desktop id, so Get Info offers the row),
# pinned as a favourite; appz beside it.
# Asserts:
#   0. kitty's icon is on the dock; its Get Info lists "Hide from Dock",
#      unticked; the store starts empty
#   1. ticked: the menu closes; no kitty icon on the dock (pinned AND running);
#      the store holds kitty, mode 600; kitty's window is still open; appz's
#      icon is still there
#   2. the panel's dump lists kitty under dockHidden
#   3. the panel's Show (`hdpanel dock-hidden unhide`): kitty's icon is back
#      without a reload, the store empty, the dump list empty
# Control (--control --control-so <a build before this>): 0 fails -- no such row.
source "$(dirname "$0")/lib.sh"
gate_begin dha
control_build "a build before Hide from Dock (7ae523e)"
rig_start
cfg '{plugin={hyprdrive={dock={autohide=false}}}}'
go 1; kw kitty 700 450; kw appz 600 400; sleep 1.2
KITTY=$(addr_of kitty)
dm() { dbg dockmenu; }
centre() { set -- $(echo "$1" | tr ',x' '  '); echo "$(( $1 + $3 / 2 )) $(( $2 + $4 / 2 ))"; }
box_of() { dm | grep -o "$1 [-0-9]*,[-0-9]* [0-9]*x[0-9]*" | head -1 | awk '{print $(NF-1), $NF}'; }
rowbox() { dm | grep "^ row .*\"$1\"" | grep -o '[-0-9]*,[-0-9]* [0-9]*x[0-9]*' | head -1; }
park() { $R ptr move $1 $2 >/dev/null; sleep 0.8; }
click_row() { local B; B=$(rowbox "$1"); [ -n "$B" ] || return 1; park $(centre "$B"); $R ptr click left >/dev/null; sleep 0.6; }
menu_on_kitty() { local B; B=$(box_of "icon kitty"); [ -n "$B" ] || return 1; park $(centre "$B"); $R ptr click right >/dev/null; sleep 0.8; }
close_menu() { $R tap Escape >/dev/null; sleep 0.3; $R tap Escape >/dev/null; sleep 0.4; }
SDIR() { SU sh -c 'd="${XDG_STATE_HOME:-$HOME/.local/state}/hyprdrive"; [ -d "$d" ] && echo "$d" || echo /tmp/hl-'"$HL_NAME"'/state/hyprdrive'; }
store() { SU sh -c "cat \"$(SDIR)/$1\" 2>/dev/null" | tr '\n' ' '; }
store_mode() { SU sh -c "stat -c %a \"$(SDIR)/$1\" 2>/dev/null"; }
# The rig user cannot read this tree: it runs a copy of the panel's helper.
cp "$ROOT/ui/bin/hdpanel" "$GOUT/hdpanel"; chmod 755 "$GOUT/hdpanel"
panel() { SU env XDG_STATE_HOME="$(dirname "$(SDIR)")" python3 "$GOUT/hdpanel" "$@" 2>"$GOUT/panel.err"; }
icon_kitty() { [ -n "$(box_of 'icon kitty')" ] && echo 1 || echo 0; }

# A clean start (the rig user's state outlives a run); the favourites are put
# back as they were at the end.
SU rm -f "$(SDIR)/dock-hidden-apps"
FAVS=$(SU sh -c "cat \"$(SDIR)/favorites\" 2>/dev/null")
restore_favs() { printf '%s\n' "$FAVS" | SU sh -c "cat > \"$(SDIR)/favorites\""; }
sleep 0.6
# Pin kitty first: hidden must win over pinned too.
menu_on_kitty && click_row "Add to Favorites"; close_menu

# 0.
check "0: kitty's icon is on the dock" "$(icon_kitty)" "$(dm | grep -o 'icon [^ ]*' | tr '\n' ' ')"
menu_on_kitty; click_row "Get Info"; [ -n "${HDG_SHOT:-}" ] && { $R shot "$GOUT/info.png" >/dev/null 2>&1; cp "$GOUT/info.png" "$HDG_SHOT"; }
check "0: Get Info lists Hide from Dock" "$( [ -n "$(rowbox 'Hide from Dock')" ] && echo 1)" "$(dm | grep '^ row' | tr '\n' ' ')"
check "0: ... unticked, the store empty" "$( [ -z "$(store dock-hidden-apps)" ] && ! dm | grep '^ row' | grep '"Hide from Dock"' | grep -q 'glyph=.\+' && echo 1)" "store [$(store dock-hidden-apps)]"

# 1.
click_row "Hide from Dock"; sleep 0.8
check "1: ticked, the menu closed" "$( ! dm | grep -q '^ row' && echo 1)" "$(dm | grep '^ row' | head -3 | tr '\n' ' ')"
check "1: no kitty icon on the dock (pinned and running)" "$(is "$(icon_kitty)" 0)" "$(dm | grep -o 'icon [^ ]*' | tr '\n' ' ')"
check "1: the store holds kitty, mode 600" "$(store dock-hidden-apps | grep -q kitty && [ "$(store_mode dock-hidden-apps)" = 600 ] && echo 1)" "store [$(store dock-hidden-apps)] mode $(store_mode dock-hidden-apps)"
check "1: kitty's window is still open" "$( [ -n "$(J clients | jq -r ".[] | select(.address == \"$KITTY\") | .address")" ] && echo 1)" "$(J clients | jq -r '.[].class' | tr '\n' ' ')"
check "1: appz's icon is still on the dock" "$( [ -n "$(box_of 'icon appz')" ] && echo 1)" "$(dm | grep -o 'icon [^ ]*' | tr '\n' ' ')"

# 2.
LIST=$(panel dump | jq -r '.dockHidden[]?.id' | tr '\n' ' ')
check "2: the panel lists kitty as hidden" "$(echo "$LIST" | grep -q kitty && echo 1)" "dockHidden [$LIST]"

# 3.
ID=$(store dock-hidden-apps | awk '{print $1}')
panel dock-hidden unhide "$ID" >/dev/null; sleep 1.2
check "3: Show in the panel: kitty's icon is back" "$(icon_kitty)" "$(dm | grep -o 'icon [^ ]*' | tr '\n' ' ')"
check "3: ... the store and the panel list empty" "$( [ -z "$(store dock-hidden-apps)" ] && [ -z "$(panel dump | jq -r '.dockHidden[]?.id')" ] && echo 1)" "store [$(store dock-hidden-apps)]"

restore_favs
gate_end
