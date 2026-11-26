#pragma once

// HYPRDRIVE'S OWN ARTWORK (dock stacks C, docs/superpowers/specs/2026-09-24-dock-stacks-c-design.md).
// Original SVGs under assets/icons, compiled into the plugin with #embed so the
// .so stays one file. Names are what OverviewRender::appIcon is asked for; a
// "hyprdrive-" name never goes to the icon theme.

#include <string>
#include <string_view>

namespace Hyprdrive::BuiltinIcons {
    inline constexpr std::string_view PREFIX      = "hyprdrive-";
    // The Trash is one template in nine variants (2026-09-24):
    // "hyprdrive-trash-<empty|full>-<light|dark|clear>-<white|color>".
    inline constexpr std::string_view TRASH_PREFIX = "hyprdrive-trash-";
    inline constexpr std::string_view STACK_EMPTY = "hyprdrive-stack-empty";
    // Hold to swap's mark, drawn beside the "Swap" label in the overview.
    inline constexpr std::string_view SWAP        = "hyprdrive-swap";
    // Mosaic's stacks in columns: the mark beside the "Stack" label on a
    // window held above or below another (MosaicStackHold.cpp).
    inline constexpr std::string_view COLUMN      = "hyprdrive-column";
    // The dock's scratchpad chevron (assets/scratchpad-symbolic.svg). Embedded
    // so a hyprpm install -- which builds the .so and copies nothing else --
    // still has it; Scratchpad::iconName() is its only reader, and it hands
    // the dock a FILE (see there), so this name is never drawn directly.
    inline constexpr std::string_view SCRATCHPAD  = "hyprdrive-scratchpad";
    // The AI & Tools agent rows off Omarchy (native port): one tile template
    // (assets/icons/agent.svg) in each agent's colour, named
    // "hyprdrive-agent-<prefix>" (grok, agy, gemini, claude, opencode, codex,
    // copilot, crush, pi). An unknown prefix gets a neutral slate tile.
    inline constexpr std::string_view AGENT_PREFIX = "hyprdrive-agent-";

    // The SVG source for `name`, with #ACCENT replaced by `accentHex`
    // ("#rrggbb"). Empty for an unknown name.
    std::string svg(std::string_view name, std::string_view accentHex);

    // The Trash's icon name for its state and the user's choices. `style`:
    // light | dark | clear (anything else = light); `papers`: white | color.
    std::string trashName(bool empty, std::string_view style, std::string_view papers);
}
