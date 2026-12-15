# Hyprdrive

Hyprdrive is a [Hyprland](https://hyprland.org) plugin that brings the best
parts of other desktops to Hyprland: a macOS- and GNOME-style overview of every
window, type-to-search, and a dock with live previews, all following your own
theme.

![Hyprdrive on native Hyprland: the overview, search, the dock and Mosaic](docs/media/hyprdrive-native.gif)

**Early access** for plain Hyprland 0.57, on any distro: take the newest
`vX.Y.Z-hl57` release from the
[release list](https://github.com/dragosol/Hyprdrive/releases) and follow
[Install](#install) below. For Hyprland 0.56 use the `hyprland-native` branch
and its releases instead. It is in continuous development, so expect
regular updates; feedback and bug reports are welcome in the
[issues](https://github.com/dragosol/Hyprdrive/issues).

This branch (`hyprland-0.57`) runs on plain Hyprland 0.57 and adds Mosaic, a
hybrid layout, alongside the overview, a full dock with stacks and search. On
[Omarchy](https://omarchy.org/) it notices Omarchy and integrates with it.

[Website](https://hyprdrive.shastasia.com) ·
[Demo film on YouTube](https://www.youtube.com/watch?v=RRkIViQvAOY) ·
[All config keys](docs/CONFIG.md)

> Built and tested against Hyprland **0.57.2**, in a headless test rig, with a
> **Lua** config (`hyprland.lua`). Other Hyprland versions are not supported by
> this branch: the plugin refuses to load on an ABI mismatch, which shows up as
> `[he] Version mismatch`. For Hyprland 0.56 use the `hyprland-native` branch.

## What it does

### Overview

Tap Super (press and release, no other key), or swipe up with 3 fingers:

![Tap Super: every window on every desktop, in one overview](https://hyprdrive.shastasia.com/readme/overview.gif)

- A mission-control grid of real, compositor-rendered windows. On a trackpad it
  follows your fingers, and reversing mid-swipe undoes it. Hover a tile to lift
  it, click to go there, or close it with its X.
- **Search, calculate or run:** just start typing. Installed apps, open windows,
  files and GNOME search providers come up in one list, sums are worked out as
  you type, and a command can be run straight from the field.

  ![Just start typing: apps, windows and files in one search](https://hyprdrive.shastasia.com/readme/search.gif)

- **Input methods** (`general:input_method`, on by default): with fcitx5, ibus
  or another input method running, the search field, a dock menu's filter and
  Rename and the stack pane type through it as any app's field does: the
  composition shows underlined in the field, the candidate window sits under
  the caret, and Enter, Escape and the arrows do what they always do once
  nothing is being composed. With no input method running nothing changes.
  Needs the `hyprdrive-ime` helper that `make install` puts beside the plugin.

- **Power and session actions** (`search:power_actions`, on by default): type
  lock, log out, restart, shut down or hibernate and that action comes up, run
  with whatever this system has (Omarchy's own commands, else uwsm, loginctl or
  systemctl). All but Lock ask for a second Enter first. Lock comes up only
  where something can lock this session: Omarchy's command, hyprlock, or
  `loginctl lock-session` while an idle daemon of yours (hypridle, swayidle)
  is there to answer it.

- A **workspace strip**. Drag a tile onto a strip cell and the window moves
  there. Drop it on the empty cell and it gets a desktop of its own.

  ![Drag a window to a new desktop](https://hyprdrive.shastasia.com/readme/new-desktop.gif)

  Hold Super over the strip and, when there are empty desktops between the
  others, a **Clean Up Empty Desktops** button appears under it, by the
  pointer. Click it and the desktops with windows close ranks on that monitor
  (`strip_cleanup_button`, on by default).
  On an empty desktop it works too: it moves you to the nearest desktop with
  windows and removes the empty one with the rest
  (`strip_cleanup_takes_current`, on by default).

  **Right-click a desktop** in the strip for its menu (the dock's menu, opened
  there): Move Left / Move Right, New Desktop After This, Move Windows to
  another desktop (or a new empty one), its Layout (Dwindle, Scrolling, Mosaic
  while Mosaic is on), Remove This Desktop for an empty one, Clear Empty
  Desktops, and Close All Windows, which asks again first. Right-dragging a
  desktop still moves it.

- **Hold to swap:** drag a window over another one and hold it there. Let go
  and the two trade places (`drag:hold_to_swap`, on by default). Works between
  windows of the same desktop in every layout, the Mosaic canvas included.
- Step through desktops with the scroll wheel, a trackpad swipe (with magnetic
  detents and a name pill on the card the swipe is settling on) or the
  keyboard.
- Several monitors act as one. The overview opens and closes on all of them,
  and Tab walks from the search to each monitor's grid.
- On a scrolling-layout desktop, the 3-finger swipe first scrolls that
  desktop's windows, then carries on into the next or previous desktop past
  either end.
- **Window order** (`overview_tile_order`): tiles go by last used (the
  default), by the order the windows were opened, or laid out to match where
  the windows sit on the desktop. The order holds still while the overview is
  open.
- **Sized to the screen** (`ui_scale`, `1` by default; `auto` to turn it on): the search
  bar, its results and the desktop strip take the same share of a laptop screen as of a
  4K one, so the windows keep the room. Text and click targets shrink by a
  tenth at most. A number from 0.5 to 1 picks one size for every monitor; `1`,
  the default, is the full size everywhere.
- **Right-click a window in the overview** (`overview:tile_menu`, on by
  default), or press the Menu key or Shift+F10 on the selected one: Go to
  Window, Move to Desktop (any other desktop, or a new one), Move to
  Scratchpad, Fullscreen, Float or Tile, Minimize, Get Info and Close Window.
  A right drag on a window still resizes it.
- **Right-click a search result** (or press the Menu key or Shift+F10 on the
  selected one) for what it can do: Open and its other actions (New Window,
  Quick Look, Show in File Manager, Copy Path, Add to Dock, Move Window to This
  Desktop, Close Window), **Suggest First for "what you typed"** -- it comes
  first for that, and for what you type on from it, with a pin on its row --
  **Never Show This**, Never Show a whole kind of suggestion (AI agents, the
  calculator, Define and Translate, web search), and Copy Name.
- **Search tags** (`search:tags`, on by default): a result's right-click menu
  has **Add Tag…** -- type one or more words (commas or spaces between them),
  Enter -- and typing a tag later lists that result even when its name does
  not match, a little below the results whose names start with what you
  typed, with "tag: work" beside it. **Remove Tag** rows take them off again.
  Tags work for apps, files and folders, and the system menu's entries; they
  live with the pins in `~/.local/state/hyprdrive/search`. Off, the tags are
  kept but unused.
- **Search learns** (`search:learn`, off by default; turn it on in Settings > Search): run a result that was
  not first for what you typed, twice, and it comes first for that. A pin
  beats what was learned; Never Show beats both. Unused for 60 days, a lesson
  is forgotten. Only searches are learned: a `/agent` command, a pick of an
  agent row, and anything longer than three words or 32 bytes (text the AI
  agents are offered as a prompt) are never kept. The pins, hidden results and lessons live in
  `~/.local/state/hyprdrive/search` (private to you), and Settings > Search
  lists them, with a way to undo each and to forget everything learned.
- **Search results text size** (`search:results_text_size`): small, default,
  large, larger, or custom with a slider from 80% to 150%
  (`search:results_text_scale`). It sizes the results under the search bar --
  their headings, rows and the preview -- and not the bar itself, on top of
  General's Text size. The rows grow with the text, so a larger size shows
  fewer results at once.
- **Keys act on what you point at:** Super+F, Super+T and the other window
  shortcuts act on the hovered tile, and on a hovered window preview in the
  dock.
- **Hot corner** (off by default): rest the pointer in a screen corner to open
  the overview, and again to close it. Pick the corner and the delay; an
  optional ripple runs across the screen.

### Desktops

- **Super+scroll** moves the row of desktops itself, empty ones included
  (`binds:scroll_desktops`, modifier `binds:scroll_desktops_mods`; it replaces
  whatever had that chord, such as Omarchy's "scroll active workspace"). One
  spring carries the row: quick notches add up without a stop, scrolling back
  turns it round where it is, several desktops slide past on a fast spin,
  motion blur and all. `binds:scroll_desktops_smooth`, `_ticks`, `_sticky`,
  `_stop_at_empty` and `_populated_only` shape it; `animation:desktop_row_bounce`
  and `animation:desktop_jump_through` are its two animation switches.
- **Push a window to the next desktop:** drag a window, file or folder to the
  left or right edge of the screen and hold it there (`drag:spring_edges`).
  Keep holding to keep going.
- Desktop changes made by a key and those made by focus moving to another
  desktop can each be made instant (`animation:desktop_keyboard`,
  `animation:desktop_focus`).
- **Fullscreen gets its own desktop:** a window that goes fullscreen from a
  desktop it shares moves to a desktop of its own beside it, and comes home
  when it leaves fullscreen or closes. Moving a window onto a desktop with a
  fullscreen app takes that app out of fullscreen. A plugin reload keeps
  fullscreen windows fullscreen.
- **Fullscreen and the scratchpad:** a fullscreen window put in a scratchpad
  that holds other windows becomes a window there. Made fullscreen in such a
  scratchpad, it leaves it for a desktop of its own: the empty desktop nearest
  yours, or a new one right after yours (`general:scratchpad_fullscreen_desktop`,
  on).
- **Super closes the scratchpad:** pressing Super with a scratchpad up hides
  it, with its close animation, as the overview opens; a scratchpad opened
  from the overview hides as Super closes the overview
  (`general:scratchpad_close_with_overview`, on).
- **No stray empty desktops:** when monitors, scale or layout change, the empty
  desktops in between are removed and the later ones move down.
- **Wine, Proton and Steam** windows show their real name and icon.
- **Show desktop:** Super+D slides every window on the desktop off the screen,
  each by its nearest edge, and brings them back on a second press -- at any
  point, even halfway, where they turn round on the same spring. Nothing is
  retiled: they come back to the places they left. Switching desktops, opening
  the overview or a new window, or picking one of them in the dock brings them
  back too. On by default; Settings > Keybinds > Show desktop turns it off or
  moves it to another key.
- **Switch to the last window** (off by default): Alt+Tab goes back to the
  window you were in before this one, on whichever desktop it is, and a second
  press comes back. Settings > Keybinds > Switch to the last window turns it
  on or moves it to another key; off, your config's Alt+Tab stays.
- **Fixed-size windows tile at their own size:** Super+T (Hyprland's float
  toggle, any bind of it) on a window that cannot be resized -- a Wine login, a
  game in a window, Minesweeper -- puts it in the layout at exactly its size,
  centred in its tile, and the next press floats it again. Dwindle used to
  refuse such a window, and scrolling and Mosaic stretched it, which a Wine
  program answers with a storm of resizes (Battle.net's login flickering white,
  the wheel lost in GTK apps). A tile smaller than the window lets it overflow
  rather than squeeze it, kept on screen while its tile is. Only that window's
  tile is touched: Hyprland's `misc:size_limits_tiled` would do the overflow but
  also pulls every tiled window onto the screen, which piles up the infinite
  canvas, so Hyprdrive leaves it off.

### Dock

- **Dash-to-Dock behaviour**, counted over the desktop you are on: launch,
  focus, cycle, whole-app minimize and restore, favourites, running dots,
  notification badges and autohide. It can stay on one monitor, list only the
  current desktop's apps, and make tiled windows shorten to clear it when it
  does not hide.
- **Live previews:** hover an icon to see its windows live. Several windows
  arrange in rows inside one rounded panel whose corners match your window
  rounding. Click a preview to go to that window.
- **Minimize and restore** fly into the icon and back out, motion-blurred.
- **Right-click** an app for its windows, its desktop actions and moving its
  windows to another desktop. Type with the menu open to filter its windows
  and options; arrows and Return pick, Esc clears the filter, then closes
  (`dock:menu_filter`, on by default). With several windows open, each window
  row has its own Maximize and Fullscreen buttons.
- **Out of the way of fullscreen apps:** by default the dock keeps away from
  fullscreen games and the screensaver, and it never takes the keyboard or the
  mouse from a game. Settings > Dock > Visibility has "Hide dock over all
  fullscreen windows" (`dock:hide_over_fullscreen`, off) and "Keep it away
  from games and the screensaver" (`dock:hide_over_games`, on). For one app,
  right-click its icon > Get Info > Hide Dock in Fullscreen.
- **Attention, per app:** right-click an app > Get Info > "Focus When It Needs
  Attention" brings its window up as soon as it asks for attention; "Never Ask
  for Attention" ignores its requests (no jump, no "Needs attention", no focus).
  Ticking one clears the other; both are off by default.
- **Never Move to Scratchpad:** right-click an app > Get Info > "Never Move to
  Scratchpad" keeps its windows out of every scratchpad: a move there (Super+Alt+S,
  a dispatcher, a drop) is refused and the window stays where it is. Off by default.
- **Open maximized or fullscreen:** an app's right-click menu can open it
  maximized, fullscreen, or always in fullscreen. Window previews have their
  own right-click menu and a close button.
- **Stacks**, in the macOS style. A pinned folder shows its newest files as a
  pile. Click it and they fan out, or they open in a searchable grid when a fan
  would not fit. Space previews the hovered item through GNOME Sushi, or
  Omarchy's Folio where Sushi is not installed (`quick_look_app`). The preview
  grows out of the item and shrinks back into it (`quick_look_from_item`), and
  it never takes the focus or moves the pointer, so hover the next item and
  press Space again (`quick_look_keeps_pointer`; both on by default). Drop
  files onto a stack to move them in, or onto Trash. Drag files out of a fan
  into any app. A download in progress shows a progress bar. Downloads is
  pinned on first run. The fan can stand in a straight column instead of an
  arc (`dock:stack_fan_straight`, off by default).

  ![A Downloads stack fanning out, with a Space preview](https://hyprdrive.shastasia.com/readme/stacks.gif)

- **Spring-loaded apps:** hold a dragged file over a running app or one of its
  previews, and the app comes forward for the drop (`drag:spring_dock`).
- **Mounted drives** and network shares (SMB, SFTP, NFS, WebDAV) as dock items,
  in the order you choose (off by default), and a Trash that shows when it has
  something in it.
- **Pulse busy apps** (off by default): an app's running dots pulse red while
  it, with the processes it started, uses more CPU than a threshold you set.
  Pick the colour in the settings (`dock:cpu_pulse`, `dock:cpu_pulse_threshold`,
  `dock:cpu_pulse_color`).
- **Your own icons:** give any app on the dock a different icon, from your icon
  theme, a file, or the selfh.st logo collection.
- **Feel:** icons tilt toward the pointer and lean into a press, urgent apps
  wiggle, and the frosted glass follows Hyprland's blur settings.
- **Genie minimize** is in, but broken for now: it is forced off and marked
  Broken in the settings.

### Mosaic

**Mosaic** (experimental, on by default) is a third layout beside Dwindle
and Scrolling, after GNOME's planned Mosaic. Each window keeps its own size,
and the windows gather in one tight cluster in the middle of the screen, with
no holes between them. Opening a window never resizes the others. When they no
longer fit, the desktop tiles them in Dwindle style, and it goes back to the
mosaic once they fit again. Each app's size is remembered.

- **Rearrange by dragging:** Super+drag a window and drop it. It lands on the
  side of the cluster you dropped it on, or in the middle when the others can
  close around it, and the other windows hold still until you let go.
- **Stack windows in columns** (off by default, `mosaic:stack_columns`):
  Super+drag a window and hold it above or below another for a second and a half
  (`mosaic:stack_hold_ms`). The two light up a little more every moment of the
  hold (`mosaic:stack_warmup`), then as a group; let go and they stack in one
  column, which the mosaic places like one window. It works on the zoomed-out
  canvas too. Move away before letting go to cancel, and drag a window out of
  the column to unstack it.
- **Resize from any corner or edge** (Super+drag there, or a plain drag on a
  corner): the other windows hold still while you drag, in the cluster and in
  the tiles alike, and settle when you let go.
- **Keyboard:** set `mosaic:focus_binds` to a modifier (for example `SUPER`)
  for Mosaic-aware focus on the arrow keys; adding Shift swaps the focused
  window with its neighbour in that direction.
- **Switching:** Super+L cycles a desktop through Dwindle -> Scrolling ->
  Mosaic (`hyprdrive-layout-cycle`), and each desktop keeps its layout across a
  reload or a reboot. Desktops start in your usual layout; set `mosaic:default`
  to start new ones in Mosaic. Pick another chord with `mosaic:cycle_bind`
  (e.g. `"SUPER + M"`, or `"none"` to keep a Super+L of your own), or turn
  Mosaic off with `mosaic:enabled = false` or in the settings.
- **Infinite canvas** (off by default, `mosaic:infinite_canvas`): instead of
  tiling when the windows no longer fit, they keep their sizes and spill past
  the screen: still one tight mosaic cluster, only the gap between windows, on
  a canvas you pan across. Turning it off puts the desktop straight back in the
  mosaic (or its tiles).
  - **Focus pans smoothly** (`animation:canvas_curve`, the house curve by
    default, no bounce, over `animation:canvas_pan_ms`; both in Settings >
    Animation). A window focused off screen, or clicked, is brought fully into
    view and centred, keeping the window focus came from in view too when both
    fit, and a sliver of its neighbours where there is room. With the zoom
    choice below, hovering a window does the same. A window already in view
    does not move the canvas. The pointer moves with the canvas, so it stays on
    the same window.
  - **All directions** (`mosaic:canvas_directions = "all"`, the default): the
    canvas grows down as well as across.
  - **Horizontal** (`"horizontal"`): one strip. Swipe sideways with three
    fingers, or Super+scroll, to pan it; past the first or last window the same gesture switches desktops, as on a
    Scrolling desktop.
  - **Holding Super and moving the pointer** (`mosaic:canvas_super_move`):
    `"zoom"` (the default): every window shrinks onto the screen; hover one to focus
    it, click it or let go of Super to zoom back in on it, or press on one and
    drag it to rearrange the canvas while zoomed out. Right-drag a window
    (Super + right-drag, as on the desktop) to resize it from its nearest corner.
    Your screenshot shortcut shoots the zoomed-out canvas: Print (Super is
    held, but Print still runs your screenshot rather than Super+Print), a
    trackpad press bound to it, or a Super chord like Super+Shift+S. The zoom
    stays until you let go of Super, and the region picker gets the pointer. `"pan"` (All directions
    only): the pointer's place on the screen is your place on the canvas, so
    the top-left corner shows the top left of the canvas. Neither starts
    before the pointer has moved a little, and a Super+click or Super+drag
    does neither until Super is let go.
  - **Super+drag** works as in the mosaic: the window lands where you let go
    and the cluster packs around it. Resizing works there too, even zoomed out
    (press a window's corner or edge), and moving the mouse on past the
    screen's edge while resizing slides the view so the window keeps growing,
    only as far as you move. Push against the screen's edge while
    dragging to pan the canvas.

  In the overview, the desktop strip shows the whole canvas zoomed out.

It is best on large displays, and it is the part of Hyprdrive most likely to
have rough edges.

### Gestures and search tools

**Gestures:** the 3-finger up and down swipes are installed by `make install`.
Any other gesture can be bound with `hl.plugin.hyprdrive.gesture{...}`: the
overview, workspace or all-workspace swipes, scratchpad show and hide, a
one-way fullscreen, a close with a way back, a keyboard chord and more. Two
behaviours are on by default:

- `gestures:keep_swipe`: a swipe keeps going while one of the fingers that
  started it is still down.
- `gestures:swipe_while_dragging`: with one finger holding a drag, three more
  fingers can still swipe desktops.

Both read the touchpad's own multitouch slots. This needs the session's normal
read access to the touchpad device, and without it they quietly fall back to
libinput's behaviour.

**Search tools** (opt-in, see [Network use](#network-use)): `define <word>`
looks a word up in a dictionary, and `tr <lang> <text>` translates.

**Motion and animation:** one curve and one speed drive everything Hyprdrive
animates, and motion blur can be set per animation (window moves, desktop
switches, the overview, the dock) or turned off.

## Requirements

- **Hyprland 0.57** (built against 0.57.2) with a **Lua config**,
  `~/.config/hypr/hyprland.lua`. With a hyprlang `hyprland.conf` the plugin
  still loads, and both tap-Super and the dock work. The installed fragments
  (the overview's click submap, the 3-finger gestures, the settings rules) are
  Lua, though, so nothing loads them; `make install` says so and suggests what
  to do.
- **To build:** a C++23 compiler with `#embed` (GCC 15+ or Clang 19+), `make`
  and `pkg-config`, Hyprland's headers for the version you run, and the
  development files of pixman, libdrm, pango/cairo, fontconfig, libinput,
  libudev, wayland-server, xkbcommon, libsystemd, gio, glslang and Lua.
  **You do not have to gather these yourself:** `make` (and `hyprdrive
  update`) runs `scripts/prereqs.sh` first, which lists whatever is missing,
  asks, and installs it with your package manager (pacman, dnf, zypper or
  apt). Where the distro ships no Hyprland headers (Fedora's Hyprland COPR
  builds have no `hyprland-devel`), it makes them once per Hyprland version
  from Hyprland's source at the exact commit your Hyprland was built from,
  into `~/.local/share/hyprdrive/sdk`. Nothing of Hyprland is built or
  installed system-wide. On a system without `make` at all, run
  `bash scripts/prereqs.sh` first.
- **Optional at runtime:**
  - Quickshell (`qs`) 0.3 and Python 3, for the settings app
  - an icon font such as a Nerd Font. Without one, the plugin draws its own
    built-in glyphs.
  - GNOME Sushi or Omarchy's Folio, for Space-to-preview in stacks and search
  - `curl` and `jq`, for the search tools
  - `ffmpeg`, for the search easter egg

## Install

The plugin is compiled against the Hyprland on your machine, so it is built
locally rather than downloaded.

### From source (recommended)

Each Hyprland version has its own branch, and the build stops if the branch
does not match the Hyprland you have:

| Hyprland | Branch            | Release tags  |
|----------|-------------------|---------------|
| 0.56     | `hyprland-native` | `vX.Y.Z`      |
| 0.57     | `hyprland-0.57`   | `vX.Y.Z-hl57` |

The clone below picks the branch from `Hyprland --version`:

```bash
case $(Hyprland --version | grep -o 'Hyprland 0\.[0-9]*') in
  "Hyprland 0.57") BRANCH=hyprland-0.57 ;;
  *) BRANCH=hyprland-native ;;
esac
git clone -b $BRANCH https://github.com/dragosol/Hyprdrive.git ~/Projects/Hyprdrive
cd ~/Projects/Hyprdrive
make install PREFIX=~/.local
hyprctl plugin load ~/.local/lib/hyprdrive/hyprdrive.so
hyprctl reload
hyprctl configerrors
```

`make install` builds the plugin and runs the checks (`make check`: a symbol
check and the host tests). It then installs:

- `hyprdrive.so` in `$PREFIX/lib/hyprdrive/`
- the `hyprdrive-integration` CLI in `$PREFIX/bin/`
- the Lua fragments in `~/.config/hypr/hyprdrive/`, with their loader, and
  one `require` line at the end of `~/.config/hypr/hyprland.lua`
- the settings: the standalone app on plain Hyprland, or the bar panel on
  Omarchy (see below)

`PREFIX` defaults to `~/.local`. Wherever it points, the loader is written to
find the `.so` there.

`hl.plugin.load` in the loader only runs when the config is parsed, and a
`hyprctl reload` does not repeat it. So the first session needs the explicit
`hyprctl plugin load` above (or a log-out and back in). From then on the
fragment loads it at every login.

**Updating:** run `hyprdrive update`. It looks up the newest release, asks
before changing anything, then checks that release out in your checkout,
builds exactly that commit from scratch, from a fresh export of it (`git
archive` into a new directory, never in the checkout itself), installs it and
reloads the plugin.
The settings show **Update available!** beside the version when there is one;
clicking it runs the same update in your terminal. `hyprdrive update --check`
only reports. After a Hyprland upgrade (0.56 to 0.57, or back) it installs the
newest release of the matching branch. By hand, in your checkout:

```bash
git pull
ui/bin/hyprdrive install   # builds the commit checked out, from a fresh export; then offers to reload the plugin
```

`ui/bin/hyprdrive install` is the same build `hyprdrive update` makes: the
commit checked out, exported alone, so nothing in the folder that is not part
of that commit is compiled. It builds first, then reloads: the install replaces
the plugin file without disturbing the copy that is running, so nothing needs
unloading or deleting beforehand, and a failed build leaves you with the plugin
you had. If Hyprland itself was updated since you logged in, it does not
reload: log out and back in instead, since no plugin can be loaded into a
Hyprland whose binary was replaced. After a Hyprland update the plugin may
refuse to load with `[he] Version mismatch` until it is rebuilt the same way,
or with `hyprdrive update --rebuild`.

**Removal:** run `make uninstall` from the checkout. It removes the plugin, the
loader and the `require` line (a backup of `hyprland.lua` is kept). It moves
the fragments aside rather than deleting them, because they may hold your own
edits. Your saved state in `~/.local/state/hyprdrive` (favourites, stacks,
Mosaic sizes) is kept.

### With hyprpm

```bash
hyprpm add https://github.com/dragosol/Hyprdrive origin/hyprland-0.57
hyprpm enable hyprdrive
hyprpm reload
```

Write the branch as `origin/hyprland-0.57`. hyprpm's optional second
argument is a git revision, not a branch: it clones the repository's default
branch and then runs `git reset --hard <rev>`. In a fresh clone only the
default branch exists locally, so a bare `hyprland-0.57` fails with "Could
not check out revision". `hyprpm update` clones again and resets to the same
revision, so `origin/hyprland-0.57` keeps following the branch.

hyprpm builds and loads only the `.so`. Tap-Super, the dock, the search and
stacks all work from that alone. What hyprpm cannot install:

- **The Lua fragments.** Without them there are no 3-finger gestures and no
  click-to-pick submap. You can bind them yourself with
  `hl.plugin.hyprdrive.gesture{...}`, or run `make install` from a checkout
  as well. The fragments find hyprpm's build in
  `/var/cache/hyprpm/$USER/Hyprdrive/` and do not load it twice.
- **The settings app.** It lives in `settings/`, which you can run from a
  checkout as `ui/settings/hyprdrive-settings`.
- **The `hyprdrive-integration` CLI.**

hyprpm also needs `hyprpm reload` in your autostart to load the plugin at
login.

## Settings

Every option has a row in the settings: one animation curve and speed for
everything, per-animation motion blur, a trackpad gesture editor, dock and
overview options, a Search section (what the search shows, what it suggests
first, what it hides and has learned), Mosaic, dock icons, a Keybinds section that shows every
Hyprdrive bind as it is bound right now (and lets you change it), and
AC/battery performance profiles. The
same keys are plain Lua in `~/.config/hypr/hyprdrive/` if you would rather edit
files.

- **Plain Hyprland: `hyprdrive-settings`**, a standalone Quickshell window
  (needs `qs` 0.3). Run it, or bind it:

  ```lua
  if hl.plugin.hyprdrive then
    hl.bind("SUPER + COMMA", hl.plugin.hyprdrive.settings())
    hl.bind("SUPER + SHIFT + COMMA", hl.plugin.hyprdrive.settings("pane dock"))
  end
  ```

  `hyprdrive-settings --pane ID` opens one section, and `--icons APPID` opens
  the icon picker for one app. Colours come from Hyprdrive's own palette, so
  the window matches the dock and follows theme reloads. The app is new in
  this branch; tell us what breaks.
- **Omarchy:** the settings are a panel in Omarchy's bar instead
  (`dragos.hyprdrive`), and `hyprdrive-settings` hands over to it.

**Tray icon.** Hyprdrive puts its mark in your bar's tray (waybar, Quickshell
bars, KDE and any other StatusNotifierItem tray): click it for the settings;
right-click for Settings..., Open Overview, Check for Updates..., About
Hyprdrive (the version) and Quit Tray Icon. Quit hides it until you turn
**Settings > General > Show tray icon** back on (on by default; also
`plugin:hyprdrive:general:tray_icon`). The icon is a small helper,
`$PREFIX/lib/hyprdrive/hyprdrive-tray`, which the plugin starts and stops: it
talks D-Bus so the compositor never has to, ends with the plugin or the
session, and only one runs at a time (its lock is in `$XDG_RUNTIME_DIR`). It
is drawn in your theme's text colour. Your bar needs a tray for it to show; on
Omarchy the bar button above is the icon and has the same menu.
`HYPRDRIVE_TRAY=0` in Hyprland's environment never starts it.

## Omarchy integration

Hyprdrive decides once per session, and again on every config reload, whether
this is an Omarchy desktop. On Omarchy it:

- installs the bar panel instead of the standalone settings app, and restarts
  the Omarchy shell when an install changed it: the shell's own plugin reload
  keeps running the old panel ([omacom/omarchy#6981](https://github.com/omacom/omarchy/issues/6981))
- adds Omarchy's menu as a column in the search and launches terminal agents
  through `omarchy-launch-tui`
- takes its colours from the Omarchy theme's `colors.toml`
- gives Mosaic Super+L

Elsewhere none of that exists, and nothing under `~/.config/omarchy` is
created.

**Auto-detection** needs two things: an Omarchy install, and Omarchy's state
directory `~/.local/state/omarchy/current`. Any one of these counts as an
install:

- `omarchy` is on `PATH`
- `~/.local/share/omarchy/bin/omarchy` exists
- `$OMARCHY_PATH` is set

Either half on its own is not enough. A home directory carried over from an
Omarchy machine, or a stray `omarchy` script, does not make a desktop Omarchy.

**Overrides**, strongest first:

| how | effect |
| --- | --- |
| `HYPRDRIVE_NO_OMARCHY=1` in Hyprland's environment | never Omarchy, whatever else says so |
| `HYPRDRIVE_INTEGRATION=omarchy\|none\|auto` | per session (a test run, a nested instance) |
| `plugin:hyprdrive:integration = "omarchy" \| "none" \| "auto"` | the standing preference, in your config |
| auto | the detection above |

To see the answer and why: `hyprctl hyprdrive-integration` asks the running
plugin, and `hyprdrive-integration --why` works without a compositor (it is
what `make install` asks). Force a plain install on a machine that has
Omarchy files with `HYPRDRIVE_NO_OMARCHY=1 ui/bin/hyprdrive install`.

## Theming

![Change the Omarchy theme and Hyprdrive follows](https://hyprdrive.shastasia.com/readme/themes.gif)

Hyprdrive ships no colours of its own. Rounding, blur, shadows and the
selection colour come from Hyprland's live values (`decoration:*`,
`general:col.active_border`). The palette (background, text, accent, selection
and so on) is resolved in this order:

1. the `theme:*` keys, if you set them
2. `theme:palette_file`: a colors.toml-style file, a pywal `colors.json` or
   matugen JSON
3. Omarchy's `colors.toml`, on Omarchy
4. values derived from Hyprland's own

The glass of the dock, the search and the strip is tinted with
`dock:background_color` / `dock:background_opacity` if you set them, otherwise
with your theme's background, otherwise with your Ghostty terminal's background
and opacity.

Change your theme and reload, and Hyprdrive follows.

## Configuration

All keys are in **[docs/CONFIG.md](docs/CONFIG.md)**, which is generated from
`Config.cpp`, so it is always complete. Everything lives under
`plugin:hyprdrive:`, for example:

```lua
hl.config({ plugin = { hyprdrive = { hot_corner = { enabled = true }, dock = { autohide = false } } } })
-- the overview's search and strip at one size on every monitor ("auto" fits each screen)
hl.config({ plugin = { hyprdrive = { ui_scale = 0.8 } } })
```

The fragments in `~/.config/hypr/hyprdrive/` load in filename order. Each one
has a machine-owned half, which is rewritten on reinstall, and a raw-snippet
block below `BEGIN raw-snippet`, which is yours. Lua's last assignment wins, so
a line there overrides the generated one above it.

**Dispatchers** (`hl.plugin.hyprdrive.<name>(arg)` in Lua,
`hyprdrive:<name>` in hyprlang):

| dispatcher | argument | what it does |
| --- | --- | --- |
| `overview` | `toggle`/`open`/`close` `[monitor\|all]`, `select`, `tab` | open, close, or commit the overview |
| `navigate` | `left`, `right`, `up`, `down` | move the selection |
| `window` | `select`, `close`, `click` | act on the overview window under the cursor |
| `minimize` | `window`, `restore` | minimize into the dock, or restore |
| `hotkey` | `overlay`, `1`-`10` (optionally `shift`/`ctrl`) | dock slot accelerators (unbound by default) |
| `stack` | `pin`/`unpin`/`toggle`/`open <path>`, `view`, `sort`, `clear`, ... | dock stacks |
| `focus` | `l`, `r`, `u`, `d` | Mosaic-aware focus by direction |
| `swap` | `l`, `r`, `u`, `d` | Mosaic-aware swap with the neighbour in that direction (Hyprland's own swap elsewhere) |
| `gesture` | a gesture spec | bind a trackpad gesture to a Hyprdrive action (see Gestures) |
| `desktop` | `next`, `prev` | the next / previous desktop along the focused monitor's row (`binds:scroll_desktops_stop_at_empty` / `_populated_only`; Super+scroll, `binds:scroll_desktops`) |
| `settings` | `open`, `toggle`, `close`, `pane <id>`, `icons <app>` | open the settings |
| `show_desktop` | `toggle`, `on`, `off` | slide the desktop's windows out of view and back (Super+D) |
| `debug` | `frames`, `mem`, `gesture <script>`, ... | diagnostics and test hooks, see [docs/DEBUG.md](docs/DEBUG.md) |

```lua
-- Guarded: if the plugin is unloaded or fails to load, hl.plugin.hyprdrive is
-- nil, and an unguarded line would stop Hyprland registering ANY of your binds.
if hl.plugin.hyprdrive then
  hl.bind("SUPER + TAB", hl.plugin.hyprdrive.overview("toggle all"))
  hl.bind("SUPER + H", hl.plugin.hyprdrive.minimize("window"))
end
```

## Network use

Hyprdrive only goes online for the four features below. The native install
switches the two search tools on, but they send nothing until you type
`define` or `tr`; the icon download only runs when you open it in the settings.
Turn the search tools off in Settings > Search.

| setting | sends | to |
| --- | --- | --- |
| `search:dictionary = true` | the word after `define` | `en.wiktionary.org` |
| `search:translate = true` | the text after `tr` | `api.mymemory.translated.net`, or your own `search:translate_endpoint` (e.g. LibreTranslate) |
| settings -> Icons -> selfh.st | nothing you type; downloads the logo index once a day and the logos you pick | `cdn.jsdelivr.net` |
| the settings' update check (on; `hyprdrive update --never-check` turns it off) | nothing about you; asks for the latest release at most every 6 hours, only while the settings are open | `api.github.com` |

`hyprdrive update` also fetches the repository with `git` when you install
an update. The update check follows no redirects and caps every response.

The search tools run `curl` off the compositor thread. Your text is passed as
an argument, never through a shell.

## Honest notes

- **Hyprland 0.57.2 only, and new.** This branch is the port to Hyprland
  0.57. It has so far been tested only in a headless test rig (the behaviour
  gates), not yet in a real session on real hardware. The 0.56 line, which
  has had that use, lives on branch `hyprland-native`. Each Hyprland release
  changes the plugin ABI, and a new one needs a rebuild at the least, maybe a
  port.
- **Mosaic is experimental**, and so is the standalone settings app.
- **Genie minimize is broken** for now, so it stays off whatever the setting
  says.
- **hyprlang configs are second-class.** The plugin works, but the shipped
  binds and gestures are Lua fragments.
- **Trackpad features** were developed on one machine's touchpad. The headless
  test harness drives gestures synthetically (`hyprdrive:debug gesture`,
  [docs/DEBUG.md](docs/DEBUG.md)), so their logic is covered, but your
  libinput settings may still feel different.
- This is a compositor plugin. A bug in it can take the session down rather
  than just an app. `make install` refuses to install a build whose symbol
  check failed; please report crashes with the `coredumpctl` backtrace.

## Credits

- **Vaxry** and the [hyprland-plugins](https://github.com/hyprwm/hyprland-plugins)
  contributors. This repository is a fork of that tree, and Hyprland's plugin
  API is what makes any of this possible (BSD-3-Clause, see `LICENSE.BSD`).
- **yayuuu**, whose `scrolloverview` plugin Hyprdrive grew from. Old configs
  that use the `scrolloverview` names still load for one release.
- **dragosol**: Hyprdrive itself, the dock, stacks, Mosaic and the Omarchy
  integration.

Contributing: [CONTRIBUTING.md](CONTRIBUTING.md). The rules there are short
and every one of them is a crash that already happened.

## License

Hyprdrive is free software under the GNU General Public License, version 3,
from version 1.9.66 on (`LICENSE`, `NOTICE.md`). Earlier versions were BSD
3-Clause and stay that way. The parts that come from Hypr Development's plugin
code, and what other people contributed before 1.9.66, keep their BSD 3-Clause notice (`LICENSE.BSD`).

You may use, study, change and share it. If you share a changed version:

- it stays under the same license, with its source;
- the settings keep the name "Hyprdrive" and the "by dragosol" signature, as
  they are;
- it says it is a modified version, and does not present your changes as mine.

If you want something this does not allow, ask: github.com/dragosol.
