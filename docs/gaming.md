# Games settings

Game mode has three choices. Off preserves the normal desktop effects. Always on keeps game mode active. Fullscreen app stays active while any non-minimized fullscreen window exists, even after focus changes, so switching to another app does not make the compositor rewrite gaming settings mid-session. It turns off when all fullscreen windows leave fullscreen or close. This includes fullscreen videos. Maximized windows do not activate it. If a game gets moved out of fullscreen, refocus it and press Super+Shift+F11 to reapply fullscreen. Existing enabled game mode settings remain Always on until another choice is selected.

Voidline game mode controls desktop effects, live wallpapers and notification popups.

Still widgets during fullscreen apps (on by default, below game mode in Games) works on its own, whatever game mode is set to: while any fullscreen window is open, desktop widgets on every screen stop their animations and live effects (glass following the wallpaper, shaders, clock and progress updates). Glass that the Wallpaper Engine renderer draws for them stays, since it costs the shell nothing. Feral GameMode is a separate optional tool selected in the launch option generator.

Hyprland's VRR control is under Display as Variable refresh rate (FreeSync / G-Sync). It still requires a compatible display and driver. Niri's output VRR configuration remains managed through the compositor configuration.

Games checks native commands for GameMode, MangoHud and Gamescope, and Vulkan layer manifests for LSFG-VK. Reopening Games or pressing Check again refreshes detection. These checks report installed files, not successful game compatibility.

LSFG-VK 2 requires your own Lossless Scaling installation with Steam's lsfg-vk branch. Voidline checks Steam library folders, the LSFG configuration and an optional manually entered DLL path. It does not purchase, install or modify Lossless Scaling.

The launch generator supports GameMode, MangoHud, fullscreen Gamescope and LSFG-VK 2 with 2×, 3× or 4× frame generation. It uses LSFGVK_ENV and a quoted DLL path without changing existing LSFG profiles. Copy the output into the game's Steam launch options. Flatpak Steam requires the relevant tools and DLL to be accessible inside its sandbox. Legacy LSFG-VK is detected but must be upgraded for this generator.

References for the LSFG-VK 2 format and DLL requirement:
- https://lsfg-vk.dev/docs/configuration/environment-variables/
- https://lsfg-vk.dev/docs/configuration/configuration-options/
