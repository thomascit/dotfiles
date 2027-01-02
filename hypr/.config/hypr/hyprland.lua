-- Restored from dotfiles 82322b0
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
-- Optional per-machine display settings.
local configDir = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local monitorPath = configDir .. "/hypr/monitors.lua"
local monitorFile = io.open(monitorPath, "r")
if monitorFile then
    monitorFile:close()
    dofile(monitorPath)
end
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
-- Super+Shift+F: choose "thunar" or "ranger" (opens in Ghostty).
local FILE_MANAGER = "thunar"
hl.env("FILE_MANAGER", FILE_MANAGER)
hl.on("hyprland.start", function()
    hl.exec_cmd("noctalia --daemon")
end)

hl.config({
    ecosystem = { no_update_news = true },
    general = {
        gaps_in = 5, gaps_out = 10, border_size = 3,
        col = {
            active_border = "rgba(6272a4ff)",
            inactive_border = "rgba(44475aff)",
        },
    },
    decoration = {
        rounding = 0, rounding_power = 2,
        shadow = { enabled = true, range = 4, render_power = 3, color = "rgba(1a1a1aee)" },
        blur = { enabled = true, size = 3, passes = 2, vibrancy = 0.1696 },
    },
    animations = { enabled = true },
    dwindle = { preserve_split = true },
    master = { new_status = "master" },
    misc = { force_default_wallpaper = 0, disable_hyprland_logo = true },
    input = {
        kb_layout = "us", follow_mouse = 1, sensitivity = 0,
        touchpad = { natural_scroll = true, clickfinger_behavior = true, tap_to_click = false },
    },
})

hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1}    } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })
hl.animation({ leaf = "global",        enabled = true,  speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true,  speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true,  speed = 4.79, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn",     enabled = true,  speed = 4.1,  bezier = "easeOutQuint",         style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true,  speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true,  speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true,  speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true,  speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true,  speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true,  speed = 4,    bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true,  speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true,  speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true,  speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true,  speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = 3, direction = "up", action = "fullscreen" })
hl.gesture({ fingers = 3, direction = "down", action = "fullscreen" })

local d = hl.dsp
local function bind(key, action, flags)
    return hl.bind("SUPER + " .. key, action, flags or {})
end
bind("SHIFT + T", d.exec_cmd("ghostty"))
bind("SHIFT + M", d.exec_cmd('sh "$HOME/.config/noctalia/screensaver.sh"'))
-- Only the dedicated CAVA window inhibits idle. Closing it releases the inhibitor.
hl.window_rule({ match = { class = "^local[.]ghostty[.]cava$" }, idle_inhibit = "fullscreen" })
bind("SHIFT + C", d.exec_cmd([[PATH="$HOME/.local/bin:$PATH" ghostty --class=local.ghostty.cava --gtk-single-instance=false --fullscreen=true --background-opacity=0.7 --background-opacity-cells=true --confirm-close-surface=false -e cava]]))
bind("SHIFT + B", d.exec_cmd("firefox"))
local fileManagerCommand = FILE_MANAGER == "ranger" and "ghostty -e ranger" or FILE_MANAGER
bind("SHIFT + F", d.exec_cmd(fileManagerCommand .. ' "$HOME"'))
bind("SHIFT + Q", d.window.close())
bind("SHIFT + E", d.exit())
bind("SHIFT + space", d.window.float({ action = "toggle" }))
bind("F", function()
    local targets = {}
    local all_fullscreen = true
    for _, ws in ipairs(hl.get_workspaces()) do
        if not ws.special and not ws.is_empty then
            local window = ws.fullscreen_window or ws.last_window
            if window then
                table.insert(targets, window)
                if window.fullscreen ~= 2 then all_fullscreen = false end
            end
        end
    end
    for _, window in ipairs(targets) do
        if all_fullscreen or window.fullscreen ~= 2 then
            hl.dispatch(d.window.fullscreen({ window = window }))
        end
    end
end)
bind("P", d.window.pseudo())
bind("V", d.layout("togglesplit"))

for key, direction in pairs({ H = "left", L = "right", J = "down", K = "up" }) do
    bind(key, d.focus({ direction = direction }))
    bind("SHIFT + " .. key, d.window.move({ direction = direction }))
end
for i = 1, 10 do
    hl.workspace_rule({ workspace = tostring(i), persistent = true })
    local key = tostring(i % 10)
    bind(key, d.focus({ workspace = i }))
    bind("SHIFT + " .. key, d.window.move({ workspace = i }))
end
bind("Tab", d.workspace.toggle_special("magic"))
bind("SHIFT + S", d.window.move({ workspace = "special:magic" }))
bind("mouse_down", d.focus({ workspace = "e+1" }))
bind("mouse_up", d.focus({ workspace = "e-1" }))
bind("mouse:272", d.window.drag(), { mouse = true })
bind("mouse:273", d.window.resize(), { mouse = true })

local ipc = "noctalia msg "
hl.bind("ALT + Tab", d.exec_cmd(ipc .. "window-switcher hold"))
hl.bind("ALT + SHIFT + Tab", d.exec_cmd(ipc .. "window-switcher hold reverse"))
hl.bind("CTRL + SHIFT + L", d.exec_cmd(ipc .. "session lock"))
bind("Right", d.exec_cmd(ipc .. "media next"))
bind("Left", d.exec_cmd(ipc .. "media previous"))
-- Noctalia has no seek command. MPRIS takes a signed offset in microseconds.
local function seek(seconds)
    return d.exec_cmd(([[
        for player in $(busctl --user --no-legend list | awk '/^org\.mpris\.MediaPlayer2\./ {print $1}'); do
            status=$(busctl --user get-property "$player" /org/mpris/MediaPlayer2 org.mpris.MediaPlayer2.Player PlaybackStatus)
            if [ "$status" = 's "Playing"' ]; then target=$player; break; fi
            if [ "$status" = 's "Paused"' ]; then target=$player; fi
        done
        [ -n "$target" ] && busctl --user -- call "$target" /org/mpris/MediaPlayer2 org.mpris.MediaPlayer2.Player Seek x %d
    ]]):format(seconds * 1000000))
end
bind("Up", seek(10))
bind("Down", seek(-10))
bind("SPACE", d.exec_cmd(ipc .. "panel-toggle launcher"))
bind("D", d.exec_cmd(ipc .. "dock-toggle"))
bind("S", d.exec_cmd(ipc .. "panel-toggle control-center"))
bind("comma", d.exec_cmd(ipc .. "settings-toggle"))
local function media(key, command, repeatable)
    hl.bind("XF86" .. key, d.exec_cmd(command), { locked = true, repeating = repeatable or false })
end
media("AudioNext", ipc .. "media next")
media("AudioPause", ipc .. "media toggle")
media("AudioPlay", ipc .. "media toggle")
media("AudioPrev", ipc .. "media previous")
media("AudioRaiseVolume", ipc .. "volume-up || wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+", true)
media("AudioLowerVolume", ipc .. "volume-down || wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-", true)
media("AudioMute", ipc .. "volume-mute || wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
media("MonBrightnessUp", ipc .. "brightness-up", true)
media("MonBrightnessDown", ipc .. "brightness-down", true)
bind("XF86MonBrightnessUp", d.exec_cmd(ipc .. "keyboard-backlight-up"), { repeating = true })
bind("XF86MonBrightnessDown", d.exec_cmd(ipc .. "keyboard-backlight-down"), { repeating = true })
