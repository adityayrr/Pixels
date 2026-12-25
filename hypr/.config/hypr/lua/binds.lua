-- Keybindings and mouse bindings using Hyprland 0.57.2 hl.bind + hl.dsp.*.

local vars = require("lua.vars")

local mod = vars.mainMod
local home = os.getenv("HOME") or ""
local bin_dir = home .. "/.local/bin"

-- Core application launchers & session management
hl.bind(mod .. " + Return", hl.dsp.exec_cmd(vars.terminal), { desc = "Open terminal" })
hl.bind(mod .. " + D", hl.dsp.exec_cmd(vars.launcher), { desc = "Open launcher" })
hl.bind(mod .. " + Space", hl.dsp.exec_cmd(vars.launcher), { desc = "Open launcher" })
hl.bind(mod .. " + Q", hl.dsp.window.close(), { desc = "Close active window" })
hl.bind(mod .. " + SHIFT + E", hl.dsp.exit(), { desc = "Exit Hyprland" })

-- Window state toggles
hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }), { desc = "Toggle floating" })
hl.bind(mod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), { desc = "Toggle fullscreen" })
hl.bind(mod .. " + M", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }), { desc = "Toggle maximize" })

-- Focus navigation & window movement (Vim keys + arrows)
local directions = {
    { vim = "H", arrow = "Left", dir = "l" },
    { vim = "J", arrow = "Down", dir = "d" },
    { vim = "K", arrow = "Up", dir = "u" },
    { vim = "L", arrow = "Right", dir = "r" },
}

for _, d in ipairs(directions) do
    hl.bind(mod .. " + " .. d.vim, hl.dsp.focus({ direction = d.dir }))
    hl.bind(mod .. " + " .. d.arrow, hl.dsp.focus({ direction = d.dir }))
    hl.bind(mod .. " + SHIFT + " .. d.vim, hl.dsp.window.move({ direction = d.dir }))
    hl.bind(mod .. " + SHIFT + " .. d.arrow, hl.dsp.window.move({ direction = d.dir }))
end

-- Workspace switching & moving (workspaces 1..10; key 0 maps to workspace 10)
for idx = 1, 10 do
    local key = (idx == 10) and "0" or tostring(idx)
    local ws = tostring(idx)
    hl.bind(mod .. " + " .. key, hl.dsp.focus({ workspace = ws }))
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = ws }))
end

-- Game Mode toggle (CLI alternative: `gamemode.fish toggle` or `hyprctl eval '_G.RiceGameMode.toggle()'`)
hl.bind(mod .. " + F1", function()
    if _G.RiceGameMode then
        _G.RiceGameMode.toggle()
    end
end, { desc = "Toggle Game Mode" })

-- Phase 3/5 script hooks
hl.bind(mod .. " + SHIFT + A", hl.dsp.exec_cmd(bin_dir .. "/anime.fish"), { desc = "Launch anime picker" })
hl.bind(mod .. " + SHIFT + W", hl.dsp.exec_cmd(bin_dir .. "/wall-set.fish"), { desc = "Set wallpaper" })

-- Mouse move & resize
---@diagnostic disable-next-line: inject-field
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
---@diagnostic disable-next-line: inject-field
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Volume, media, and brightness keys (locked = works on lockscreen; repeating = hold to repeat)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })

hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true })
