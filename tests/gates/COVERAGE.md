# Behaviour gates: what they cover

The designed behaviours come from the owner's list (memory file
`project_hyprdrive_designed_behaviours.md`, compiled 2026-11-10; dates are his
messages). Each row is one behaviour. A gate named here asserts it on the
headless rig (`tests/gates/run.sh <gate>`); "partly" means the gate asserts
the part named, not all of the row. "Not covered" says why.

Run all: `make gates` (or `tests/gates/run.sh`). Each gate's header comment
lists its asserts and the control that makes it fail.

Covered: **42 of 81** rows (35 fully, 7 partly); 39 not covered, each with its reason.

## Mosaic (pure)

| behaviour | gate |
| --- | --- |
| Windows cluster tight, centred on the screen, gaps = theme gaps only [10-14..11-02] | `mosaic` (2: bounding box centred +-2 px, every nearest neighbour 14 px) |
| Wide gaps that leave a window off-screen are a bug | partly: `mosaic` (2, nearest-neighbour gap) |
| Opening a window NEVER resizes existing windows [10-14] | `mosaic` (1) |
| New windows open at their remembered size [11-04] | `mosaic` (3) |
| ... nearest the cursor [11-04] (`spawn_at_cursor`) | `mosaic` (4: pointer top-left / bottom-right) |
| Remembered size logged only from PURE mosaic, never a shrunk/hybrid size [10-15] | partly: `mosaic_hybrid` (2: the sizes after tiling are the pure ones); not covered: a size changed while tiled must not be remembered (needs a reopen after a hybrid resize; next batch) |
| Others stay still while one window is drag-resized; rearrange after release [10-14] | not covered: needs a sampled drag-resize with the rig pointer (corner hit-target positions); next batch |
| Keyboard resize (Super +/-) may rearrange live [10-14] | not covered: the binds are Omarchy/user config, not in the vanilla rig config |
| Resize has a CALCULATED LIMIT; past it the desktop darkens and drops to hybrid [10-14] | not covered: the darkening is a pixel effect during a live drag; the limit needs a drag past it (next batch) |
| Super+arrow focus and Super+direction/drag swap as in dwindle [10-14, 10-16, 10-24] | not covered: focus_binds = auto is Omarchy-only; next batch with explicit binds |
| Drag to the cluster centre puts it in the centre; any side is a valid drop [10-16, 10-27] | not covered: Super+drag drop targets, next batch |
| Corner resize always available; Super+right-drag resizes [10-11, 10-27] | not covered: as above |
| Dragging past the screen edge expands only as far as the cursor moves [10-27] | not covered: as above |
| Floating arrivals join the mosaic unless tagged `hyprdrive-float`; Sushi never rearranges [10-14, 10-28] | not covered: needs a floating-by-rule fixture + a tagged one (easy next) |
| Windows float only when the user floats them (`general:open_tiled`, off by default; always on Mosaic; rules, the tag, splash/palettes honoured; Wine/X11 dialogs and fixed-size windows tiled; the user's float survives a remap) [11-10, 11-11] | `placement` |
| Super+T toggles a fixed-size window between tiled-at-own-size and floating [11-10] | `own_size_tile` (older gate, still run by `run.sh`) |
| Spawn animation matches dwindle's (right size from frame one) [10-29] | not covered: needs a filmed first frame (wf-recorder); a one-shot grim returns stale frames |
| "Maximize from dock" keeps its own animation [10-29] | not covered: motion |
| Stacks in columns (`mosaic:stack_columns`, off by default): a Super+drag held above/below a window 1.5 s lights the group, the drop stacks them in one column placed as one; under 1.5 s, moving away, or dragging one out = plain Mosaic [11-26] | `mosaic_stack` (1: a short hold is pixel- and box-identical to plain Mosaic; 2, 3: lit, then a column of 2 and of 3; 4: moved away = out, plain drop; 5: dragged out = plain drop; 6: spam; 7: on the canvas) |
| Stacks in columns, the warm-up and the zoomed-out canvas (`mosaic:stack_warmup`, on by default): the group lights up during the hold before it arms, out when the pointer leaves; zoomed out, the hold works on the tiles as drawn and the release stacks [12-03] | `mosaic_stack_warm` (1: warming at 0.6 s, warmer at 1.3 s, armed, pixel-visible, the drop stacks; 2: let go warm = plain drop, light out; 3: warm-up off = pixel-identical to the plain drag; 4: moved away = out; 5: zoomed out warms, arms, the release stacks; 6: zoomed release before arming = no column; 7: zoomed corner resize never arms; 8: Super let go armed = no light, no stack) |
| Stacks in columns, reaching every window [12-03: "it doesn't move focus to a stack item off the screen nor does the 'push with cursor through edge' move my view toward that app", "not even zoom out shows the stack fully", "I also can't remove items from the stack easily"]: a column taller than the screen is packed whole; focus (binds, by address) brings any of it on screen; the edge push pans up and down to it (all directions, and a horizontal canvas with such a column); zoomed out it is drawn whole; a window dragged out zoomed in or out leaves the column, which closes up; the overview tile menu's Remove from Stack (only in a stack) puts it beside its column | `mosaic_stack_reach` (0-8) |

## Hybrid tiling

| behaviour | gate |
| --- | --- |
| Entered when windows no longer fit (infinite canvas off) [10-26] | `mosaic_hybrid` (1) |
| Behaves exactly like dwindle (swap any window incl. the big one) [10-14, 10-24] | partly: `mosaic_hybrid` (1: tiles cover the screen without overlap); swaps not covered |
| Leaves by itself when the pure sizes fit again; sizes and shapes return [10-14, 10-15] | `mosaic_hybrid` (2) |
| A short-lived window must not leave the desktop stuck in tiling [10-15] | `mosaic_hybrid` (3) |
| Never switches to real dwindle [10-11] | `mosaic_hybrid` (4: layout stays mosaic) |
| Super+L cycles scrolling / dwindle / mosaic [10-11] | not covered here: `tests/layout_cycle_test.sh` (host test of the cycle) covers the order; a rig gate is next |

## Infinite canvas

| behaviour | gate |
| --- | --- |
| Off by default; when off, overflow goes to hybrid tiling [10-26] | `mosaic_hybrid` (1, and its control turns the canvas on) |
| Windows spill at their own sizes, none on another | partly: `own_size_tile` (infinite canvas case) |
| Defaults "all directions" + "zoom out to every window" [10-27] | not covered: config defaults are host-tested (`tests/config_defaults_test.py`) |
| Focusing pans into view with the curve; hover pans; cursor carried ON PURPOSE; a pan never turns instant [10-26, 11-01] | not covered: motion over time; needs filmed frames |
| Zoomed out (Super held): hover selects, labels, drag, W closes, screenshots, swipes and Super+scroll switch desktops, edge-push to the next actual desktop [10-27..11-01] | not covered: needs Super held across pointer motion plus pixel checks; next batch for "W closes without leaving zoom" |
| Zoomed out by the fingers (3-finger down): a desktop swipe past half lands on the next desktop, one called back leaves every window where it was drawn [11-09, 11-13] | `canvas_zoom_swipe` |
| Super+scroll does not pan; panning past the last window changes desktop [10-26, 10-30] | not covered: next batch (`ptr scroll` with Super held) |
| Overhanging windows slide with the switch; no gap between desktops in overview [10-29..11-02] | not covered: motion/pixels during a switch |
| Push-through at an edge: light push = dock only, harder = moves on; no focus under the dock zone [11-09] | not covered: `ptr rel` pushes can drive it; thresholds are tuned values, next batch |

## Focus and attention

| behaviour | gate |
| --- | --- |
| Switching to a window from the overview puts the cursor on it, centred [10-29, 11-09] | `overview` (3: centred unless the click was on it already, as the handoff code says) |
| ... from the dock previews [10-29, 11-09] | not covered: previews have no debug hook; locating them needs pixels |
| A window that opens unprompted does not take focus or the cursor [11-05] | `mosaic` (5) |
| A modal (Steam sign-in) never traps the cursor [11-01] | not covered: needs an XWayland modal fixture |
| Dock ICON click minimizes/restores the app's windows on the active workspace, no cursor move [11-09] | `dock_click` (1-4) |
| Dock PREVIEW click or Ctrl+click focuses [11-09] | not covered: `debug activate` takes no modifiers, previews have no hook |
| Super+key over a dock PREVIEW acts on that window, as over an overview tile [11-11: "if I mouseover a window preview in the dock I should have access to all the same super+keybind functionality as I do in overview"] | `dock_preview_keys` (1: the pane stays while Super is held; 2-3: Super+F there and back, the focused window untouched; 4: between the cells -> the focused window; 5: Super+W closes it, one cell left; 6: `window close` on the last cell, the pane goes); the cells are found with `debug dockmenu` |
| A dock that is not drawn (a fullscreen window on Hyprland's solitary path) or a held pointer (a game's lock) takes no input: the window keeps its keys, clicks and relative motion [issue #11] | `dock_fullscreen_input` (1: opaque fullscreen, pointer on the undrawn pill: key and click reach the window, the dock does nothing; 2: a composited fullscreen window still gets the drawn dock; 3: pointer resting on the dock, then a pointer lock: keys and relative motion reach the game). XWayland's own lock emulation (Wine) is not covered |
| The dock keeps away from a fullscreen game or the screensaver by default (`hide_over_games`), from every fullscreen window with `hide_over_fullscreen`, or from an app checked "Hide Dock in Fullscreen" in Get Info (wins over both); it goes when the window appears, with no pointer motion [11-12: "setting for first option with a sub-setting for games and screensaver only", "an option under dock context menu in get info for specific apps to not show dock in fulscreen"; 11-13: "by default dock should be 'only keep it away from games and screensaver'"] | `dock_fullscreen_input` (4: defaults -- reveals over a plain fullscreen app, the pointer resting on the dock it goes for the screensaver class and the edge does not bring it back; 5: hide over all -- goes for the plain app; 6: both off -- reveals over the screensaver; 7: the Get Info list with both off -- kept away from that app, not another). The Get Info row's click is not covered (no menu-row hook): the gate writes the store file |
| Get Info "Never Move to Scratchpad" (off by default): a ticked app's windows are never moved onto a scratchpad -- Super+Alt+S, the dispatcher silent or following -- and stay where they are; others still move; minimize still works [11-28: "add a toggle in 'get info' to never allow the window to go into scratchpad"] | `scratchpad_never` (0 the row, 1 unticked, 2 the store 0600, 3 refused three ways, 4 un-ticked); the overview's drop on the Scratchpad cell: not driven |
| Attention: icon jumps/wiggles, preview darkens "Needs attention", XWayland requests count, pulls focus at most once [11-01, 11-04] | not covered: needs an urgent-hint fixture (wine_state could send DEMANDS_ATTENTION); pixels for the icon; next batch |

## Fullscreen

| behaviour | gate |
| --- | --- |
| Non-game apps leave fullscreen when another window on that desktop is chosen; games stay, the other goes on top [10-30, 10-19] | partly: `x11_state` (B: a game's fullscreen toggles); the choose-another-window rule not covered (next) |
| Going fullscreen moves the app to n if free, else n+1 [11-05..11-09] | `fs_trip` (1, 3, 4) |
| ... reusing an adjacent empty desktop instead of creating one | `fs_trip` (3) |
| Exit puts everything back and removes the desktop it made | `fs_trip` (2, 3; 5, 5b, 6 = the windows' boxes in Mosaic, three windows, hybrid tiling; 5c = a change meanwhile: the normal rules), `fs_cycles` |
| Exit by closing the app while its desktop is off screen (the old "-1" debt) | `fs_move_close` (B), `fs_close_home` (C) |
| Closing an app on its fullscreen desktop removes that desktop and returns to its origin [11-11] | `fs_close_home` (A closed, B killed, D beside, E home gone, F an X11 remap, G the dock's two chips); not driven: the dock's Quit (the same sendClose as A) |
| A fullscreen window moved onto a populated desktop exits fullscreen and stays there [11-11: also by the dock menu, also a game] | `fs_move_close` (A dispatcher on a trip, C dock menu on a trip, D settled by dispatcher, E Mosaic settled by dock menu, G a game; F an empty desktop keeps it) |
| A fullscreen window moved onto an EMPTY desktop stays fullscreen there, by every path, never out of it on the way, no desktop added or left [12-03: "if I move an item that's fullscreen into an empty desktop it should just move to that empty desktop and stay fullscreen"] | `fs_move_empty` (1-2 dispatcher, 3-4 tile menu, 5 tile drag, 6 strip thumbnail drag, 7 dock Move to This Workspace, 8 alone on its desktop); `fs_move_close` F |
| A MAXIMIZED window moved onto a populated desktop is un-maximized; onto an empty one it stays [11-11: "yes"] | `fs_move_close` (H dock menu, I dispatcher, J empty desktop, K Mosaic at its own size, L an X11 client that maximizes itself: held out) |
| A window moved onto a fullscreen/maximized app's desktop takes the app out [11-11: "if I move a window into a desktop with a fullscreen app it should un-fullscreen the app in the target desktop"] | `fs_move_close` (P settled app by dock menu, Q a trip's app by dispatcher: the trip ends there, R maximized, S a game, T Mosaic sizes; all still out 3 s later); not driven: the overview drag path |
| A window opened from a fullscreen app opens beside it, visible at once; the app stays fullscreen | `fs_beside` |
| A plugin reload (`hyprdrive reload`) leaves every fullscreen window fullscreen, on its desktop, trips and debts kept, with Mosaic in the config file, Omarchy blocks renumbering and a disabled panel coming and going; a plain config reload too [11-11] | `reload_blocks` (A the CLI's steps, B `hyprctl reload`, C the trip still goes home after); the client sees one exit + re-entry in the gap (Hyprland's own reload, see FullscreenCarry.hpp) |
| Floats and dialogs over a fullscreen app go beside it too: prompted -> view + focus, closed -> back to the app, the made desktop given back; unprompted -> quiet, the view stays; a second one joins [11-11] | `beside` |
| A fullscreen window put in a scratchpad that holds others is windowed there, once, and stays so (a game's own requests held out); a window put beside a fullscreen one there takes it out; alone in a scratchpad it stays fullscreen; the overview still opens; a trip's window sent there takes the view home [11-28: "super+alt+s it into scratchpad ... stuck in a loop of going between fullscreen and out of it ... force it to windowed"] | `scratchpad_fullscreen` (A settled + Super+Alt+S, B a trip's (view home), C a game, D arrival beside it, E the scratchpad shown; every case samples the fullscreen state: at most one change). The loop itself was not reproduced on the rig (kitty, wine_state, a real Wine popup): the control fails on the windowed checks and B's view, not on a flap count |
| Made fullscreen in a scratchpad with others, the window leaves it for a desktop of its own: the empty desktop nearest the user's, else a new one right after it; out of fullscreen it goes to the user's desktop (`general:scratchpad_fullscreen_desktop`, on) [11-28: "it goes back into the nearest empty desktop, or it makes one next to the desktop the user is in, outside of scratchpad"] | `scratchpad_fullscreen` (F an empty desktop between, G one made and given back, H the user's own empty desktop, I the setting off: stays, J alone: fullscreen in place) |
| Spam-proof (50 cycles at 1 Hz and at key-repeat speed, ids unique at every sample) | `fs_cycles` |
| A window's picture stretches all the way into and out of fullscreen: drawn stretched until its box lands, live except between its first commit at the new size and its real frame, then faded back to live [11-18: "Zen snaps jankily partway through the transition"] | `fs_stretch` (1, 2 = a slowed speed, past the 2 s cap; 4 = the picture filmed through a round trip, no black hole in any frame; 5 = a fast client let go on its frames, not the settle); the fade itself: not covered, filmed by hand |
| All animated; the card slides from UNDER the origin only during the transition | not covered: motion, needs filmed frames |
| Display change removes empty desktops (21,22,28,29,30 -> 1..5), with a trip in flight, shown-empty kept [owner report 11-11] | `display_compact` |
| Super held over the overview strip: a Clean Up button under it removes the empty desktops between (1,2,5,6 -> 1..4), the overview stays open, windows untouched [11-11: "hold super over the workspace strip ... a button under the strip near my cursor to clean up empty desktops"] | `strip_cleanup` (control: the setting off); the bump and the reflow animation: screenshots/film, not gated |
| A tile dragged from a Mosaic canvas desktop onto a strip desktop: the pointer stays at the drop point while the desktop left behind pans [11-14: "after I drop the app it tries to move my mouse ... that behavior shouldn't happen in overview"] | `overview_drop_pointer` (fails on 1.9.62, a7230ff) |
| Returning to a fullscreen game leaves the pointer mapped correctly [10-19, 10-30] | not covered: XWayland pointer mapping needs an X client reading its own pointer (wine_state could; next batch) |
| An X11 client insisting on maximized gets it once; user toggles work during a storm block (3558972) | `x11_state` |
| An X11 window withdrawn and mapped again (Wine) starts clean: no stale own-size tile (no 10x10 shrink per remap), no stale MAXIMIZED in _NET_WM_STATE; a user maximize reaches X [12-08] | `x11_remap` |

## Overview, strip, dock

| behaviour | gate |
| --- | --- |
| Real windows: open/close leaves every window untouched | `overview` (1: geometry and settled pixels) |
| Tiles hold still at rest while a window's size flickers; a real resize is one reflow [11-11, the "tiles shake" reports] | `overview_rest` (1: quiet at rest; 2: an X11 client flickering its size, no tile box changes, no retarget in the grid trace; 3: a real resize moves both tiles with the size animation and ends when it did before the fix; 4: flicker after a real resize with an 800 ms size animation, no tile box changes, the follow ended, no retarget); controls: a4d6892, before the fix (fails 2 and 4), and 5cafa16, the unbounded follow (fails 4 only) |
| Grid hover fades border inactive->active; hover zooms a tile with a tooltip, reverses if abandoned [10-16, 11-06] | not covered: pixels over time |
| Super+F works on an overview window, both trees [11-06]; on the HOVERED tile [11-11: "super+f should act on the hovered tile in overview"] | `overview` (2: the focused window's tile; 2b: another tile hovered -> that one, the focused one untouched, and back; over no tile -> the focused window); Omarchy tree: `--so` run of `overview` |
| Super+T, pin, Super+Alt+F, Super+Shift+N (also Omarchy's address-of-active-window move), Super+H act on the hovered tile / dock preview [11-11: "yes"] | `overview` 2c, `dock_preview_keys` 4b (lib.sh `hover_actions`: H hovered -> H, F untouched; no target -> F); Super+H over a minimized preview restores it (4b) |
| The app menu's row preview travels from row to row like the hover pane between apps [11-11] | not covered: motion over time; filmed once (wf-recorder in the rig, contact sheets) |
| The overview's context menus (a strip desktop's, a search result's) open and close exactly as a dock icon's menu does, hanging off their cell / row as the dock's hangs off its icon [11-26: "make desktop strip context menu animate the same way"]; the dock menu's filter field comes out of the bottom, centred [11-26] | `menu_motion` (per-frame curves from `debug menutrace` against the dock menu's, open and close, within 0.02; placement on the anchor; frame cadence); `dock_menu_filter` 4c (the field's box) |
| Strip: Super+hover highlights/grows a desktop [11-06] | not covered: pixels |
| Strip: drag to reorder, renumbered without duplicates [11-06] | `overview` (4; card coordinates measured on the rig) |
| Moving cards pass smaller, underneath the main one [11-06] | not covered: motion |
| Hold a dragged window 1.5 s over another = swap (option, off) [10-13] | not covered: next batch |
| Hot corner toggles overview with a 1 s ripple [10-13] | not covered: off by default; the ripple is pixels (old `x30`-era gates) |
| Backdrop blur source option (off/static/snapshot/live/auto) [11-03] | not covered: pixels |
| Search: click-to-open off by default; selection colour distinguishable; easter egg toggle [10-08, 10-24, 11-04] | not covered here: defaults host-tested (`config_defaults_test.py`); old `g1`, `g5` |
| Search session contract (refactor p3/search): typing lists rows, auto-selects the first app, opens the band and docks the pill; arrows/Tab walk search/results/tiles/desktops; Backspace; Escape clears then closes; no match; the live field; the strip label with results; a fresh session after close + reopen | `search_keys` (state from `hyprdrive:debug search`); controls: one-line builds in `search_controls/` (re-aimed at the same product lines after the stage-2 refactor moved them into src/search/) |
| Input methods in Hyprdrive's fields (#20, `general:input_method`): no input method = typing unchanged; fcitx5 pinyin composes in the search (preedit underlined, not in the query; Space commits 你好), Backspace edits the preedit, Escape drops it then closes, arrows still walk; every close route (Escape, tile click, launching a result, Super) leaves no `hyprdrive-ime` surface and the keyboard where it belongs, a fullscreen pointer-locked game behind keeps fullscreen, keys and lock; setting off = old path; helper killed = plain typing at once; fast typing, 30 open/close cycles, dock filter then search, two monitors | `ime` (state from `hyprdrive:debug ime` and `search`; skips without fcitx5 + pinyin); control: `--control` (fcitx5 never started) |
| A search result's context menu keeps its row selected while it is open [12-01]: the pointer over other rows, other columns and the menu, typing, Escape, the Menu key's way, right-click spam | `result_menu_hold`; control: the build before the fix (`--control-so`, 1.9.70 or 97afab3) |
| A window tile's context menu in the overview (`overview:tile_menu`) [12-01]: right click (a right drag still resizes) and the Menu key; Float/Tile, Move to Desktop (another, New Desktop), Minimize, Move to Scratchpad (greyed for a Never app), Get Info, Go to Window, Fullscreen, Close Window; the tile keeps its hover; its window closed under it; the setting off | `overview_tile_menu`; control: `--control` (the setting off); the menu's rows and actions host-tested in `overview_menu_model_test` |
| Search tags (`search:tags`) [12-01]: Add Tag… in a result's menu (the shared Rename field; an input method composes in it, `ime` 9), entries split at commas/spaces, case-blind duplicates, the 32-codepoint cut, the 16-per-result cap; a tag finds its result (secondary text "tag: x"), below a name-prefix match; Remove Tag and the Remove a Tag list; survives an unload/load; the setting off keeps them unused; a store from before tags loads, an unknown record is kept | `search_tags` (control: `--control`, the setting off); the rules host-tested in `search_prefs_test`, the menu rows in `overview_menu_model_test`, hdpanel's keeping of them in `search_prefs_panel_test.py` |
| Search activation: Return focuses a running app's window, launches one that is not running, picks the keyboard's tile; a click on a row | `search_activate` |
| Search results refreshing under a press, a key or a menu [12-03, marketplace review]: a release after the rows shifted runs the pressed result, not the one in its index; a pressed result gone from the rows cancels the click; the selection follows its result and Return runs it; a menu's Open after a shift opens the menu's result, and does nothing once that result is gone; a selection whose result is gone runs nothing until a frame shows the change | `search_row_identity` (the shift is the search store edited on disk: a pin, a Never Show); control: the build before the fix (`--control-so`, afb940c) fails 1, 2, 3 (4-6 cannot tell it apart); the rules host-tested in `search_row_ref_test` |
| Search power and session actions (`search:power_actions`, 11-26): lock / log out / restart / shut down / hibernate offer their rows; Lock runs at once, the others ask ("Press Enter again") and Escape, typing, a selection move or the 4 s timeout cancel; the exact argv run (stub programs, nothing real); Hibernate follows logind; the setting off | `search_power`; control: `search_controls/power_confirm_off.patch`; rules host-tested in `power_actions_test` |
| Search with two outputs: one query/selection, each output its own pane and grid filter, Escape twice clears and closes both | `search_monitors` |
| Search hand-off [11-26]: a window promoted off a neighbouring desktop's card starts from where that card drew it, and released back (Escape or BackSpace) ends exactly where the card draws it -- no snap at either end; re-typed mid-release it turns around where it is | `search_handoff` (painted boxes per frame from the grid trace's `tile` lines; mosaic + scrolling); control: `search_controls/filter_handoff.patch`. Rig 11-26 (g70f, 60 Hz): 11/11 on the native and Omarchy builds; both controls fail 1, 3, 4 (scrolling release lands 526 px off the card) |
| Search on a short screen with a top bar (1920x1200 at 1.0667): typing never docks the pill below its rest y; hovering a strip desktop lifts the pill as far as the label needs, even off the screen, and it settles back off the strip [11-19] | `search_short_screen`; control: the build before the fix (2d9fa56) |
| The overview's proportions (`ui_scale` auto): on every screen from 1280x800 to 4K and portrait, with a top bar, the search row, results and strip stay within their share of the screen (the design's bounds), and pill, strip label, results, plate and grid never overlap; the inspector goes below 1200 logical px of width; 3840x2160 is unchanged [11-19] | `overview_proportions`; control: `ui_scale = 1` (the old fixed sizes) |
| The search results' own text size (`search:results_text_size`, #19): at larger and custom 150%, on 1920x1080 and 2880x1800 at 1.6, the rows, headings, gaps and preview pane grow with the text -- no heading meets its first row, no row text or preview line is clipped, the preview keeps default's lines when the card keeps default's rows, and the card stays on screen above the strip [11-24] | `search_results_text`; control: `search_controls/results_rows_fixed.patch` (the text grows, the rows do not) |
| Dock fan stacks, scrollbar, type-to-filter [10-08] | not covered: old `v4_stacks` (retired VM share) |
| Space's file preview, Sushi or Omarchy's Folio (`quick_look_*`): it never takes the focus or moves the pointer, grows out of the item and shrinks back into it, floats; Folio as Sushi: the same file closes it, another swaps it, spam leaves one, a close before it maps leaves none, closing it from its side clears the state [12-15] | `quick_look` (F1-F6 Folio, S1-S3 Sushi on a Sushi-only bus; driven by `debug quicklook`, the stack fan's own calls); control: `quick_look_keeps_pointer` and `quick_look_from_item` off |
| Dock preview pane wraps, concentric corners [10-16] | not covered: pixels |
| Dock context menu entries [10-13, 10-15, 10-30] | not covered: old `x28` (retired VM share) |
| Drives incl. network shares, drive order; file manager option [10-08, 11-04] | not covered: needs mounts |
| Lutris/Wine apps get proper names, icons, menus [11-05] | not covered: needs Lutris desktop files |
| Minimize/restore flight ends with the window at its box | `dock_click` (3) |
| Scratchpad always slides, follows the gesture, motion blur [10-08, 10-16] | not covered: motion |
| Super+scroll through desktops options; Super+D show desktop [10-15, 11-02, 11-10] | not covered: binds are user config; next batch with explicit binds |
| `hyprdrive load|unload|update|reload` CLI [10-24, 11-04] | partly: `lifecycle` (the unload/load the CLI does, three times, no core); the CLI script itself is host-tested (`update_cli_test.py`) |
| "Update available!" marketplace-aware flow [11-04] | not covered: network + Omarchy |
| Tray icon off Omarchy: one helper, follows the setting on reload, no respawn of a dead one, gone on unload; menu Open Overview and Quit [11-26] | `tray` (written 2026-11-26, not yet run on the rig); the helper alone is host-tested (`tray_helper_test.py`) |
| Speed setting 0 / animations off: frame sources idle at once | `anim_off` |
| Tooltips fade as one surface: the body never flashes the border colour [11-11] | `tooltip_flash` (the dock tooltip, filmed at speed 8; every label pill and the tile's close button share its ring drawing) |

## The older gates (`scripts/gates/` in the pre-split tree, `hyprdrive-fix-native`)

They drove a retired VM (`/mnt/host` share) and do not run on the headless rig.
Kept where they are; none was deleted. Superseded, fully or in part, by:

| old gate | superseded by |
| --- | --- |
| `y4_click_semantics` (plain dock click stashes the app's windows, second click restores) | `dock_click` -- now scoped to the active desktop [11-09] |
| `v6_dock_ws_scope` (dock click scope per workspace) | `dock_click` (2, 3: the window on desktop 2 is untouched) |
| `x24` (dock-click flow) | partly `dock_click` |
| `zflight_z4_z7` (minimize/restore flights) | partly `dock_click` (3: lands at its box); the flight's motion is not covered |
| `x43_raise` (an overview tile click raises the window) | `overview` (3) |
| `crash_gate` (dangling listener segfault) | partly `lifecycle` (unload/load/exit without a core) |

Not superseded (still only in the old tree): `f3b_*`, `fade_alpha`, `g1`, `g5`,
`hover_overshoot`, `reopen`, `v0_ws_gap_bound`, `v1_icon_entrance`, `v2_*`,
`v3_dock_drag_launch`, `v4_stacks*`, `v5_sushi_*`, `x1_stress`, `x26`, `x28`,
`x30`, `x32_showapps_fresh`, `x34_hotkeys`, `x46_pill_invariant`,
`x47_hover_preview`, `x48_results_band`, `x50_pill_docks`, `x51_text_cache`,
`x53_compat_alias`, `x60`..`x67` (settings app), `y7_drag_glow`, `y8_bounce_once`,
`y9_filter_reveal`, `y11_crossdesk_preview`, `y12_stash_slot_once`, `z1`..`z3`,
`z10_theme_adopt`.
