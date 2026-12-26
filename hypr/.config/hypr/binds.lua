local p           = require("programs")

local mainMod     = p.mainMod
local terminal    = p.terminal
local fileManager = p.fileManager
local menu        = p.menu

-- Example binds, see https://wiki.hypr.land/configuring/core/binds/ for more
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
local closeWindowBind = hl.bind(mainMod .. " + W", hl.dsp.window.close())

-- closeWindowBind:set_enabled(false)
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))
-- Restart the quickshell bar
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("qs kill -p ~/.config/quickshell/shell.qml; qs -d -n -p ~/.config/quickshell/shell.qml"))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("loginctl lock-session"))
-- Notification history (CTRL clears it)
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd("qs ipc call bar toggle notifications"))
hl.bind(mainMod .. " + CTRL + N", hl.dsp.exec_cmd("qs ipc call bar clearNotifications"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))    -- dwindle only
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.window.pseudo())
-- Hide/show the bar
hl.bind(mainMod .. " + CTRL + B", hl.dsp.exec_cmd("qs ipc call bar toggleHidden"))

-- Apps keybinds
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd(p.browser))
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd(p.editor))

-- Move focus with mainMod + arrow keys
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- Move window wigh mainMod + SHIFT + arrow keys
hl.bind(mainMod .. " + SHIFT + left",  hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.move({ direction = "right" }))
hl.bind(mainMod .. " + SHIFT + up",    hl.dsp.window.move({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + down",  hl.dsp.window.move({ direction = "down" }))

-- Screenshots
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd([[f=~/Pictures/Screenshots/$(date +%F_%H-%M-%S).png; grim "$f" && wl-copy < "$f" && notify-send "Screenshot" "$f"]]))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd([[f=~/Pictures/Screenshots/$(date +%F_%H-%M-%S).png; g=$(slurp) && grim -g "$g" "$f" && wl-copy < "$f" && notify-send "Screenshot" "$f"]]))

-- Mirror the laptop panel onto the external monitor, or extend (also in the bar's controls panel)
hl.bind(mainMod .. " + P", hl.dsp.exec_cmd("qs ipc call bar mirror"))

-- Laptop panel refresh rate: toggle 60/144 Hz (works blind and on the lock screen)
hl.bind(mainMod .. " + SHIFT + H", hl.dsp.exec_cmd("~/.config/hypr/scripts/toggle-refresh.sh"),     { locked = true })
-- Force back to 60 Hz, in case the toggle state is unclear
hl.bind(mainMod .. " + CTRL + SHIFT + H", hl.dsp.exec_cmd("~/.config/hypr/scripts/toggle-refresh.sh eDP-1 60"), { locked = true })

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,             hl.dsp.focus({ workspace = i}))
    hl.bind(mainMod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i }))
end

-- Example special workspace (scratchpad)
hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + ALT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Go to nextworkspace with mainMod + CTRL + arrow
hl.bind(mainMod .. " + CTRL + right", hl.dsp.focus({ workspace = "r+1" }))
hl.bind(mainMod .. " + CTRL + left",   hl.dsp.focus({ workspace = "r-1" }))

-- Move to nextworkspace with mainMod + CTRL + SHIFT + arrow
hl.bind(mainMod .. " + CTRL + SHIFT + right", hl.dsp.window.move({ workspace = "r+1" }))
hl.bind(mainMod .. " + CTRL + SHIFT + left",   hl.dsp.window.move({ workspace = "r-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Maximize windows with mainMod + F, or mainMod + SHIFT + F for maximized (not fullscreen)
hl.bind(mainMod .. " + F",         hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "maximized",  action = "toggle" }))

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })

-- Media keys: control the player shown in the bar and pop up the now-playing card
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("qs ipc call bar media next"),      { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("qs ipc call bar media playPause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("qs ipc call bar media playPause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("qs ipc call bar media previous"),  { locked = true })

-- Clipboard
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd("qs ipc call bar toggle clipboard"))

-- Powermenu
hl.bind(mainMod .. " + Escape", hl.dsp.exec_cmd("qs ipc call bar toggle power"))

-- Wallpaper picker (also recolors the shell and window borders)
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd("qs ipc call bar toggle wallpaper"))

-- Colour picker: click a pixel, hex goes to the clipboard
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd("hyprpicker -a"))

-- Night light toggle (also in the bar's controls panel)
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd("qs ipc call bar nightLight"))

-- Caffeine toggle: keep the screen on (also in the controls panel; the bar shows a cup while on)
hl.bind(mainMod .. " + SHIFT + I", hl.dsp.exec_cmd("qs ipc call bar caffeine"))

-- Screen recording toggle: pick a region, press again (or click the bar's red dot) to stop
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("qs ipc call bar record"))

-- Region screenshot → annotate in swappy
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exec_cmd([[g=$(slurp) && grim -g "$g" - | swappy -f -]]))
