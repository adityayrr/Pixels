-- Shared user defaults (1-line swappable across all modules).

local M = {}

-- Primary modifier key
M.mainMod = "SUPER"

-- Core applications (swap in one line)
M.terminal = "kitty"
M.launcher = "fuzzel"
M.fileManager = "dolphin" -- Fallback terminal alternative: "kitty -e yazi"

-- Display output names
M.primaryMonitor = "HDMI-A-1"
M.secondaryMonitor = "eDP-1"

-- Visual geometry defaults (set rounding = 0 for razor-sharp corners)
M.rounding = 6
M.gaps_in = 4
M.gaps_out = 8
M.border_size = 1

-- Lua patterns matched against window class / initial_class for auto Game Mode.
-- Note: PrismLauncher's launcher GUI ("org.prismlauncher.PrismLauncher") is
-- explicitly excluded in gamemode.lua so only game windows trigger Game Mode.
M.gameClasses = {
    "Minecraft",
    "minecraft",
    "glfw",
    "lunarclient",
    "PrismLauncher",
    "^steam_app_",
    "gamescope",
}

return M
