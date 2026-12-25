-- Visual appearance and Intel UHD bandwidth-friendly compositor defaults.

local vars = require("lua.vars")

local ok, gen = pcall(require, "lua.colors_generated")
local colors = (ok and type(gen) == "table") and gen or require("lua.colors")

hl.config({
    general = {
        gaps_in = vars.gaps_in,
        gaps_out = vars.gaps_out,
        border_size = vars.border_size,
        col = {
            active_border = colors.active_border,
            inactive_border = colors.inactive_border,
        },
        layout = "dwindle",
        allow_tearing = false,
    },
    decoration = {
        rounding = vars.rounding,
        active_opacity = 1.0,
        inactive_opacity = 0.96,
        blur = {
            enabled = true,
            size = 5,
            passes = 2,
            new_optimizations = true,
            ignore_opacity = true,
            xray = false,
            vibrancy = 0.12,
        },
        shadow = {
            enabled = true,
            range = 10,
            render_power = 2,
            color = colors.shadow,
        },
    },
    dwindle = {
        -- Note: dwindle.pseudotile is absent in 0.57.2 stubs; use hl.dsp.window.pseudo() per window.
        preserve_split = true,
    },
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        vrr = 0,
        focus_on_activate = false,
    },
    debug = {
        -- Verified under debug.vfr in 0.57.2 stubs; cuts idle GPU/bandwidth draw on Intel UHD.
        vfr = true,
    },
    render = {
        -- 2 = auto direct scanout for fullscreen game content
        direct_scanout = 2,
    },
})
