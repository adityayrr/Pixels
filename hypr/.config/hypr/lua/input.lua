-- Keyboard, touchpad, and cursor behavior for laptop + external monitor desk use.

hl.config({
    input = {
        kb_layout = "us",
        follow_mouse = 1,
        repeat_rate = 35,
        repeat_delay = 250,
        touchpad = {
            natural_scroll = true,
            tap_to_click = true,
            disable_while_typing = true,
        },
    },
    cursor = {
        warp_on_monitor_change = 1,
    },
})
