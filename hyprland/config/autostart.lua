-- Auto-start. UWSM handles the session environment; other autostart goes in XDG autostart.
-- Wallpaper and shell are drawn by crabshell (~/.config/systemd/user/crabshell.service).

hl.on("hyprland.start", function ()
    -- Lets GUI apps run as root (e.g. sudo/pkexec) open on XWayland
    hl.exec_cmd("xhost +SI:localuser:root")
end)
