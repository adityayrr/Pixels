-- Display layout configuration (non-VRR, non-HDR).

local vars = require("lua.vars")

-- Primary external monitor (HP 24es)
hl.monitor({
    output = vars.primaryMonitor,
    mode = "1920x1080@60",
    position = "0x0",
    scale = 1,
    vrr = 0,
})

-- Secondary built-in laptop panel (Dell Latitude 5440)
hl.monitor({
    output = vars.secondaryMonitor,
    mode = "1920x1080@60",
    position = "1920x0",
    scale = 1,
    vrr = 0,
})

-- Nested Wayland compositor preview fallback
hl.monitor({
    output = "WL-1",
    mode = "preferred",
    position = "auto",
    scale = 1,
    vrr = 0,
})

-- Catch-all fallback for hotplugged / unknown outputs
hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = 1,
})
