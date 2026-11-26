// hyprdrive-tray -- Hyprdrive's icon in the system tray, on plain Hyprland.
//
// A StatusNotifierItem (org.kde.StatusNotifierItem) with a com.canonical.dbusmenu
// menu: the tray protocol waybar, Quickshell bars (Serpantinum, Caelestia, ...),
// KDE, AGS and ironbar all host. Left click opens the settings; the menu has
// Settings..., Open Overview, Check for Updates..., About Hyprdrive and Quit
// Tray Icon. On Omarchy the bar button (ui/Panel.qml) is this instead, and the
// plugin does not start this helper there.
//
// WHY A PROCESS OF ITS OWN. D-Bus in the compositor would put a socket, its
// replies and a host's slow GetLayout on the compositor thread. The plugin
// (src/platform/TrayIcon.cpp) only starts this and later closes one pipe.
//
// LIFETIME. --lifeline: stdin is the read end of a pipe whose write end only the
// plugin holds; EOF (the plugin closed it -- the setting went off, the plugin
// unloaded -- or the compositor is gone, crashed or not) ends this at once. The
// session bus going away ends it too. A StatusNotifierWatcher that goes away
// (the bar restarting) does not: the item registers again with the next one.
//
// ONE INSTANCE: an flock on $XDG_RUNTIME_DIR/hyprdrive/tray.lock (never /tmp; no
// runtime dir, no tray). A second copy waits up to --wait-lock ms for it -- the
// plugin reload's hand-over, where the old copy is still exiting -- and then
// leaves quietly. Every fd this opens is close-on-exec, so nothing it starts
// can keep the lock.
//
// EVERY COMMAND IS AN argv, never a shell line, and none carries anything a
// host sent: the menu ids pick one of five fixed commands.
//
//   hyprdrive-tray [--lifeline] [--color '#rrggbb'] [--lib DIR] [--settings PATH]
//                  [--wait-lock MS]
//   --lib       where hdpanel and hyprdrive are (default: this binary's dir)
//   --settings  the settings launcher (default: LIB/../../bin/hyprdrive-settings,
//               else hyprdrive-settings on PATH)
//   --color     the icon's colour (the plugin passes the theme's text colour)

#include <gio/gio.h>
#include <glib-unix.h>

#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <unistd.h>

#include "tray-icon.h"

#ifndef HYPRDRIVE_RELEASE
#define HYPRDRIVE_RELEASE "unknown"
#endif

#define TRAY_KEY "plugin:hyprdrive:general:tray_icon"
#define ITEM_PATH "/StatusNotifierItem"
#define MENU_PATH "/MenuBar"
#define WATCHER "org.kde.StatusNotifierWatcher"

enum { M_ROOT = 0, M_SETTINGS = 1, M_OVERVIEW = 2, M_UPDATES = 3, M_SEP1 = 4, M_ABOUT = 5, M_SEP2 = 6, M_QUIT = 7 };

typedef struct {
    int         id;
    const char* label; // NULL = separator
} MenuItem;

static const MenuItem MENU[] = {
    {M_SETTINGS, "Settings…"},
    {M_OVERVIEW, "Open Overview"},
    {M_UPDATES, "Check for Updates…"},
    {M_SEP1, NULL},
    {M_ABOUT, "About Hyprdrive"},
    {M_SEP2, NULL},
    {M_QUIT, "Quit Tray Icon"},
};

static GMainLoop*       g_loop;
static GDBusConnection* g_bus;
static char*            g_busName;
static char*            g_lib;
static char*            g_settings;
static guint8           g_rgb[3] = {0xff, 0xff, 0xff};
static gboolean         g_hasUpdater;
static int              g_exitCode;

static const char ITEM_XML[] =
    "<node><interface name='org.kde.StatusNotifierItem'>"
    "<property name='Category' type='s' access='read'/>"
    "<property name='Id' type='s' access='read'/>"
    "<property name='Title' type='s' access='read'/>"
    "<property name='Status' type='s' access='read'/>"
    "<property name='WindowId' type='i' access='read'/>"
    "<property name='IconThemePath' type='s' access='read'/>"
    "<property name='IconName' type='s' access='read'/>"
    "<property name='IconPixmap' type='a(iiay)' access='read'/>"
    "<property name='OverlayIconName' type='s' access='read'/>"
    "<property name='OverlayIconPixmap' type='a(iiay)' access='read'/>"
    "<property name='AttentionIconName' type='s' access='read'/>"
    "<property name='AttentionIconPixmap' type='a(iiay)' access='read'/>"
    "<property name='AttentionMovieName' type='s' access='read'/>"
    "<property name='ToolTip' type='(sa(iiay)ss)' access='read'/>"
    "<property name='ItemIsMenu' type='b' access='read'/>"
    "<property name='Menu' type='o' access='read'/>"
    "<method name='ContextMenu'><arg name='x' type='i' direction='in'/><arg name='y' type='i' direction='in'/></method>"
    "<method name='Activate'><arg name='x' type='i' direction='in'/><arg name='y' type='i' direction='in'/></method>"
    "<method name='SecondaryActivate'><arg name='x' type='i' direction='in'/><arg name='y' type='i' direction='in'/></method>"
    "<method name='Scroll'><arg name='delta' type='i' direction='in'/><arg name='orientation' type='s' direction='in'/></method>"
    "<signal name='NewTitle'/><signal name='NewIcon'/><signal name='NewAttentionIcon'/><signal name='NewOverlayIcon'/>"
    "<signal name='NewToolTip'/><signal name='NewStatus'><arg name='status' type='s'/></signal>"
    "</interface></node>";

static const char MENU_XML[] =
    "<node><interface name='com.canonical.dbusmenu'>"
    "<property name='Version' type='u' access='read'/>"
    "<property name='TextDirection' type='s' access='read'/>"
    "<property name='Status' type='s' access='read'/>"
    "<property name='IconThemePath' type='as' access='read'/>"
    "<method name='GetLayout'><arg type='i' name='parentId' direction='in'/><arg type='i' name='recursionDepth' direction='in'/>"
    "<arg type='as' name='propertyNames' direction='in'/><arg type='u' name='revision' direction='out'/>"
    "<arg type='(ia{sv}av)' name='layout' direction='out'/></method>"
    "<method name='GetGroupProperties'><arg type='ai' name='ids' direction='in'/><arg type='as' name='propertyNames' direction='in'/>"
    "<arg type='a(ia{sv})' name='properties' direction='out'/></method>"
    "<method name='GetProperty'><arg type='i' name='id' direction='in'/><arg type='s' name='name' direction='in'/>"
    "<arg type='v' name='value' direction='out'/></method>"
    "<method name='Event'><arg type='i' name='id' direction='in'/><arg type='s' name='eventId' direction='in'/>"
    "<arg type='v' name='data' direction='in'/><arg type='u' name='timestamp' direction='in'/></method>"
    "<method name='EventGroup'><arg type='a(isvu)' name='events' direction='in'/><arg type='ai' name='idErrors' direction='out'/></method>"
    "<method name='AboutToShow'><arg type='i' name='id' direction='in'/><arg type='b' name='needUpdate' direction='out'/></method>"
    "<method name='AboutToShowGroup'><arg type='ai' name='ids' direction='in'/><arg type='ai' name='updatesNeeded' direction='out'/>"
    "<arg type='ai' name='idErrors' direction='out'/></method>"
    "<signal name='ItemsPropertiesUpdated'><arg type='a(ia{sv})' name='updatedProps'/><arg type='a(ia{s})' name='removedProps'/></signal>"
    "<signal name='LayoutUpdated'><arg type='u' name='revision'/><arg type='i' name='parent'/></signal>"
    "<signal name='ItemActivationRequested'><arg type='i' name='id'/><arg type='u' name='timestamp'/></signal>"
    "</interface></node>";

// ---------------------------------------------------------------- commands

static gboolean executable(const char* path) {
    struct stat st;
    return path && stat(path, &st) == 0 && S_ISREG(st.st_mode) && access(path, X_OK) == 0;
}

// Started with stdin on /dev/null (stdin here is the lifeline), reaped by GLib.
// `watch` != NULL: not reaped automatically; the callback gets the status.
static gboolean spawn_argv(const char* const* argv, GChildWatchFunc watch) {
    GError* err   = NULL;
    GPid    pid   = 0;
    int     flags = G_SPAWN_SEARCH_PATH | G_SPAWN_STDIN_FROM_DEV_NULL;
    if (watch)
        flags |= G_SPAWN_DO_NOT_REAP_CHILD;
    if (!g_spawn_async(NULL, (char**)argv, NULL, flags, NULL, NULL, watch ? &pid : NULL, &err)) {
        g_printerr("hyprdrive-tray: could not start %s: %s\n", argv[0], err->message);
        g_error_free(err);
        return FALSE;
    }
    if (watch)
        g_child_watch_add(pid, watch, NULL);
    return TRUE;
}

static void open_settings(void) {
    const char* argv[] = {g_settings, NULL};
    spawn_argv(argv, NULL);
}

static void open_overview(void) {
    // What tapping Super does (OverviewGesture.cpp: "toggle all"), through
    // hyprctl's Lua dispatch: the plugin's dispatchers are Lua functions.
    const char* argv[] = {"hyprctl", "dispatch", "hl.plugin.hyprdrive.overview(\"toggle all\")", NULL};
    spawn_argv(argv, NULL);
}

// `hyprdrive update --terminal` exits 3 when it finds no terminal to run in:
// then the settings, whose Update section has the same choices as buttons.
static void update_done(GPid pid, gint status, gpointer data) {
    (void)data;
    g_spawn_close_pid(pid);
    if (WIFEXITED(status) && WEXITSTATUS(status) == 3)
        open_settings();
}

static void check_updates(void) {
    char*       cli    = g_build_filename(g_lib, "hyprdrive", NULL);
    const char* argv[] = {cli, "update", "--terminal", NULL};
    spawn_argv(argv, update_done);
    g_free(cli);
}

static void notify_fallback(void) {
    const char* argv[] = {"hyprctl", "notify", "1", "6000", "0", "Hyprdrive " HYPRDRIVE_RELEASE, NULL};
    spawn_argv(argv, NULL);
}

static void notify_done(GObject* src, GAsyncResult* res, gpointer data) {
    (void)data;
    GError*   err   = NULL;
    GVariant* reply = g_dbus_connection_call_finish(G_DBUS_CONNECTION(src), res, &err);
    if (reply)
        g_variant_unref(reply);
    else {
        g_error_free(err); // no notification daemon: Hyprland's own notice
        notify_fallback();
    }
}

static void show_about(void) {
    GVariantBuilder actions, hints;
    g_variant_builder_init(&actions, G_VARIANT_TYPE("as"));
    g_variant_builder_init(&hints, G_VARIANT_TYPE("a{sv}"));
    g_dbus_connection_call(g_bus, "org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications", "Notify",
                           g_variant_new("(susssasa{sv}i)", "Hyprdrive", 0u, "", "Hyprdrive " HYPRDRIVE_RELEASE,
                                         "Overview, dock and Mosaic for Hyprland.\nhttps://github.com/dragosol/Hyprdrive", &actions, &hints, 8000),
                           G_VARIANT_TYPE("(u)"), G_DBUS_CALL_FLAGS_NONE, 3000, NULL, notify_done, NULL);
}

// Off for good, through the setting: hdpanel writes it (40-panel.lua, so it
// stays off after a reload and a relogin) and reloads, and the plugin closes
// the lifeline. The icon goes now, not after that round trip, and a notice
// says where to turn it back on (sent and waited for here: the process ends
// right after).
static void quit_tray(void) {
    char*       ctl    = g_build_filename(g_lib, "hdpanel", NULL);
    const char* argv[] = {ctl, "set", TRAY_KEY, "false", NULL};
    spawn_argv(argv, NULL);
    g_free(ctl);
    GVariantBuilder actions, hints;
    g_variant_builder_init(&actions, G_VARIANT_TYPE("as"));
    g_variant_builder_init(&hints, G_VARIANT_TYPE("a{sv}"));
    GVariant* reply = g_dbus_connection_call_sync(
        g_bus, "org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications", "Notify",
        g_variant_new("(susssasa{sv}i)", "Hyprdrive", 0u, "", "Tray icon off", "Turn it back on in Hyprdrive Settings > General > Show tray icon.",
                      &actions, &hints, 8000),
        G_VARIANT_TYPE("(u)"), G_DBUS_CALL_FLAGS_NONE, 1500, NULL, NULL);
    if (reply)
        g_variant_unref(reply);
    else {
        const char* note[] = {"hyprctl", "notify", "1", "8000", "0", "Hyprdrive: tray icon off. Turn it back on in Settings > General > Show tray icon.", NULL};
        spawn_argv(note, NULL);
    }
    g_main_loop_quit(g_loop);
}

static void run_item(int id) {
    switch (id) {
        case M_SETTINGS: open_settings(); break;
        case M_OVERVIEW: open_overview(); break;
        case M_UPDATES:
            if (g_hasUpdater)
                check_updates();
            break;
        case M_ABOUT: show_about(); break;
        case M_QUIT: quit_tray(); break;
        default: break;
    }
}

// ---------------------------------------------------------------- the item

static GVariant* pixmaps(void) {
    GVariantBuilder b;
    g_variant_builder_init(&b, G_VARIANT_TYPE("a(iiay)"));
    for (size_t i = 0; i < G_N_ELEMENTS(hd_tray_masks); i++) {
        const int     n   = hd_tray_masks[i].size;
        const gsize   len = (gsize)n * n * 4;
        guint8*       px  = g_malloc(len);
        for (int k = 0; k < n * n; k++) { // ARGB32, network byte order
            px[k * 4 + 0] = hd_tray_masks[i].alpha[k];
            px[k * 4 + 1] = g_rgb[0];
            px[k * 4 + 2] = g_rgb[1];
            px[k * 4 + 3] = g_rgb[2];
        }
        GVariant* bytes = g_variant_new_from_data(G_VARIANT_TYPE("ay"), px, len, TRUE, g_free, px);
        g_variant_builder_add(&b, "(ii@ay)", n, n, bytes);
    }
    return g_variant_builder_end(&b);
}

static GVariant* empty_pixmaps(void) {
    return g_variant_new_array(G_VARIANT_TYPE("(iiay)"), NULL, 0);
}

static GVariant* item_get(GDBusConnection* c, const char* sender, const char* path, const char* iface, const char* prop, GError** err, gpointer data) {
    (void)c, (void)sender, (void)path, (void)iface, (void)data;
    if (!strcmp(prop, "Category"))
        return g_variant_new_string("ApplicationStatus");
    if (!strcmp(prop, "Id"))
        return g_variant_new_string("hyprdrive");
    if (!strcmp(prop, "Title"))
        return g_variant_new_string("Hyprdrive");
    if (!strcmp(prop, "Status"))
        return g_variant_new_string("Active");
    if (!strcmp(prop, "WindowId"))
        return g_variant_new_int32(0);
    if (!strcmp(prop, "IconPixmap"))
        return pixmaps();
    if (!strcmp(prop, "OverlayIconPixmap") || !strcmp(prop, "AttentionIconPixmap"))
        return empty_pixmaps();
    if (!strcmp(prop, "IconThemePath") || !strcmp(prop, "IconName") || !strcmp(prop, "OverlayIconName") || !strcmp(prop, "AttentionIconName") ||
        !strcmp(prop, "AttentionMovieName"))
        return g_variant_new_string("");
    if (!strcmp(prop, "ToolTip"))
        return g_variant_new("(s@a(iiay)ss)", "", empty_pixmaps(), "Hyprdrive " HYPRDRIVE_RELEASE, "");
    if (!strcmp(prop, "ItemIsMenu"))
        return g_variant_new_boolean(FALSE);
    if (!strcmp(prop, "Menu"))
        return g_variant_new_object_path(MENU_PATH);
    g_set_error(err, G_DBUS_ERROR, G_DBUS_ERROR_UNKNOWN_PROPERTY, "no property %s", prop);
    return NULL;
}

static void item_call(GDBusConnection* c, const char* sender, const char* path, const char* iface, const char* method, GVariant* params,
                      GDBusMethodInvocation* inv, gpointer data) {
    (void)c, (void)sender, (void)path, (void)iface, (void)params, (void)data;
    if (!strcmp(method, "Activate"))
        open_settings();
    // SecondaryActivate (middle click), ContextMenu (hosts without dbusmenu)
    // and Scroll: nothing of their own; the menu is Menu.
    g_dbus_method_invocation_return_value(inv, NULL);
}

// ---------------------------------------------------------------- the menu

static const MenuItem* menu_find(int id) {
    for (size_t i = 0; i < G_N_ELEMENTS(MENU); i++)
        if (MENU[i].id == id)
            return &MENU[i];
    return NULL;
}

static GVariant* menu_props(int id) {
    GVariantBuilder b;
    g_variant_builder_init(&b, G_VARIANT_TYPE("a{sv}"));
    if (id == M_ROOT) {
        g_variant_builder_add(&b, "{sv}", "children-display", g_variant_new_string("submenu"));
        return g_variant_builder_end(&b);
    }
    const MenuItem* it = menu_find(id);
    if (!it->label)
        g_variant_builder_add(&b, "{sv}", "type", g_variant_new_string("separator"));
    else
        g_variant_builder_add(&b, "{sv}", "label", g_variant_new_string(it->label));
    g_variant_builder_add(&b, "{sv}", "enabled", g_variant_new_boolean(TRUE));
    // Check for Updates only where `hyprdrive update` is installed.
    g_variant_builder_add(&b, "{sv}", "visible", g_variant_new_boolean(id != M_UPDATES || g_hasUpdater));
    return g_variant_builder_end(&b);
}

static GVariant* menu_node(int id, int depth) {
    GVariantBuilder kids;
    g_variant_builder_init(&kids, G_VARIANT_TYPE("av"));
    if (id == M_ROOT && depth != 0)
        for (size_t i = 0; i < G_N_ELEMENTS(MENU); i++)
            g_variant_builder_add(&kids, "v", menu_node(MENU[i].id, depth < 0 ? -1 : depth - 1));
    return g_variant_new("(i@a{sv}av)", id, menu_props(id), &kids);
}

static gboolean menu_known(int id) {
    return id == M_ROOT || menu_find(id) != NULL;
}

static void menu_call(GDBusConnection* c, const char* sender, const char* path, const char* iface, const char* method, GVariant* params,
                      GDBusMethodInvocation* inv, gpointer data) {
    (void)c, (void)sender, (void)path, (void)iface, (void)data;
    if (!strcmp(method, "GetLayout")) {
        gint32 parent = 0, depth = -1;
        g_variant_get(params, "(ii@as)", &parent, &depth, NULL);
        if (!menu_known(parent)) {
            g_dbus_method_invocation_return_error(inv, G_DBUS_ERROR, G_DBUS_ERROR_INVALID_ARGS, "no menu item %d", parent);
            return;
        }
        g_dbus_method_invocation_return_value(inv, g_variant_new("(u@(ia{sv}av))", 1u, menu_node(parent, depth)));
    } else if (!strcmp(method, "GetGroupProperties")) {
        GVariantIter*   ids = NULL;
        gint32          id;
        GVariantBuilder b;
        g_variant_get(params, "(ai@as)", &ids, NULL);
        g_variant_builder_init(&b, G_VARIANT_TYPE("a(ia{sv})"));
        while (g_variant_iter_next(ids, "i", &id))
            if (menu_known(id))
                g_variant_builder_add(&b, "(i@a{sv})", id, menu_props(id));
        g_variant_iter_free(ids);
        g_dbus_method_invocation_return_value(inv, g_variant_new("(@a(ia{sv}))", g_variant_builder_end(&b)));
    } else if (!strcmp(method, "GetProperty")) {
        gint32       id;
        const char*  name;
        g_variant_get(params, "(i&s)", &id, &name);
        GVariant* props = menu_known(id) ? menu_props(id) : NULL;
        GVariant* v     = props ? g_variant_lookup_value(props, name, NULL) : NULL;
        if (props)
            g_variant_unref(g_variant_ref_sink(props));
        if (!v) {
            g_dbus_method_invocation_return_error(inv, G_DBUS_ERROR, G_DBUS_ERROR_INVALID_ARGS, "no property %s on %d", name, id);
            return;
        }
        g_dbus_method_invocation_return_value(inv, g_variant_new("(v)", v));
        g_variant_unref(v);
    } else if (!strcmp(method, "Event")) {
        gint32      id;
        const char* ev;
        g_variant_get(params, "(i&s@vu)", &id, &ev, NULL, NULL);
        // Reply first: Quit ends the main loop.
        g_dbus_method_invocation_return_value(inv, NULL);
        if (!strcmp(ev, "clicked"))
            run_item(id);
    } else if (!strcmp(method, "EventGroup")) {
        GVariantIter* evs = NULL;
        gint32        id;
        const char*   ev;
        int           picked = -1;
        g_variant_get(params, "(a(isvu))", &evs);
        while (g_variant_iter_next(evs, "(i&svu)", &id, &ev, NULL, NULL))
            if (!strcmp(ev, "clicked") && picked < 0)
                picked = id;
        g_variant_iter_free(evs);
        g_dbus_method_invocation_return_value(inv, g_variant_new("(@ai)", g_variant_new_array(G_VARIANT_TYPE_INT32, NULL, 0)));
        if (picked >= 0)
            run_item(picked);
    } else if (!strcmp(method, "AboutToShow")) {
        g_dbus_method_invocation_return_value(inv, g_variant_new("(b)", FALSE));
    } else if (!strcmp(method, "AboutToShowGroup")) {
        GVariant* none = g_variant_new_array(G_VARIANT_TYPE_INT32, NULL, 0);
        g_dbus_method_invocation_return_value(inv, g_variant_new("(@ai@ai)", none, g_variant_new_array(G_VARIANT_TYPE_INT32, NULL, 0)));
    } else
        g_dbus_method_invocation_return_error(inv, G_DBUS_ERROR, G_DBUS_ERROR_UNKNOWN_METHOD, "no method %s", method);
}

static GVariant* menu_get(GDBusConnection* c, const char* sender, const char* path, const char* iface, const char* prop, GError** err, gpointer data) {
    (void)c, (void)sender, (void)path, (void)iface, (void)data;
    if (!strcmp(prop, "Version"))
        return g_variant_new_uint32(3);
    if (!strcmp(prop, "TextDirection"))
        return g_variant_new_string("ltr");
    if (!strcmp(prop, "Status"))
        return g_variant_new_string("normal");
    if (!strcmp(prop, "IconThemePath"))
        return g_variant_new_strv(NULL, 0);
    g_set_error(err, G_DBUS_ERROR, G_DBUS_ERROR_UNKNOWN_PROPERTY, "no property %s", prop);
    return NULL;
}

// ---------------------------------------------------------------- the watcher

static void registered(GObject* src, GAsyncResult* res, gpointer data) {
    (void)data;
    GError*   err   = NULL;
    GVariant* reply = g_dbus_connection_call_finish(G_DBUS_CONNECTION(src), res, &err);
    if (reply)
        g_variant_unref(reply);
    else {
        g_printerr("hyprdrive-tray: the tray did not take the icon: %s\n", err->message);
        g_error_free(err);
    }
}

// Told once both hold: the name is ours (a watcher checks it has an owner) and
// a watcher is there. Again for every new watcher.
static gboolean g_ownName, g_haveWatcher;

static void register_item(void) {
    if (!g_ownName || !g_haveWatcher)
        return;
    g_dbus_connection_call(g_bus, WATCHER, "/StatusNotifierWatcher", WATCHER, "RegisterStatusNotifierItem", g_variant_new("(s)", g_busName), NULL,
                           G_DBUS_CALL_FLAGS_NONE, 5000, NULL, registered, NULL);
}

static void watcher_appeared(GDBusConnection* c, const char* name, const char* owner, gpointer data) {
    (void)c, (void)name, (void)owner, (void)data;
    g_haveWatcher = TRUE;
    register_item();
}

static void watcher_vanished(GDBusConnection* c, const char* name, gpointer data) {
    (void)c, (void)name, (void)data; // the bar restarts: register with the next one
    g_haveWatcher = FALSE;
}

static void name_acquired(GDBusConnection* c, const char* name, gpointer data) {
    (void)c, (void)name, (void)data;
    g_ownName = TRUE;
    register_item();
}

static void name_lost(GDBusConnection* c, const char* name, gpointer data) {
    (void)c, (void)data;
    g_printerr("hyprdrive-tray: lost the bus name %s\n", name);
    g_exitCode = 1;
    g_main_loop_quit(g_loop);
}

// ---------------------------------------------------------------- lifetime

static gboolean lifeline_event(gint fd, GIOCondition cond, gpointer data) {
    (void)data;
    if (cond & G_IO_IN) {
        char    buf[64];
        ssize_t n = read(fd, buf, sizeof buf);
        if (n > 0)
            return G_SOURCE_CONTINUE; // nobody writes; ignore it if someone does
        if (n < 0 && (errno == EINTR || errno == EAGAIN))
            return G_SOURCE_CONTINUE;
    }
    g_main_loop_quit(g_loop); // EOF / HUP: the plugin or the compositor is gone
    return G_SOURCE_REMOVE;
}

static gboolean on_signal(gpointer data) {
    (void)data;
    g_main_loop_quit(g_loop);
    return G_SOURCE_REMOVE;
}

static void bus_closed(GDBusConnection* c, gboolean remote, GError* err, gpointer data) {
    (void)c, (void)remote, (void)err, (void)data;
    g_main_loop_quit(g_loop);
}

// $XDG_RUNTIME_DIR/hyprdrive/tray.lock, held for the whole run. -1: no runtime
// dir, or a directory there this user does not own (refused, not followed).
static int take_lock(int waitMs) {
    const char* rt = g_getenv("XDG_RUNTIME_DIR");
    if (!rt || rt[0] != '/') {
        g_printerr("hyprdrive-tray: no XDG_RUNTIME_DIR, so no single-instance lock: not starting\n");
        return -1;
    }
    char* dir = g_build_filename(rt, "hyprdrive", NULL);
    if (mkdir(dir, 0700) != 0 && errno != EEXIST) {
        g_printerr("hyprdrive-tray: cannot make %s: %s\n", dir, g_strerror(errno));
        g_free(dir);
        return -1;
    }
    int dfd = open(dir, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    struct stat st;
    if (dfd < 0 || fstat(dfd, &st) != 0 || st.st_uid != getuid() || (st.st_mode & 022)) {
        g_printerr("hyprdrive-tray: %s is not a private directory of this user: not starting\n", dir);
        if (dfd >= 0)
            close(dfd);
        g_free(dir);
        return -1;
    }
    g_free(dir);
    int fd = openat(dfd, "tray.lock", O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0600);
    close(dfd);
    if (fd < 0) {
        g_printerr("hyprdrive-tray: cannot open the lock: %s\n", g_strerror(errno));
        return -1;
    }
    for (int waited = 0;; waited += 100) {
        if (flock(fd, LOCK_EX | LOCK_NB) == 0)
            return fd;
        if (errno != EWOULDBLOCK && errno != EINTR) {
            g_printerr("hyprdrive-tray: flock: %s\n", g_strerror(errno));
            close(fd);
            return -1;
        }
        if (waited >= waitMs) {
            close(fd);
            return -2;
        }
        g_usleep(100 * 1000);
    }
}

static gboolean parse_color(const char* s) {
    if (!s)
        return FALSE;
    if (s[0] == '#')
        s++;
    if (strlen(s) != 6 && strlen(s) != 8)
        return FALSE;
    for (const char* p = s; *p; p++)
        if (!g_ascii_isxdigit(*p))
            return FALSE;
    // #rrggbb or #aarrggbb (Qt's order, as hyprctl hyprdrive-theme prints it)
    const char* rgb = strlen(s) == 8 ? s + 2 : s;
    for (int i = 0; i < 3; i++)
        g_rgb[i] = (guint8)(g_ascii_xdigit_value(rgb[i * 2]) * 16 + g_ascii_xdigit_value(rgb[i * 2 + 1]));
    return TRUE;
}

static char* self_dir(void) {
    char*  exe = g_file_read_link("/proc/self/exe", NULL);
    char*  dir = exe ? g_path_get_dirname(exe) : g_strdup(".");
    g_free(exe);
    return dir;
}

int main(int argc, char** argv) {
    gboolean lifeline = FALSE, version = FALSE;
    char *   color = NULL, *lib = NULL, *settings = NULL;
    int      waitMs = 3000;
    GOptionEntry entries[] = {
        {"lifeline", 0, 0, G_OPTION_ARG_NONE, &lifeline, "exit when stdin reaches EOF (the plugin's pipe)", NULL},
        {"color", 0, 0, G_OPTION_ARG_STRING, &color, "icon colour, #rrggbb", "COLOR"},
        {"lib", 0, 0, G_OPTION_ARG_FILENAME, &lib, "directory of hdpanel and hyprdrive", "DIR"},
        {"settings", 0, 0, G_OPTION_ARG_FILENAME, &settings, "the settings launcher", "PATH"},
        {"wait-lock", 0, 0, G_OPTION_ARG_INT, &waitMs, "wait this long for another copy to exit (ms)", "MS"},
        {"version", 0, 0, G_OPTION_ARG_NONE, &version, "print the version", NULL},
        {NULL, 0, 0, 0, NULL, NULL, NULL},
    };
    GError*         err = NULL;
    GOptionContext* ctx = g_option_context_new("-- Hyprdrive's tray icon");
    g_option_context_add_main_entries(ctx, entries, NULL);
    if (!g_option_context_parse(ctx, &argc, &argv, &err)) {
        g_printerr("hyprdrive-tray: %s\n", err->message);
        return 2;
    }
    g_option_context_free(ctx);
    if (version) {
        printf("hyprdrive-tray %s\n", HYPRDRIVE_RELEASE);
        return 0;
    }
    if (color && !parse_color(color))
        g_printerr("hyprdrive-tray: ignoring --color %s (want #rrggbb)\n", color);
    signal(SIGPIPE, SIG_IGN);

    g_lib = lib ? lib : self_dir();
    char* lhd = g_build_filename(g_lib, "hyprdrive", NULL);
    g_hasUpdater = executable(lhd);
    g_free(lhd);
    if (settings)
        g_settings = settings;
    else {
        char* p = g_build_filename(g_lib, "..", "..", "bin", "hyprdrive-settings", NULL);
        g_settings = executable(p) ? p : (g_free(p), g_strdup("hyprdrive-settings"));
    }

    const int lock = take_lock(waitMs < 0 ? 0 : waitMs);
    if (lock == -2) {
        g_printerr("hyprdrive-tray: another copy is running\n");
        return 0;
    }
    if (lock < 0)
        return 1;

    g_bus = g_bus_get_sync(G_BUS_TYPE_SESSION, NULL, &err);
    if (!g_bus) {
        g_printerr("hyprdrive-tray: no session bus: %s\n", err->message);
        return 1;
    }
    g_dbus_connection_set_exit_on_close(g_bus, FALSE);
    g_loop = g_main_loop_new(NULL, FALSE);
    g_signal_connect(g_bus, "closed", G_CALLBACK(bus_closed), NULL);
    g_unix_signal_add(SIGTERM, on_signal, NULL);
    g_unix_signal_add(SIGINT, on_signal, NULL);
    g_unix_signal_add(SIGHUP, on_signal, NULL);
    if (lifeline)
        g_unix_fd_add(STDIN_FILENO, G_IO_IN | G_IO_HUP | G_IO_ERR, lifeline_event, NULL);

    GDBusNodeInfo*                  itemInfo = g_dbus_node_info_new_for_xml(ITEM_XML, NULL);
    GDBusNodeInfo*                  menuInfo = g_dbus_node_info_new_for_xml(MENU_XML, NULL);
    static const GDBusInterfaceVTable ITEM_VT  = {item_call, item_get, NULL, {0}};
    static const GDBusInterfaceVTable MENU_VT  = {menu_call, menu_get, NULL, {0}};
    if (!g_dbus_connection_register_object(g_bus, ITEM_PATH, itemInfo->interfaces[0], &ITEM_VT, NULL, NULL, &err) ||
        !g_dbus_connection_register_object(g_bus, MENU_PATH, menuInfo->interfaces[0], &MENU_VT, NULL, NULL, &err)) {
        g_printerr("hyprdrive-tray: %s\n", err->message);
        return 1;
    }
    // The name the spec asks for; the watcher is told it once we own it.
    g_busName = g_strdup_printf("org.kde.StatusNotifierItem-%d-1", (int)getpid());
    g_bus_own_name_on_connection(g_bus, g_busName, G_BUS_NAME_OWNER_FLAGS_DO_NOT_QUEUE, name_acquired, name_lost, NULL, NULL);
    g_bus_watch_name_on_connection(g_bus, WATCHER, G_BUS_NAME_WATCHER_FLAGS_NONE, watcher_appeared, watcher_vanished, NULL, NULL);

    g_main_loop_run(g_loop);

    g_dbus_connection_flush_sync(g_bus, NULL, NULL);
    close(lock);
    return g_exitCode;
}
