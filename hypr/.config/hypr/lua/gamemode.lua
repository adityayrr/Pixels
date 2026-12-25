-- Game Mode controller: strips heavy compositor effects during games and
-- tracks matching game windows automatically via Hyprland 0.57 window events.

local vars = require("lua.vars")

local normal = {
    gaps_in = vars.gaps_in,
    gaps_out = vars.gaps_out,
    rounding = vars.rounding,
}

local state = {
    active = false,
    source = nil, -- "auto" | "manual" | nil
    tracked_windows = {},
}

local excluded_launchers = {
    "^org%.prismlauncher%.PrismLauncher$",
    "^steam$",
}

local function matches_any(value, patterns)
    if type(value) ~= "string" or value == "" then
        return false
    end
    for _, pattern in ipairs(patterns) do
        if value:match(pattern) then
            return true
        end
    end
    return false
end

local function is_game_window(win)
    if type(win) ~= "table" then
        return false
    end
    local cls = win.class or ""
    local icls = win.initial_class or ""
    if matches_any(cls, excluded_launchers) or matches_any(icls, excluded_launchers) then
        return false
    end
    return matches_any(cls, vars.gameClasses) or matches_any(icls, vars.gameClasses)
end

local function count_tracked()
    local n = 0
    for _ in pairs(state.tracked_windows) do
        n = n + 1
    end
    return n
end

local function gamemode_script_path()
    local home = os.getenv("HOME")
    if not home or home == "" then
        return nil
    end
    return home .. "/.local/bin/gamemode.fish"
end

local function run_wall_hook(action)
    local script = gamemode_script_path()
    if not script then
        return
    end
    local f = io.open(script, "r")
    if not f then
        return
    end
    f:close()
    pcall(hl.exec_cmd, string.format("%q %s", script, action))
end

local M = {}

function M.is_active()
    return state.active
end

function M.enable(source)
    source = source or "manual"
    if state.active then
        if source == "manual" and state.source == "auto" then
            state.source = "manual"
        end
        return true
    end

    state.active = true
    state.source = source

    hl.config({
        decoration = {
            rounding = 0,
            blur = { enabled = false },
            shadow = { enabled = false },
        },
        animations = { enabled = false },
        general = {
            gaps_in = 0,
            gaps_out = 0,
        },
    })

    run_wall_hook("freeze-wall")
    return true
end

function M.disable(force)
    if not state.active then
        return false
    end
    if not force and state.source == "manual" then
        return false
    end

    state.active = false
    state.source = nil

    hl.config({
        decoration = {
            rounding = normal.rounding,
            blur = { enabled = true },
            shadow = { enabled = true },
        },
        animations = { enabled = true },
        general = {
            gaps_in = normal.gaps_in,
            gaps_out = normal.gaps_out,
        },
    })

    run_wall_hook("restore-wall")
    return true
end

function M.toggle()
    if state.active then
        return M.disable(true)
    end
    return M.enable("manual")
end

local function on_window_open_or_class(win)
    if type(win) ~= "table" or not win.address then
        return
    end
    local prev_count = count_tracked()
    if is_game_window(win) then
        state.tracked_windows[win.address] = true
    else
        state.tracked_windows[win.address] = nil
    end
    local next_count = count_tracked()

    if prev_count == 0 and next_count > 0 then
        if not state.active then
            M.enable("auto")
        end
    elseif prev_count > 0 and next_count == 0 then
        M.disable(false)
    end
end

local function on_window_close_or_destroy(win_or_addr)
    local addr = nil
    if type(win_or_addr) == "table" then
        addr = win_or_addr.address
    elseif type(win_or_addr) == "string" then
        addr = win_or_addr
    end
    if not addr or not state.tracked_windows[addr] then
        return
    end

    local prev_count = count_tracked()
    state.tracked_windows[addr] = nil
    local next_count = count_tracked()

    if prev_count > 0 and next_count == 0 then
        M.disable(false)
    end
end

-- Seed open windows on config load/reload
local ok, windows = pcall(hl.get_windows)
if ok and type(windows) == "table" then
    for _, win in ipairs(windows) do
        if type(win) == "table" and win.address and is_game_window(win) then
            state.tracked_windows[win.address] = true
        end
    end
    if count_tracked() > 0 then
        M.enable("auto")
    end
end

hl.on("window.open", on_window_open_or_class)
hl.on("window.class", on_window_open_or_class)
hl.on("window.close", on_window_close_or_destroy)
hl.on("window.destroy", on_window_close_or_destroy)

-- Global handle reachable via `hyprctl eval '_G.RiceGameMode.toggle()'`
_G.RiceGameMode = M

return M
