// Stand-ins for tests/tray_helper_test.py, on its private session bus:
//
//   stub_watcher LOG          org.kde.StatusNotifierWatcher: one line per
//                             RegisterStatusNotifierItem, "<sender> <service>"
//   stub_watcher LOG notify   org.freedesktop.Notifications: one line per
//                             Notify, "NOTIFY <app>\t<summary>"
//
// "READY <name>" is written once the name is owned.
#include <gio/gio.h>
#include <glib-unix.h>
#include <signal.h>
#include <stdio.h>

static const char XML[] =
    "<node><interface name='org.kde.StatusNotifierWatcher'>"
    "<method name='RegisterStatusNotifierItem'><arg name='service' type='s' direction='in'/></method>"
    "<method name='RegisterStatusNotifierHost'><arg name='service' type='s' direction='in'/></method>"
    "<property name='RegisteredStatusNotifierItems' type='as' access='read'/>"
    "<property name='IsStatusNotifierHostRegistered' type='b' access='read'/>"
    "<property name='ProtocolVersion' type='i' access='read'/>"
    "<signal name='StatusNotifierItemRegistered'><arg type='s'/></signal>"
    "</interface></node>";

static const char NOTIFY_XML[] =
    "<node><interface name='org.freedesktop.Notifications'>"
    "<method name='Notify'><arg type='s' direction='in'/><arg type='u' direction='in'/><arg type='s' direction='in'/>"
    "<arg type='s' direction='in'/><arg type='s' direction='in'/><arg type='as' direction='in'/><arg type='a{sv}' direction='in'/>"
    "<arg type='i' direction='in'/><arg type='u' direction='out'/></method>"
    "</interface></node>";

static const char* g_logPath;
static GMainLoop*  g_loop;

static void call(GDBusConnection* c, const char* sender, const char* path, const char* iface, const char* method, GVariant* params,
                 GDBusMethodInvocation* inv, gpointer data) {
    (void)c, (void)path, (void)iface, (void)data;
    if (g_str_equal(method, "Notify")) {
        const char *app, *summary;
        g_variant_get(params, "(&su&s&s&s@as@a{sv}i)", &app, NULL, NULL, &summary, NULL, NULL, NULL, NULL);
        FILE* f = fopen(g_logPath, "a");
        if (f) {
            fprintf(f, "NOTIFY %s\t%s\n", app, summary);
            fclose(f);
        }
        g_dbus_method_invocation_return_value(inv, g_variant_new("(u)", 1u));
        return;
    }
    if (g_str_equal(method, "RegisterStatusNotifierItem")) {
        const char* svc;
        g_variant_get(params, "(&s)", &svc);
        FILE* f = fopen(g_logPath, "a");
        if (f) {
            fprintf(f, "%s %s\n", sender, svc);
            fclose(f);
        }
    }
    g_dbus_method_invocation_return_value(inv, NULL);
}

static GVariant* get(GDBusConnection* c, const char* sender, const char* path, const char* iface, const char* prop, GError** err, gpointer data) {
    (void)c, (void)sender, (void)path, (void)iface, (void)err, (void)data;
    if (g_str_equal(prop, "RegisteredStatusNotifierItems"))
        return g_variant_new_strv(NULL, 0);
    if (g_str_equal(prop, "IsStatusNotifierHostRegistered"))
        return g_variant_new_boolean(TRUE);
    return g_variant_new_int32(0);
}

static void acquired(GDBusConnection* c, const char* name, gpointer data) {
    (void)c, (void)data;
    FILE* f = fopen(g_logPath, "a");
    if (f) {
        fprintf(f, "READY %s\n", name);
        fclose(f);
    }
}

static gboolean quit(gpointer data) {
    (void)data;
    g_main_loop_quit(g_loop);
    return G_SOURCE_REMOVE;
}

int main(int argc, char** argv) {
    if (argc != 2 && argc != 3)
        return 2;
    const gboolean notify = argc == 3 && g_str_equal(argv[2], "notify");
    g_logPath            = argv[1];
    GError*          err = NULL;
    GDBusConnection* bus = g_bus_get_sync(G_BUS_TYPE_SESSION, NULL, &err);
    if (!bus)
        return 1;
    GDBusNodeInfo*                    info = g_dbus_node_info_new_for_xml(notify ? NOTIFY_XML : XML, NULL);
    static const GDBusInterfaceVTable VT   = {call, get, NULL, {0}};
    g_dbus_connection_register_object(bus, notify ? "/org/freedesktop/Notifications" : "/StatusNotifierWatcher", info->interfaces[0], &VT, NULL,
                                      NULL, NULL);
    g_loop = g_main_loop_new(NULL, FALSE);
    g_unix_signal_add(SIGTERM, quit, NULL);
    g_bus_own_name_on_connection(bus, notify ? "org.freedesktop.Notifications" : "org.kde.StatusNotifierWatcher", G_BUS_NAME_OWNER_FLAGS_DO_NOT_QUEUE, acquired, NULL, NULL, NULL);
    g_main_loop_run(g_loop);
    return 0;
}
