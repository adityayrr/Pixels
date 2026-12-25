-- Snappy cubic Bezier curves and crisp 200-300 ms animation leaves.

hl.config({
    animations = {
        enabled = true,
    },
})

hl.curve("snappy", {
    type = "bezier",
    points = { { 0.2, 0.9 }, { 0.2, 1.0 } },
})

hl.curve("quickOut", {
    type = "bezier",
    points = { { 0.16, 1.0 }, { 0.3, 1.0 } },
})

hl.curve("linear", {
    type = "bezier",
    points = { { 0.0, 0.0 }, { 1.0, 1.0 } },
})

hl.animation({
    leaf = "windows",
    enabled = true,
    speed = 3,
    bezier = "snappy",
    style = "popin 85%",
})

hl.animation({
    leaf = "windowsOut",
    enabled = true,
    speed = 2.5,
    bezier = "quickOut",
    style = "popin 90%",
})

hl.animation({
    leaf = "fade",
    enabled = true,
    speed = 2.5,
    bezier = "quickOut",
})

hl.animation({
    leaf = "border",
    enabled = true,
    speed = 3,
    bezier = "linear",
})

hl.animation({
    leaf = "workspaces",
    enabled = true,
    speed = 3,
    bezier = "snappy",
    style = "slide",
})

hl.animation({
    leaf = "layers",
    enabled = true,
    speed = 2,
    bezier = "quickOut",
    style = "fade",
})
