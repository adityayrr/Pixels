-- Layer and window rules verified for Hyprland 0.57.2+ Lua API.

-- Layer rules: selective blur on shells/launchers, zero anim on screen selection.
hl.layer_rule({
    name = "quickshell-blur",
    match = { namespace = "^(quickshell|rice-.*)$" },
    blur = true,
    ignore_alpha = 0.5,
    xray = true,
})

hl.layer_rule({
    name = "launcher-blur",
    match = { namespace = "^(launcher|fuzzel)$" },
    blur = true,
    ignore_alpha = 0.5,
    xray = true,
})

hl.layer_rule({
    name = "selection-no-anim",
    match = { namespace = "^selection$" },
    no_anim = true,
})

-- Ignore maximize requests from apps so windows stay properly tiled
hl.window_rule({
    name = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Game windows: strip compositor overhead and force opaque output.
hl.window_rule({
    name = "games-performance",
    match = {
        class = "^([Mm]inecraft.*|glfw|lunarclient|PrismLauncher|steam_app_.*|gamescope)$",
    },
    no_blur = true,
    no_shadow = true,
    no_anim = true,
    opaque = true,
    rounding = 0,
})

-- mpv: clean opaque video playback; inhibit idle only while fullscreen.
hl.window_rule({
    name = "mpv-playback",
    match = { class = "^mpv$" },
    opaque = true,
    no_blur = true,
    idle_inhibit = "fullscreen",
})

-- Floating mpv popups: center at compact 16:9 size without affecting fullscreen anime.
hl.window_rule({
    name = "mpv-floating-popup",
    match = {
        class = "^mpv$",
        float = true,
        fullscreen = false,
    },
    center = true,
    size = { 960, 540 },
})

-- Floating anime picker (Phase 3/5 hook)
hl.window_rule({
    name = "anime-picker",
    match = { class = "^anime-picker$" },
    float = true,
    center = true,
    size = { 720, 460 },
})

-- Standard floating utility & dialog windows
hl.window_rule({
    name = "float-pavucontrol",
    match = { class = "^(pavucontrol|org\\.pulseaudio\\.pavucontrol)$" },
    float = true,
    center = true,
    size = { 760, 520 },
})

hl.window_rule({
    name = "float-nm-connection-editor",
    match = { class = "^nm-connection-editor$" },
    float = true,
    center = true,
})

hl.window_rule({
    name = "float-polkit-agents",
    match = {
        class = "^(polkit-gnome-authentication-agent-1|org\\.kde\\.polkit-kde-authentication-agent-1|hyprpolkitagent)$",
    },
    float = true,
    center = true,
})

hl.window_rule({
    name = "float-xdg-portals",
    match = {
        class = "^(xdg-desktop-portal-gtk|xdg-desktop-portal-kde|org\\.freedesktop\\.impl\\.portal\\.desktop\\.kde)$",
    },
    float = true,
    center = true,
})

hl.window_rule({
    name = "float-file-dialogs",
    match = {
        title = "^(Open File|Open Files|Save File|Save As|Select File|Choose Files|File Operation).*$",
    },
    float = true,
    center = true,
})

hl.window_rule({
    name = "float-modals",
    match = { modal = true },
    float = true,
    center = true,
})
