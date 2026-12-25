-- Workspace-to-monitor bindings (workspaces 1-10; never workspace 0).

local vars = require("lua.vars")

-- Primary monitor: workspaces 1..5 (1 is default)
for idx = 1, 5 do
    hl.workspace_rule({
        workspace = tostring(idx),
        monitor = vars.primaryMonitor,
        default = (idx == 1) or nil,
    })
end

-- Secondary laptop monitor: workspaces 6..10 (6 is default)
for idx = 6, 10 do
    hl.workspace_rule({
        workspace = tostring(idx),
        monitor = vars.secondaryMonitor,
        default = (idx == 6) or nil,
    })
end
