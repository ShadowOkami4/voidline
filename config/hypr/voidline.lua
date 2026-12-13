-- Voidline integration for Hyprland (Lua config, 0.55+).
-- Loaded from hyprland.lua with:  require("voidline")
-- Everything here is safe to edit; the installer never overwrites your own
-- hyprland.lua, it only adds the require line.

-- Start the shell with the session.
hl.on("hyprland.start", function()
    hl.exec_cmd([[sh "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline/start.sh"]])
end)

-- If the shell ever stops while the screen is locked, a restarted shell may
-- take the lock over again instead of leaving the session stuck.
hl.config({ misc = { allow_session_lock_restore = true } })

-- While the shell starts, show a plain dark colour instead of Hyprland's logo
-- and mascot wallpapers. voidline-settings.lua sets it to the theme's colour.
hl.config({ misc = { disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0, background_color = 0xff141218 } })

-- Sharp apps on scaled screens (above 100 %). X11 apps such as Steam would be
-- drawn small and blown up by Hyprland, which blurs text and pictures; they
-- are now drawn at the screen's real pixels and told the scale themselves
-- (Steam through STEAM_FORCE_DESKTOPUI_SCALING, which voidline-settings.lua
-- sets with the screens). Electron and Chromium apps run on Wayland directly.
hl.config({ xwayland = { force_zero_scaling = true } })
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")

-- Gaps, borders, input and Voidline's keyboard shortcuts come from Voidline
-- Settings (Keyboard shortcuts page).
pcall(require, "voidline-settings")

hl.window_rule({
    name = "voidline-welcome",
    match = { title = "Welcome to Voidline" },
    float = 1,
    size = { 760, 720 },
    center = 1,
})

-- Voidline Settings opens as a centred floating window.
hl.window_rule({
    name = "voidline-settings",
    match = { title = "Voidline Settings" },
    float = 1,
    size = { 1080, 760 },
    center = 1,
})
