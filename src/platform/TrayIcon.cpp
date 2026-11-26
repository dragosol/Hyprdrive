// See TrayIcon.hpp.
#include "TrayIcon.hpp"

#include "Config.hpp"
#include "Integration.hpp"
#include "globals.hpp"

#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/debug/log/Logger.hpp>
#include <hyprland/src/event/EventBus.hpp>

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <dlfcn.h>
#include <fcntl.h>
#include <format>
#include <signal.h>
#include <spawn.h>
#include <string>
#include <sys/stat.h>
#include <unistd.h>

extern char** environ;

namespace Hyprdrive::TrayIcon {
    namespace {
        constexpr const char* KEY = "plugin:hyprdrive:general:tray_icon";

        CHyprSignalListener g_reloaded;
        wl_event_source*    g_firstLook = nullptr;
        int                 g_lifeline  = -1; // write end; the helper runs while it is open
        pid_t               g_pid       = -1;
        std::string         g_color;          // the colour it was started with

        bool executable(const std::string& path) {
            struct stat st {};
            return stat(path.c_str(), &st) == 0 && S_ISREG(st.st_mode) && access(path.c_str(), X_OK) == 0;
        }

        // Beside this .so ($PREFIX/lib/hyprdrive/), where make install puts it.
        std::string helperPath() {
            Dl_info info{};
            if (dladdr(reinterpret_cast<void*>(&helperPath), &info) != 0 && info.dli_fname) {
                std::string so  = info.dli_fname;
                const auto  CUT = so.rfind('/');
                if (CUT != std::string::npos) {
                    const std::string CAND = so.substr(0, CUT) + "/hyprdrive-tray";
                    if (executable(CAND))
                        return CAND;
                }
            }
            return {};
        }

        std::string colorArg() {
            const auto FG   = Config::themeForeground();
            const auto BYTE = [](double v) { return sc<int>(std::lround(std::clamp(v, 0.0, 1.0) * 255.0)); };
            return std::format("#{:02x}{:02x}{:02x}", BYTE(FG.r), BYTE(FG.g), BYTE(FG.b));
        }

        bool wanted() {
            if (const char* E = std::getenv("HYPRDRIVE_TRAY"); E && std::strcmp(E, "0") == 0)
                return false;
            static auto& ON = Config::valueRef<Hyprlang::INT>(KEY);
            return *ON != 0 && !Integration::omarchy();
        }

        void stop() {
            if (g_lifeline < 0)
                return;
            close(g_lifeline); // EOF on its stdin: it unregisters and exits
            g_lifeline = -1;
            Log::logger->log(Log::INFO, Log::logFnName(), "[hyprdrive] tray: stopped the tray icon (pid {})", g_pid);
            g_pid = -1;
        }

        void start(const std::string& color) {
            const std::string HELPER = helperPath();
            if (HELPER.empty()) {
                Log::logger->log(Log::WARN, "[hyprdrive] tray: hyprdrive-tray is not installed beside the plugin (make install puts it there)");
                return;
            }
            int fds[2];
            if (pipe2(fds, O_CLOEXEC) != 0) {
                Log::logger->log(Log::ERR, Log::logFnName(), "[hyprdrive] tray: pipe2: {}", std::strerror(errno));
                return;
            }
            // Keep the read end off fds 0-2 so the dup2 below always makes a
            // new, inheritable fd 0 (dup2 onto itself would keep CLOEXEC).
            if (fds[0] <= 2) {
                const int MOVED = fcntl(fds[0], F_DUPFD_CLOEXEC, 3);
                close(fds[0]);
                fds[0] = MOVED;
            }
            if (fds[0] < 0) {
                close(fds[1]);
                return;
            }

            posix_spawn_file_actions_t acts;
            posix_spawnattr_t          attr;
            posix_spawn_file_actions_init(&acts);
            posix_spawn_file_actions_adddup2(&acts, fds[0], STDIN_FILENO);
            posix_spawnattr_init(&attr);
            // Its own session, no signal blocked, the usual dispositions:
            // nothing of the compositor's signal setup leaks into it.
            sigset_t none, defaults;
            sigemptyset(&none);
            sigemptyset(&defaults);
            for (const int SIG : {SIGPIPE, SIGINT, SIGTERM, SIGHUP, SIGQUIT, SIGCHLD, SIGUSR1, SIGUSR2})
                sigaddset(&defaults, SIG);
            posix_spawnattr_setsigmask(&attr, &none);
            posix_spawnattr_setsigdefault(&attr, &defaults);
            posix_spawnattr_setflags(&attr, POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSID);

            std::string               lifeline = "--lifeline", colorOpt = "--color";
            std::string               colorVal = color;
            std::string               bin      = HELPER;
            char*                     argv[]   = {bin.data(), lifeline.data(), colorOpt.data(), colorVal.data(), nullptr};
            pid_t                     pid      = -1;
            const int                 RC       = posix_spawn(&pid, HELPER.c_str(), &acts, &attr, argv, environ);
            posix_spawn_file_actions_destroy(&acts);
            posix_spawnattr_destroy(&attr);
            close(fds[0]);
            if (RC != 0) {
                close(fds[1]);
                Log::logger->log(Log::ERR, Log::logFnName(), "[hyprdrive] tray: could not start {}: {}", HELPER, std::strerror(RC));
                return;
            }
            // Hyprland reaps its children itself (SA_NOCLDWAIT), so no zombie.
            g_lifeline = fds[1];
            g_pid      = pid;
            g_color    = color;
            Log::logger->log(Log::INFO, Log::logFnName(), "[hyprdrive] tray: started the tray icon (pid {}, colour {})", pid, color);
        }

        void reconcile() {
            const bool        WANT  = wanted();
            const std::string COLOR = WANT ? colorArg() : std::string{};
            if (g_lifeline >= 0 && (!WANT || COLOR != g_color))
                stop();
            if (WANT && g_lifeline < 0)
                start(COLOR);
        }

        int firstLook(void*) {
            if (g_firstLook) {
                wl_event_source_remove(g_firstLook);
                g_firstLook = nullptr;
            }
            reconcile();
            return 0;
        }
    }

    void init() {
        g_reloaded = Event::bus()->m_events.config.reloaded.listen([] { reconcile(); });
        // A reload follows a load from the config (Hyprland reloads when its
        // plugin set changes) and `hyprdrive load`; a bare `hyprctl plugin
        // load` has none, so look once on our own. The same answer twice
        // changes nothing.
        if (g_pCompositor && g_pCompositor->m_wlEventLoop) {
            g_firstLook = wl_event_loop_add_timer(g_pCompositor->m_wlEventLoop, firstLook, nullptr);
            if (g_firstLook)
                wl_event_source_timer_update(g_firstLook, 2000);
        }
    }

    void shutdown() {
        if (g_firstLook) {
            wl_event_source_remove(g_firstLook);
            g_firstLook = nullptr;
        }
        g_reloaded.reset();
        stop();
    }
}
