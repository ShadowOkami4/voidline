#!/usr/bin/env bash
# Voidline installer. Run as your normal user (never with sudo):
#
#   ./install.sh --setup         guided desktop setup
#   ./install.sh --dry-run both  read-only plan for both sessions
#   ./install.sh --install-deps  also install missing packages with pacman (asks for sudo)
#   ./install.sh --sddm          install the Voidline login screen theme (asks for sudo)
#   ./install.sh --plymouth      activate the splash on supported linux-zen GRUB setups
#   ./install.sh --uninstall     remove Voidline and the lines it added
#
# It never replaces your compositor config. It copies one Voidline file next to
# it and adds a single include line, after making a backup.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
config=${XDG_CONFIG_HOME:-$HOME/.config}
shell_dir=$config/quickshell/voidline
stamp=$(date +%Y%m%d-%H%M%S)

say()  { printf '\033[1;35m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

[[ $EUID -ne 0 ]] || die "Run this as your normal user, not with sudo."

hypr_main=$config/hypr/hyprland.lua
hypr_line='require("voidline")'
niri_main=$config/niri/config.kdl
niri_line='include "voidline.kdl"'

state=${XDG_STATE_HOME:-$HOME/.local/state}/voidline/installer
case ${1:-} in
    --setup|--dry-run|--rollback|--help)
        # shellcheck source=installer/desktop.sh
        source "$here/installer/desktop.sh"
        exit 0 ;;
    --refresh|--uninstall)
        if [[ -f $state/session || ( $1 == --uninstall && -d $state/history ) ]]; then
            # shellcheck source=installer/desktop.sh
            source "$here/installer/desktop.sh"
            exit 0
        fi ;;
    '') if [[ -t 0 && ! -e $shell_dir ]]; then exec bash "$here/install.sh" --setup; fi
        if [[ -f $state/session ]]; then exec bash "$here/install.sh" --refresh; fi ;;
    --sddm|--plymouth|--install-deps) ;;
    *) die "Unknown option. See --help." ;;
esac

required=(quickshell python ttf-material-symbols-variable)
recommended=(ghostty cups avahi inter-font papirus-icon-theme brightnessctl networkmanager bluez bluez-utils upower pipewire wireplumber
    libnotify grim slurp python-gobject python-cairo gtk4-layer-shell wl-clipboard cliphist wf-recorder swappy gammastep pacman-contrib wtype
    xdg-desktop-portal xdg-desktop-portal-gtk gnome-keyring fwupd zsh zsh-autosuggestions zsh-syntax-highlighting zsh-completions fastfetch thunar tumbler ffmpegthumbnailer
    gst-plugins-base gst-plugins-good gst-plugins-bad webkitgtk-6.0)
# Screen sharing and file dialogs for apps need the portal of the compositor in use.
command -v Hyprland >/dev/null && recommended+=(xdg-desktop-portal-hyprland hyprsunset)
command -v niri >/dev/null && recommended+=(xdg-desktop-portal-gnome xwayland-satellite)

missing() { local out=(); for p in "$@"; do pacman -Qq "$p" &>/dev/null || out+=("$p"); done; echo "${out[*]}"; }

unhook() { # file line
    [[ -f $1 ]] && grep -qxF "$2" "$1" || return 0
    cp "$1" "$1.voidline-bak-$stamp"
    grep -vxF "$2" "$1.voidline-bak-$stamp" > "$1" || true
    say "Removed Voidline line from $1"
}

hook() { # file line
    grep -qxF "$2" "$1" && return 0
    cp "$1" "$1.voidline-bak-$stamp"
    printf '\n%s\n' "$2" >> "$1"
    say "Added '$2' to $1 (backup: $(basename "$1").voidline-bak-$stamp)"
}

if [[ ${1:-} == --uninstall ]]; then
    unhook "$hypr_main" "$hypr_line"
    unhook "$niri_main" "$niri_line"
    rm -f "$config/hypr/voidline.lua" "$config/niri/voidline.kdl" "$config/hypr/voidline-settings.lua" "$config/niri/voidline-settings.kdl" "$HOME/.local/bin/voidlinectl" "${XDG_DATA_HOME:-$HOME/.local/share}/applications/voidline-settings.desktop"
    rm -rf "$shell_dir" "${XDG_DATA_HOME:-$HOME/.local/share}/icons/Voidline"
    # Screen sharing: the picker block points into the shell folder that is now
    # gone, so the portal would fail. Only Voidline's own block is removed.
    xdph=$config/hypr/xdph.conf
    if grep -qsF "$shell_dir/share-picker.sh" "$xdph"; then
        cp "$xdph" "$xdph.voidline-bak-$stamp"
        awk -v pick="$shell_dir/share-picker.sh" '
            mark == 1 && /^screencopy \{$/ { buf = $0; mark = 2; next }
            mark == 1 { print note; mark = 0 }
            mark == 2 { buf = buf "\n" $0; if ($0 ~ /^\}$/) { if (!index(buf, pick)) print buf; mark = 0 }; next }
            /^# Added by Voidline: / { note = $0; mark = 1; next }
            { print }
            END { if (mark == 1) print note; if (mark == 2) print buf }
        ' "$xdph.voidline-bak-$stamp" > "$xdph"
        grep -q '[^[:space:]]' "$xdph" || rm -f "$xdph"
        systemctl --user try-restart xdg-desktop-portal-hyprland.service >/dev/null 2>&1 || true
        say "Screen sharing uses the portal's own picker again ($xdph)"
    fi
    # The portal choice and dark luminous dialogs, only if Voidline wrote them.
    portals=$config/xdg-desktop-portal/hyprland-portals.conf
    if [[ $(head -n1 "$portals" 2>/dev/null) == "# Added by Voidline"* ]]; then
        rm -f "$portals"
        systemctl --user try-restart xdg-desktop-portal.service >/dev/null 2>&1 || true
        say "Removed $portals"
    fi
    # luminous asks on its own again once Voidline's portal is gone.
    luminous=$config/xdg-desktop-portal-luminous/config.toml
    if [[ -f $luminous ]] && [[ $(grep -cv '^#\|^color_scheme = "dark"$\|^remote_permission_check' "$luminous") -eq 0 ]]; then
        rm -f "$luminous"
        systemctl --user try-restart xdg-desktop-portal-luminous.service >/dev/null 2>&1 || true
    fi
    data=${XDG_DATA_HOME:-$HOME/.local/share}
    rm -f "$HOME/.local/bin/voidline-portal" "$data/xdg-desktop-portal/portals/voidline.portal" "$data/dbus-1/services/org.freedesktop.impl.portal.desktop.voidline.service"
    # voidlined, the background service: the shell falls back to its own programs.
    systemctl --user disable --now voidlined.socket voidlined.service >/dev/null 2>&1 || true
    rm -f "$config/systemd/user/voidlined.socket" "$config/systemd/user/voidlined.service" "$HOME/.local/bin/voidlined"
    systemctl --user daemon-reload >/dev/null 2>&1 || true
    # The Files (Nautilus) right-click entries.
    rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/nautilus-python/extensions/voidline.py"
    for f in "$here"/assets/nautilus/scripts/*; do rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/nautilus/scripts/$(basename "$f")"; done
    [[ -f /etc/sddm.conf.d/voidline.conf ]] && warn "The login screen theme stays; remove it with: sudo rm -r /etc/sddm.conf.d/voidline.conf /usr/share/sddm/themes/voidline"
    [[ -d /usr/share/plymouth/themes/voidline ]] && warn "Plymouth assets retained. Review docs/desktop.md before changing boot settings."
    say "Voidline removed. Your settings in $config/voidline and the wallpapers in ${XDG_DATA_HOME:-$HOME/.local/share}/voidline were kept."
    exit 0
fi

if [[ ${1:-} == --plymouth ]]; then
    command -v plymouth-set-default-theme >/dev/null || die "Plymouth is not installed (sudo pacman -S plymouth)."
    say "Activating the Voidline splash for the running linux-zen GRUB installation (needs sudo)"
    sudo bash "$here/installer/boot.sh" plymouth-zen
    exit 0
fi

if [[ ${1:-} == --sddm ]]; then
    command -v sddm >/dev/null || die "SDDM is not installed."
    say "Installing the login screen theme (needs sudo)"
    if diff -qr "$here/sddm/voidline" /usr/share/sddm/themes/voidline >/dev/null 2>&1 &&
        printf '[Theme]\nCurrent=voidline\n' | cmp -s - /etc/sddm.conf.d/voidline.conf; then
        say "Login theme already installed."
        exit 0
    fi
    [[ ! -L /etc/sddm.conf.d/voidline.conf && ! -L /usr/share/sddm/themes/voidline ]] || die "Review existing SDDM symlinks."
    sudo mkdir -p /usr/share/sddm/themes /etc/sddm.conf.d
    if [[ -e /usr/share/sddm/themes/voidline ]]; then sudo mv /usr/share/sddm/themes/voidline "/usr/share/sddm/themes/voidline.bak-$stamp"; fi
    if [[ -e /etc/sddm.conf.d/voidline.conf ]]; then sudo cp -a /etc/sddm.conf.d/voidline.conf "/etc/sddm.conf.d/voidline.conf.bak-$stamp"; fi
    sudo cp -R "$here/sddm/voidline" /usr/share/sddm/themes/voidline
    # It draws its own background; no wallpaper is copied in.
    printf '[Theme]\nCurrent=voidline\n' | sudo tee /etc/sddm.conf.d/voidline.conf >/dev/null
    say "Done. You see it at the next login. Remove /etc/sddm.conf.d/voidline.conf to go back."
    exit 0
fi

command -v pacman >/dev/null || die "Voidline currently supports Arch Linux (pacman not found)."

# --- packages -----------------------------------------------------------------
need=$(missing "${required[@]}")
want=$(missing "${recommended[@]}")
if [[ ${1:-} == --install-deps ]]; then
    if [[ -n "$need$want" ]]; then
        say "Installing: $need $want"
        # shellcheck disable=SC2086
        sudo pacman -Syu --needed $need $want
    fi
elif [[ -n $need ]]; then
    die "Missing required packages: $need  (re-run with --install-deps)"
elif [[ -n $want ]]; then
    warn "Optional packages not installed (some features stay hidden): $want"
fi

# --- shell --------------------------------------------------------------------
# Pause the file watcher only for the replacement. Older builds have no
# watcher enabled and do not implement this IPC method.
if [[ -n ${WAYLAND_DISPLAY:-} ]] && qs -p "$shell_dir" ipc call shell pauseReload >/dev/null 2>&1; then
    trap 'qs -p "$shell_dir" ipc call shell resumeReload >/dev/null 2>&1 || true' EXIT
fi
if [[ -e $shell_dir ]]; then
    mv "$shell_dir" "$shell_dir.bak-$stamp"
    say "Existing shell moved to $shell_dir.bak-$stamp"
    # Retain backups until the user explicitly removes them.
fi
mkdir -p "$(dirname "$shell_dir")"
cp -R "$here/shell" "$shell_dir"
# Settings > About updates Voidline from this folder when it is a git checkout.
printf '%s\n' "$here" > "$shell_dir/source.txt"
# Installed as a pacman package: build.txt names the package version, so
# Settings > About can tell when pacman brought a newer one.
[[ -f $here/build.txt ]] && cp "$here/build.txt" "$shell_dir/build.txt"
chmod +x "$shell_dir/update.sh"
say "Shell installed to $shell_dir"

# --- wallpapers ---------------------------------------------------------------
papers=${XDG_DATA_HOME:-$HOME/.local/share}/voidline/wallpapers
mkdir -p "$papers"
for shape in 16x9 16x10; do
    mkdir -p "$papers/$shape"
    cp "$here"/assets/wallpapers/$shape/*.png "$papers/$shape/"
done
# Live wallpapers (QML packages); yours in the same folder are left alone.
mkdir -p "$papers/live"
cp -R "$here"/assets/wallpapers/live/. "$papers/live/"
say "Wallpapers copied to $papers"

# --- mouse pointer ------------------------------------------------------------
# The Voidline pointer theme; pick it in Settings > Apps & startup > Mouse pointer.
pointer=${XDG_DATA_HOME:-$HOME/.local/share}/icons/Voidline
rm -rf "$pointer"
mkdir -p "$pointer"
cp -R "$here"/assets/cursors/Voidline/. "$pointer/"
while read -r real aliases; do
    [[ -z $real || $real == \#* ]] && continue
    for a in $aliases; do ln -sf "$real" "$pointer/cursors/$a"; done
done < "$here/assets/cursors/aliases.txt"
# Icons live in the same theme folder, so "Voidline" is one theme for both.
cp -R "$here"/assets/icons/Voidline/. "$pointer/"
while read -r dir real aliases; do
    [[ -z $dir ]] && continue
    for a in $aliases; do ln -sf "$real" "$pointer/$dir/$a"; done
done < "$here/assets/icons/Voidline/aliases.txt"
command -v gtk-update-icon-cache >/dev/null && gtk-update-icon-cache -q -f "$pointer" 2>/dev/null || true
say "Mouse pointer and icon theme installed to $pointer"

# --- Files (Nautilus): right-click menu ----------------------------------------
# With nautilus-python there is one "Voidline" entry in the menu. Without it
# the same things go under "Scripts". Never both: the menu is long enough.
if command -v nautilus >/dev/null; then
    scripts=${XDG_DATA_HOME:-$HOME/.local/share}/nautilus/scripts
    ext=${XDG_DATA_HOME:-$HOME/.local/share}/nautilus-python/extensions
    if pacman -Q nautilus-python >/dev/null 2>&1; then
        mkdir -p "$ext"
        cp "$here"/assets/nautilus/extensions/voidline.py "$ext/"
        for f in "$here"/assets/nautilus/scripts/*; do rm -f "$scripts/$(basename "$f")"; done
        say "Files: added \"Voidline\" to the right-click menu (restart Files with: nautilus -q)"
    else
        mkdir -p "$scripts"
        cp "$here"/assets/nautilus/scripts/* "$scripts/"
        chmod +x "$scripts"/*
        rm -f "$ext/voidline.py"
        say "Files: added Scripts > Set as Voidline wallpaper, Open terminal here, Copy path, Open with…"
    fi
fi

# --- launcher entry for Settings ------------------------------------------------
apps=${XDG_DATA_HOME:-$HOME/.local/share}/applications
mkdir -p "$apps"
cat > "$apps/voidline-settings.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Voidline Settings
Comment=Appearance, style and wallpaper of the Voidline shell
Exec=qs -p "$shell_dir" ipc call shell settings
Icon=voidline-settings
Categories=Settings;
EOF

# --- remote control: Voidline's own question --------------------------------------
# voidline-portal stands in front of xdg-desktop-portal-luminous and asks in
# Voidline's dialog before an app (KDE Connect, RustDesk) may control the
# computer. Needs luminous; the package ships it in /usr.
portal_bin=""
if [[ -f /usr/share/xdg-desktop-portal/portals/luminous.portal ]]; then
    if [[ -f $here/build.txt ]]; then
        [[ -x /usr/bin/voidline-portal ]] && portal_bin=/usr/bin/voidline-portal
    elif command -v cargo >/dev/null; then
        say "Building voidline-portal (Voidline's question before remote control)"
        if cargo build --release --manifest-path "$here/portal/Cargo.toml" --quiet; then
            install -Dm755 "$here/portal/target/release/voidline-portal" "$HOME/.local/bin/voidline-portal"
            data=${XDG_DATA_HOME:-$HOME/.local/share}
            install -Dm644 "$here/portal/voidline.portal" "$data/xdg-desktop-portal/portals/voidline.portal"
            mkdir -p "$data/dbus-1/services"
            printf '[D-BUS Service]\nName=org.freedesktop.impl.portal.desktop.voidline\nExec=%s\n' "$HOME/.local/bin/voidline-portal" \
                > "$data/dbus-1/services/org.freedesktop.impl.portal.desktop.voidline.service"
            busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig >/dev/null 2>&1 || true
            portal_bin=$HOME/.local/bin/voidline-portal
        else
            warn "voidline-portal did not build; remote control keeps luminous's own question."
        fi
    fi
fi

# --- compositors --------------------------------------------------------------
found=0
if command -v Hyprland >/dev/null || command -v hyprland >/dev/null; then
    found=1
    if [[ -f $hypr_main ]]; then
        cp "$here/config/hypr/voidline.lua" "$config/hypr/voidline.lua"
        # Filled in by the shell from Voidline Settings.
        [[ -f $config/hypr/voidline-settings.lua ]] || echo "-- Generated by Voidline Settings." > "$config/hypr/voidline-settings.lua"
        hook "$hypr_main" "$hypr_line"
        # Screen sharing asks through Voidline's own dialog. The portal reads
        # this from xdph.conf; a picker you set there yourself is left alone.
        chmod +x "$shell_dir/share-picker.sh"
        xdph=$config/hypr/xdph.conf
        if ! grep -qs "custom_picker_binary" "$xdph"; then
            printf '\n# Added by Voidline: its own "what do you want to share?" dialog.\nscreencopy {\n    custom_picker_binary = %s\n}\n' "$shell_dir/share-picker.sh" >> "$xdph"
            systemctl --user try-restart xdg-desktop-portal-hyprland.service >/dev/null 2>&1 || true
            say "Screen sharing now asks through Voidline ($xdph)"
        fi
        # Remote control (RustDesk and others) needs a RemoteDesktop portal,
        # which the Hyprland one does not have. With luminous installed, it
        # takes screen sharing and remote control; a choice you made is kept.
        # With voidline-portal, the calls go through it first (Voidline asks),
        # then on to luminous. A file Voidline wrote earlier is brought up to
        # date; one you wrote yourself is left alone.
        portals=$config/xdg-desktop-portal/hyprland-portals.conf
        if [[ -f /usr/share/xdg-desktop-portal/portals/luminous.portal ]] && { [[ ! -f $portals ]] || [[ $(head -n1 "$portals") == "# Added by Voidline"* ]]; }; then
            impl=luminous; [[ -n $portal_bin ]] && impl=voidline
            mkdir -p "$(dirname "$portals")"
            printf '# Added by Voidline: remote control (RustDesk, KDE Connect) through %s.\n[preferred]\ndefault=hyprland;gtk\norg.freedesktop.impl.portal.ScreenCast=%s\norg.freedesktop.impl.portal.RemoteDesktop=%s\norg.freedesktop.impl.portal.Clipboard=%s\n' \
                "$([[ $impl == voidline ]] && echo "Voidline's question, then luminous" || echo luminous)" "$impl" "$impl" "$impl" > "$portals"
            systemctl --user try-restart xdg-desktop-portal.service >/dev/null 2>&1 || true
            say "Remote control goes through $impl ($portals)"
        fi
        # luminous's dialogs dark, like the rest of Voidline. Its own remote
        # question is switched off only while Voidline's portal asks instead.
        luminous=$config/xdg-desktop-portal-luminous/config.toml
        if [[ -f /usr/share/xdg-desktop-portal/portals/luminous.portal ]] && { [[ ! -f $luminous ]] || { grep -q '^color_scheme = "dark"$' "$luminous" && [[ $(grep -cv '^#\|^color_scheme = "dark"$\|^remote_permission_check' "$luminous") -eq 0 ]]; }; }; then
            mkdir -p "$(dirname "$luminous")"
            if [[ -n $portal_bin && $(grep -c '=voidline$' "$portals" 2>/dev/null) -gt 0 ]]; then
                printf 'color_scheme = "dark"\n# Voidline asks first (voidline-portal), so luminous does not ask again.\nremote_permission_check = false\n' > "$luminous"
            else
                echo 'color_scheme = "dark"' > "$luminous"
            fi
            systemctl --user try-restart xdg-desktop-portal-luminous.service >/dev/null 2>&1 || true
        fi
    else
        warn "Hyprland found but $hypr_main does not exist (Voidline needs the Lua config, Hyprland 0.55+). Start Hyprland once, then re-run."
    fi
fi
if command -v niri >/dev/null; then
    found=1
    if [[ ! -f $niri_main && -f /usr/share/doc/niri/default-config.kdl ]]; then
        mkdir -p "$config/niri"
        cp /usr/share/doc/niri/default-config.kdl "$niri_main"
        say "Created $niri_main from Niri's default config"
    fi
    if [[ -f $niri_main ]]; then
        cp "$here/config/niri/voidline.kdl" "$config/niri/voidline.kdl"
        # Must exist before Niri reads the include; filled in by the shell.
        [[ -f $config/niri/voidline-settings.kdl ]] || echo "// Generated by Voidline Settings." > "$config/niri/voidline-settings.kdl"
        hook "$niri_main" "$niri_line"
        niri validate -c "$niri_main" >/dev/null 2>&1 || warn "niri reports a config problem: run 'niri validate'"
    fi
fi
[[ $found -eq 1 ]] || warn "No supported compositor found. Install hyprland or niri, then re-run."

# --- voidlinectl (optional) -----------------------------------------------------
if [[ -f $here/build.txt ]]; then
    : # the package ships voidlinectl in /usr/bin
elif command -v cargo >/dev/null; then
    say "Building voidlinectl"
    cargo build --release --manifest-path "$here/helper/Cargo.toml" --quiet
    install -Dm755 "$here/helper/target/release/voidlinectl" "$HOME/.local/bin/voidlinectl"
    say "voidlinectl installed to ~/.local/bin"
else
    warn "Rust not installed: skipping voidlinectl (optional; the shell works without it)."
fi

# --- voidlined (background service, optional) ------------------------------------
# One small service instead of a monitor program each (network, drives,
# devices, the session, system load). systemd starts it when the shell first
# connects. Without it the shell uses those programs, as before.
if [[ -f $here/build.txt ]]; then
    systemctl --user enable --now voidlined.socket >/dev/null 2>&1 \
        && say "voidlined (background service) enabled" \
        || warn "voidlined could not be enabled; the shell uses its own programs instead."
elif command -v cargo >/dev/null; then
    say "Building voidlined (background service)"
    if cargo build --release --manifest-path "$here/daemon/Cargo.toml" --quiet; then
        install -Dm755 "$here/daemon/target/release/voidlined" "$HOME/.local/bin/voidlined"
        units=$config/systemd/user
        install -Dm644 "$here/daemon/systemd/voidlined.socket" "$units/voidlined.socket"
        sed "s|^ExecStart=.*|ExecStart=$HOME/.local/bin/voidlined|" "$here/daemon/systemd/voidlined.service" > "$units/voidlined.service"
        systemctl --user daemon-reload >/dev/null 2>&1 || true
        systemctl --user enable --now voidlined.socket >/dev/null 2>&1 || warn "voidlined.socket could not be enabled"
        # A running service picks up the new build.
        systemctl --user try-restart voidlined.service >/dev/null 2>&1 || true
        say "voidlined installed to ~/.local/bin, started by systemd when the shell connects"
    else
        warn "voidlined did not build; the shell uses its own programs instead."
    fi
else
    warn "Rust not installed: skipping voidlined (optional; the shell uses its own programs instead)."
fi

# --- rl-wallpaper-engine (Wallpaper Engine scenes, optional) ---------------------
# Draws Wallpaper Engine scenes and web wallpapers behind the desktop, all
# screens that show the same one from one process; the shell starts it for
# those backgrounds. Web wallpapers need webkitgtk-6.0 and gtk4-layer-shell;
# without them only scenes are built.
# Its own repository (GPL-3.0-or-later), built from its latest main into
# ~/.local/bin. RLWE_SRC=DIR builds a local checkout instead (development).
# Without it, Wallpaper Engine backgrounds show their preview.
rlwe_repo=https://github.com/ShadowOkami4/rl-wallpaper-engine.git
if [[ -f $here/build.txt ]]; then
    : # the package ships rl-wallpaper-engine in /usr/bin
elif command -v cargo >/dev/null && command -v git >/dev/null && command -v cc >/dev/null; then
    rlwe_src=${RLWE_SRC:-${XDG_CACHE_HOME:-$HOME/.cache}/voidline/rl-wallpaper-engine}
    if [[ -z ${RLWE_SRC:-} ]]; then
        if [[ -d $rlwe_src/.git ]]; then
            git -C "$rlwe_src" pull --ff-only --quiet || warn "rl-wallpaper-engine: could not update, building the copy there is"
        else
            mkdir -p "$(dirname "$rlwe_src")"
            git clone --quiet --depth 1 "$rlwe_repo" "$rlwe_src" || warn "rl-wallpaper-engine: could not fetch $rlwe_repo"
        fi
    fi
    if [[ -f $rlwe_src/Cargo.toml ]]; then
        say "Building rl-wallpaper-engine (Wallpaper Engine scenes)"
        if pkg-config --exists webkitgtk-6.0 gtk4-layer-shell-0 2>/dev/null \
            && cargo build --release --manifest-path "$rlwe_src/Cargo.toml" --quiet; then
            install -Dm755 "$rlwe_src/target/release/rl-wallpaper-engine" "$HOME/.local/bin/rl-wallpaper-engine"
            install -Dm755 "$rlwe_src/target/release/rl-wallpaper-engine-web" "$HOME/.local/bin/rl-wallpaper-engine-web"
            say "rl-wallpaper-engine installed to ~/.local/bin (scenes and web wallpapers)"
        elif cargo build --release --no-default-features --manifest-path "$rlwe_src/Cargo.toml" --quiet; then
            install -Dm755 "$rlwe_src/target/release/rl-wallpaper-engine" "$HOME/.local/bin/rl-wallpaper-engine"
            rm -f "$HOME/.local/bin/rl-wallpaper-engine-web"
            say "rl-wallpaper-engine installed to ~/.local/bin (scenes; web wallpapers need webkitgtk-6.0 and gtk4-layer-shell)"
        else
            warn "rl-wallpaper-engine did not build (it needs gstreamer with gst-plugins-base/-good/-bad, libpulse and dbus); Wallpaper Engine backgrounds show their preview."
        fi
    fi
else
    warn "Rust, git or a C compiler missing: skipping rl-wallpaper-engine (optional; Wallpaper Engine backgrounds show their preview)."
fi

# A running shell picks up the new files with a restart (it no longer
# reloads by itself while files are being replaced).
if [[ -n ${WAYLAND_DISPLAY:-} ]] && qs -p "$shell_dir" ipc show >/dev/null 2>&1; then
    setsid sh "$shell_dir/start.sh" >/dev/null 2>&1 < /dev/null &
    say "Restarted the running shell"
fi

say "Done. Log out and back in, or start it now with:  sh $shell_dir/start.sh"
say "Keys: Super+Space launcher, Super+A quick settings, Super+N minimise, Super+Shift+N restore, Super+Alt+S next style (change them in Settings > Keyboard shortcuts)"
