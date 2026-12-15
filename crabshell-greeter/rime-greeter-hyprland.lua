-- Minimal Hyprland 0.57 Lua config for the Crabshell Rime greetd greeter.

hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = 1,
})

hl.env("XCURSOR_SIZE", "20")
hl.env("HYPRCURSOR_SIZE", "20")

hl.config({
    input = {
        accel_profile = "flat",
        kb_layout = "us,il",
        kb_options = "grp:caps_toggle",
    },
    animations = {
        enabled = false,
    },
    ecosystem = {
        no_update_news = true,
        no_donation_nag = true,
    },
    xwayland = {
        enabled = false,
    },
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        background_color = "rgb(23272e)",
    },
})

hl.on("hyprland.start", function()
    hl.exec_cmd("sh -c '/usr/local/bin/rime-greeter; hyprctl dispatch \"hl.dsp.exit()\"'")
end)
