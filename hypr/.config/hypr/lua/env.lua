-- Session and toolkit environment variables (pure Wayland + XWayland fallback).
-- HYPRLAND_NO_SD_VARS=1 prevents TTY3 bare-metal Hyprland from exporting vars
-- into KDE Plasma's shared user systemd/D-Bus environment.

hl.env("HYPRLAND_NO_SD_VARS", "1")

-- Wayland / toolkit backends
hl.env("GDK_BACKEND", "wayland,x11,*")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("SDL_VIDEODRIVER", "wayland,x11") -- Allows X11 fallback for older SDL2/Steam titles
hl.env("CLUTTER_BACKEND", "wayland")

-- Desktop session identification
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

-- Cursor sizing
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
