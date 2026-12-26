-- When only one tiled window is visible, keep the top gap but drop left/right/bottom.
hl.workspace_rule({ workspace = "w[tv1]", gaps_out = { top = 10, right = 0, bottom = 0, left = 0 }, gaps_in = 0 })
-- hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
-- hl.workspace_rule({ workspace = "f[1]",   gaps_out = 0, gaps_in = 0 })
-- hl.window_rule({
--     name  = "no-gaps-wtv1",
--     match = { float = false, workspace = "w[tv1]" },
--     border_size = 0,
--     rounding    = 0,
-- })
-- hl.window_rule({
--     name  = "no-gaps-f1",
--     match = { float = false, workspace = "f[1]" },
--     border_size = 0,
--     rounding    = 0,
-- })

-- See https://wiki.hypr.land/configuring/layouts/dwindle-layout/ for more
hl.config({
    dwindle = {
        preserve_split = true, -- You probably want this
    },
})

-- See https://wiki.hypr.land/configuring/layouts/master-layout/ for more
hl.config({
    master = {
        new_status = "master",
    },
})

-- See https://wiki.hypr.land/configuring/layouts/scrolling-layout/ for more
hl.config({
    scrolling = {
        fullscreen_on_one_column = true,
    },
})

local suppressMaximizeRule = hl.window_rule({
    -- Ignore maximize requests from all apps. You'll probably like this.
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})
-- suppressMaximizeRule:set_enabled(false)

hl.window_rule({
    -- Fix some dragging issues with XWayland
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

-- Hyprland-run windowrule
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = "20 monitor_h-120",
    float = true,
})

hl.window_rule({
    name  = "firefox-pip",
    match = { class = "^firefox$", title = "Picture-in-Picture" },
    float = true,
    pin   = true,
    size  = "480 270",
    move  = "monitor_w-500 monitor_h-290"
})

hl.window_rule({
    name  = "float-bar-popups",
    match = { class = "^(org\\.pulseaudio\\.pavucontrol|blueman-manager|org\\.gnome\\.Settings)$" },

    float = true,
    size  = "700 500",
})

hl.window_rule({
    name  = "nextcloud-floating",
    match = { class = "^com\\.nextcloud\\.desktopclient\\.nextcloud$" },

    float  = true,
    size   = "900 650",
    center = true,
})

hl.window_rule({
    name  = "quickshell-floating",
    match = { class = "^org.quickshell$" },

    float = true,
})

-- Float site popups (logins, payments, ...) in Firefox instead of tiling them.
-- Firefox gives popups the same class and title as normal windows, so treat any
-- window opened while the same Firefox is already running as a popup.
-- SUPER + V tiles one that was a normal new window.
hl.on("window.open", function (w)
    if w.class ~= "firefox" or w.title ~= "Mozilla Firefox" or w.floating then return end

    for _, other in ipairs(hl.get_windows({ class = "firefox" })) do
        if other.pid == w.pid and other.address ~= w.address then
            hl.dispatch(hl.dsp.window.float({ action = "set", window = w }))
            -- Firefox resizes the popup itself just after opening, so size it after that.
            local selector = "address:" .. w.address
            hl.timer(function ()
                if not hl.get_window(selector) then return end
                hl.dispatch(hl.dsp.window.resize({ x = 800, y = 700, window = selector }))
                hl.dispatch(hl.dsp.window.center({ window = selector }))
            end, { timeout = 200, type = "oneshot" })
            return
        end
    end
end)
