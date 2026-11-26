#!/usr/bin/env python3
"""ui/tray/hyprdrive-tray, with no compositor: a private session bus
(dbus-run-session with a config of our own: no service directories, so nothing
on it can activate a real service), a stub StatusNotifierWatcher and
notification daemon (tests/tray/stub_watcher.c) and stub commands that record
their argv. WAYLAND_DISPLAY and DISPLAY are unset and HYPRLAND_INSTANCE_SIGNATURE
points nowhere: nothing here can reach a live session.

  - it registers with the watcher under org.kde.StatusNotifierItem-<pid>-1,
    and again when the watcher is replaced (a bar restarting);
  - its properties: tooltip "Hyprdrive <version>", the menu at /MenuBar, the
    icon as ARGB32 pixmaps in the colour it was given;
  - the menu: the five rows in order, with separators; each click runs its
    fixed argv (Activate and Settings... the launcher, Open Overview the Lua
    dispatch, Check for Updates `hyprdrive update --terminal` and the settings
    when that finds no terminal, About a notification with the version --
    Hyprland's notice when no notification daemon answers, Quit `hdpanel set
    ... false`, a notice saying where to turn it back on, and exits);
  - an unknown menu id, a separator, a non-click event: nothing runs;
  - ONE INSTANCE: the lock is $XDG_RUNTIME_DIR/hyprdrive/tray.lock (0600 in a
    0700 dir); a second copy waits, then leaves without registering; a second
    copy started while the first exits takes over (a plugin reload);
  - no XDG_RUNTIME_DIR, or a lock directory that is not private: it refuses;
  - its lifeline: EOF on stdin ends it, and with it its bus name;
  - its bus going away ends it.

    tests/tray_helper_test.py HELPER     (make check passes .build/hyprdrive-tray)
"""
import os
import pathlib
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
failed = checks = 0

BUS_CONF = """<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>session</type>
  <listen>unix:dir=%s</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
"""


def expect(ok, what):
    global failed, checks
    checks += 1
    if not ok:
        failed += 1
        print("FAIL", what)
    return ok


def wait_for(pred, timeout=5.0, step=0.05):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        v = pred()
        if v:
            return v
        time.sleep(step)
    return pred()


def call(dest, path, method, *params, address=None):
    bus = ["--address", address] if address else ["--session"]
    r = subprocess.run(["gdbus", "call", *bus, "--dest", dest, "--object-path", path, "--method", method, "--", *params],
                       capture_output=True, text=True, timeout=10)
    return r.returncode, r.stdout + r.stderr


def name_has_owner(name):
    code, out = call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus.NameHasOwner", name)
    return code == 0 and "true" in out


def lines(path):
    try:
        return pathlib.Path(path).read_text().splitlines()
    except OSError:
        return []


def scrubbed_env(**extra):
    env = {k: v for k, v in os.environ.items() if k not in ("WAYLAND_DISPLAY", "DISPLAY", "DBUS_SESSION_BUS_ADDRESS")}
    env["HYPRLAND_INSTANCE_SIGNATURE"] = "__none__"
    env.update(extra)
    return env


def outer():
    if len(sys.argv) < 2:
        print("usage: tray_helper_test.py HELPER", file=sys.stderr)
        return 2
    for tool in ("dbus-run-session", "gdbus", "cc", "pkg-config"):
        if not shutil.which(tool):
            print("tray_helper_test: SKIP -- %s is not installed" % tool)
            return 0
    helper = str(pathlib.Path(sys.argv[1]).resolve())
    conf_dir = tempfile.mkdtemp(prefix="hd-tray-bus-")
    try:
        conf = pathlib.Path(conf_dir) / "bus.conf"
        conf.write_text(BUS_CONF % conf_dir)
        r = subprocess.run(["dbus-run-session", "--config-file=%s" % conf, "--", sys.executable, __file__, helper],
                           env=scrubbed_env(HD_TRAY_TEST_INNER="1", HD_TRAY_BUS_CONF=str(conf)), timeout=180)
        return r.returncode
    finally:
        shutil.rmtree(conf_dir, ignore_errors=True)


STUB = """#!/bin/sh
printf '%%s' "$(basename "$0")" >> "%(log)s"
for a in "$@"; do printf '\\t%%s' "$a" >> "%(log)s"; done
printf '\\n' >> "%(log)s"
%(tail)s
"""


def inner():
    helper = sys.argv[1]
    version = re.search(r'"version":\s*"([^"]+)"', (ROOT / "manifest.json").read_text()).group(1)
    work = pathlib.Path(tempfile.mkdtemp(prefix="hd-tray-test-"))
    try:
        return run(helper, version, work)
    finally:
        shutil.rmtree(work, ignore_errors=True)


def run(helper, version, work):
    stub = work / "stub_watcher"
    flags = subprocess.run(["pkg-config", "--cflags", "--libs", "gio-2.0", "gio-unix-2.0"],
                           capture_output=True, text=True, check=True).stdout.split()
    subprocess.run(["cc", "-O1", "-o", str(stub), str(ROOT / "tests/tray/stub_watcher.c"), *flags], check=True)

    runtime = work / "runtime"
    runtime.mkdir(mode=0o700)
    bindir, libdir = work / "bin", work / "lib"
    bindir.mkdir()
    libdir.mkdir()
    cmdlog = work / "commands.log"
    for d, name, tail in ((bindir, "hyprctl", ""), (bindir, "hyprdrive-settings", ""),
                          (libdir, "hdpanel", ""), (libdir, "hyprdrive", "exit 3")):
        p = d / name
        p.write_text(STUB % {"log": cmdlog, "tail": tail})
        p.chmod(0o755)
    env = dict(os.environ, XDG_RUNTIME_DIR=str(runtime), PATH="%s:%s" % (bindir, os.environ.get("PATH", "")))
    args = [helper, "--lifeline", "--color", "#112233", "--lib", str(libdir), "--settings", str(bindir / "hyprdrive-settings")]

    def commands():
        return [l.split("\t") for l in lines(cmdlog)]

    wlog = work / "watcher.log"
    nlog = work / "notify.log"
    w = subprocess.Popen([str(stub), str(wlog)])
    expect(wait_for(lambda: any(l.startswith("READY") for l in lines(wlog))), "the stub watcher owns its name")

    def registrations():
        return [l.split()[1] for l in lines(wlog) if not l.startswith("READY")]

    procs = []

    def start(extra=(), environ=None):
        p = subprocess.Popen(args + list(extra), stdin=subprocess.PIPE, stderr=subprocess.PIPE, env=environ or env)
        procs.append(p)
        return p

    def click(name, i, event="clicked"):
        return call(name, "/MenuBar", "com.canonical.dbusmenu.Event", str(i), event, "<''>", "0")[0]

    notifier = None
    try:
        # --- registration -----------------------------------------------------
        a = start()
        name = "org.kde.StatusNotifierItem-%d-1" % a.pid
        expect(wait_for(lambda: name in registrations()), "registers with the watcher as %s" % name)
        expect(name_has_owner(name), "owns %s" % name)
        lock = runtime / "hyprdrive" / "tray.lock"
        expect(lock.exists() and (lock.stat().st_mode & 0o777) == 0o600, "the lock is $XDG_RUNTIME_DIR/hyprdrive/tray.lock, 0600")
        expect(((runtime / "hyprdrive").stat().st_mode & 0o777) == 0o700, "its directory is 0700")

        # --- properties -------------------------------------------------------
        def prop(p, iface="org.kde.StatusNotifierItem", path="/StatusNotifierItem"):
            return call(name, path, "org.freedesktop.DBus.Properties.Get", iface, p)[1]
        expect("Hyprdrive %s" % version in prop("ToolTip"), "tooltip says Hyprdrive %s" % version)
        expect("'/MenuBar'" in prop("Menu"), "Menu is /MenuBar")
        expect("false" in prop("ItemIsMenu"), "ItemIsMenu false: left click is Activate")
        expect("'Hyprdrive'" in prop("Title") and "'hyprdrive'" in prop("Id"), "Title Hyprdrive, Id hyprdrive")
        expect("'Active'" in prop("Status") and "'ApplicationStatus'" in prop("Category"), "Status Active, Category ApplicationStatus")
        pix = prop("IconPixmap")
        sizes = re.findall(r"\((\d+), (\d+), \[", pix)
        expect([s[0] for s in sizes] == ["16", "22", "24", "32", "48", "64"] and all(x == y for x, y in sizes),
               "IconPixmap has square 16..64 pixmaps (got %s)" % sizes)
        # Every pixel is A,0x11,0x22,0x33 (ARGB32, network order): the given colour.
        first = re.search(r"\[byte ([^\]]*)\]", pix)
        px = first.group(1).replace(" ", "").split(",") if first else []
        expect(len(px) == 16 * 16 * 4 and all(px[i + 1:i + 4] == ["0x11", "0x22", "0x33"] for i in range(0, len(px), 4)),
               "the 16px pixmap is the mask in #112233")
        expect(any(b != "0x00" for b in px[0::4]), "the mask is not empty")
        expect("uint32 3" in prop("Version", "com.canonical.dbusmenu", "/MenuBar"), "dbusmenu Version 3")

        # --- the menu ---------------------------------------------------------
        code, layout = call(name, "/MenuBar", "com.canonical.dbusmenu.GetLayout", "0", "-1", "@as []")
        labels = re.findall(r"'label': <'([^']*)'>", layout)
        expect(code == 0 and labels == ["Settings…", "Open Overview", "Check for Updates…", "About Hyprdrive", "Quit Tray Icon"],
               "menu rows in order (got %s)" % labels)
        expect(layout.count("'type': <'separator'>") == 2, "two separators")
        code, _ = call(name, "/MenuBar", "com.canonical.dbusmenu.GetLayout", "42", "-1", "@as []")
        expect(code != 0, "GetLayout of an unknown id is an error")
        code, out = call(name, "/MenuBar", "com.canonical.dbusmenu.GetGroupProperties", "[1, 7, 99]", "@as []")
        expect(code == 0 and "Settings…" in out and "Quit Tray Icon" in out and "99" not in out, "GetGroupProperties: known ids only")

        call(name, "/StatusNotifierItem", "org.kde.StatusNotifierItem.Activate", "0", "0")
        expect(wait_for(lambda: ["hyprdrive-settings"] in commands()), "Activate (left click) starts the settings launcher")
        n = len(commands())
        click(name, 1)
        expect(wait_for(lambda: commands()[n:] == [["hyprdrive-settings"]]), "Settings… starts the settings launcher")
        n = len(commands())
        click(name, 2)
        expect(wait_for(lambda: commands()[n:] == [["hyprctl", "dispatch", 'hl.plugin.hyprdrive.overview("toggle all")']]),
               "Open Overview dispatches overview(\"toggle all\"), what tapping Super does")
        n = len(commands())
        click(name, 3)
        expect(wait_for(lambda: ["hyprdrive", "update", "--terminal"] in commands()[n:]), "Check for Updates runs `hyprdrive update --terminal`")
        expect(wait_for(lambda: ["hyprdrive-settings"] in commands()[n:]), "...and with no terminal (exit 3) opens the settings")
        n = len(commands())
        click(name, 5)
        expect(wait_for(lambda: ["hyprctl", "notify", "1", "6000", "0", "Hyprdrive %s" % version] in commands()[n:]),
               "About with no notification daemon: Hyprland's notice, with the version")
        notifier = subprocess.Popen([str(stub), str(nlog), "notify"])
        expect(wait_for(lambda: any(l.startswith("READY") for l in lines(nlog))), "the stub notification daemon owns its name")
        n = len(commands())
        click(name, 5)
        expect(wait_for(lambda: "NOTIFY Hyprdrive\tHyprdrive %s" % version in lines(nlog)), "About: a notification, \"Hyprdrive %s\"" % version)
        n = len(commands())
        for bogus in ("99", "-1", "0", "4", "6"):
            click(name, bogus)
        click(name, 7, "hovered")
        call(name, "/StatusNotifierItem", "org.kde.StatusNotifierItem.SecondaryActivate", "0", "0")
        call(name, "/StatusNotifierItem", "org.kde.StatusNotifierItem.Scroll", "1", "vertical")
        time.sleep(0.4)
        expect(commands()[n:] == [] and a.poll() is None, "unknown ids, separators, non-click events, middle click, scroll: nothing runs")

        # --- one instance -----------------------------------------------------
        b = start(["--wait-lock", "300"])
        expect(wait_for(lambda: b.poll() is not None, 3) and b.returncode == 0, "a second copy leaves (exit 0) while the first runs")
        expect(b"another copy is running" in b.stderr.read(), "...and says why")
        expect("org.kde.StatusNotifierItem-%d-1" % b.pid not in registrations(), "...without registering an item")

        # --- the watcher comes back (a bar restart) ---------------------------
        before = registrations().count(name)
        w.send_signal(signal.SIGTERM)
        w.wait(5)
        w = subprocess.Popen([str(stub), str(wlog)])
        expect(wait_for(lambda: registrations().count(name) > before), "registers again with a new watcher")
        expect(a.poll() is None, "...and kept running while there was none")

        # --- hand-over: a new copy while the old one exits (plugin reload) ----
        c = start(["--wait-lock", "4000"])
        time.sleep(0.3)
        expect(c.poll() is None, "the new copy waits for the lock")
        a.stdin.close()
        expect(wait_for(lambda: a.poll() is not None, 2), "EOF on the lifeline ends the helper")
        expect(wait_for(lambda: not name_has_owner(name), 2), "...and its bus name goes with it")
        cname = "org.kde.StatusNotifierItem-%d-1" % c.pid
        expect(wait_for(lambda: cname in registrations(), 5), "the waiting copy takes over and registers")

        # --- Quit Tray Icon ---------------------------------------------------
        n = len(commands())
        click(cname, 7)
        expect(wait_for(lambda: c.poll() is not None, 3) and c.returncode == 0, "Quit Tray Icon exits")
        expect(wait_for(lambda: ["hdpanel", "set", "plugin:hyprdrive:general:tray_icon", "false"] in commands()[n:]),
               "...after `hdpanel set plugin:hyprdrive:general:tray_icon false` (off until turned back on)")
        expect(not name_has_owner(cname), "...and the icon is gone")
        expect("NOTIFY Hyprdrive\tTray icon off" in lines(nlog), "...with a notice saying where to turn it back on")

        # --- no runtime dir; a lock directory that is not private -------------
        d = start(environ={k: v for k, v in env.items() if k != "XDG_RUNTIME_DIR"})
        expect(wait_for(lambda: d.poll() is not None, 3) and d.returncode == 1, "no XDG_RUNTIME_DIR: refuses to start (no /tmp lock)")
        expect("org.kde.StatusNotifierItem-%d-1" % d.pid not in registrations(), "...and registers nothing")
        bad = work / "runtime-bad"
        bad.mkdir(mode=0o700)
        (bad / "hyprdrive").mkdir()
        (bad / "hyprdrive").chmod(0o777)
        e = start(environ=dict(env, XDG_RUNTIME_DIR=str(bad)))
        expect(wait_for(lambda: e.poll() is not None, 3) and e.returncode == 1, "a world-writable lock directory is refused")
        (bad / "hyprdrive").rmdir()
        os.symlink(str(work), str(bad / "hyprdrive"))
        f = start(environ=dict(env, XDG_RUNTIME_DIR=str(bad)))
        expect(wait_for(lambda: f.poll() is not None, 3) and f.returncode == 1, "a symlinked lock directory is refused")

        # --- the bus goes away ------------------------------------------------
        if shutil.which("dbus-daemon"):
            bus = subprocess.Popen(["dbus-daemon", "--config-file=%s" % os.environ["HD_TRAY_BUS_CONF"], "--nofork", "--print-address=1"],
                                   stdout=subprocess.PIPE, text=True)
            addr = bus.stdout.readline().strip()
            rt2 = work / "runtime2"
            rt2.mkdir(mode=0o700)
            g = start(environ=dict(env, DBUS_SESSION_BUS_ADDRESS=addr, XDG_RUNTIME_DIR=str(rt2)))
            gname = "org.kde.StatusNotifierItem-%d-1" % g.pid
            expect(wait_for(lambda: "true" in call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus.NameHasOwner",
                                                   gname, address=addr)[1]), "runs on another bus")
            bus.terminate()
            bus.wait(5)
            expect(wait_for(lambda: g.poll() is not None, 3), "its bus going away ends it")
        else:
            print("tray_helper_test: (dbus-daemon not installed: the bus-closed case is skipped)")
    finally:
        for p in procs:
            if p.poll() is None:
                p.kill()
                p.wait()
        for s in (w, notifier):
            if s and s.poll() is None:
                s.terminate()
                s.wait(5)

    if failed:
        print("tray_helper_test: %d of %d checks FAILED" % (failed, checks))
        return 1
    print("tray_helper_test: OK -- %d checks" % checks)
    return 0


if __name__ == "__main__":
    sys.exit(inner() if os.environ.get("HD_TRAY_TEST_INNER") == "1" else outer())
