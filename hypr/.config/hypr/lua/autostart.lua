-- Autostart lightweight daemons cleanly without systemd/D-Bus env imports.

local function spawn_if_missing(bin, proc_name)
    local cmd = string.format(
        "command -v %s >/dev/null 2>&1 && ! pgrep -x %s >/dev/null 2>&1 && exec %s",
        bin,
        proc_name or bin,
        bin
    )
    hl.exec_cmd(cmd)
end

hl.on("hyprland.start", function()
    -- Wallpaper daemon
    spawn_if_missing("awww-daemon", "awww-daemon")

    -- Notification daemon (Phase 2/3)
    spawn_if_missing("mako", "mako")

    -- Quickshell bar/panel (Phase 4): only launch once shell.qml is deployed
    local home = os.getenv("HOME") or ""
    local quickshell_entry = home .. "/.config/quickshell/shell.qml"
    local f = io.open(quickshell_entry, "r")
    if f then
        f:close()
        spawn_if_missing("quickshell", "quickshell")
    end
end)
