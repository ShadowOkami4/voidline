#!/usr/bin/env bash
# Sourced by install.sh and installer/desktop.sh: the parts of Voidline that
# are built from source (Rust) and the portal settings for screen sharing and
# remote control. Each is optional; the shell works without them.
# Needs: here, config, shell_dir, say, warn.

build_portal() {
    portal_bin=""
    [[ -z ${VOIDLINE_NO_BUILD:-} ]] || return 0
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

}

hypr_portals() {
    # Screen sharing asks through Voidline's own dialog. The portal reads
    # this from xdph.conf; a picker you set there yourself is left alone.
    chmod +x "$shell_dir/share-picker.sh"
    xdph=$config/hypr/xdph.conf
    mkdir -p "$config/hypr"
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
}

build_helper() {
    [[ -z ${VOIDLINE_NO_BUILD:-} ]] || return 0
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

}

build_daemon() {
    [[ -z ${VOIDLINE_NO_BUILD:-} ]] || return 0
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

}

build_rlwe() {
    [[ -z ${VOIDLINE_NO_BUILD:-} ]] || return 0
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

}
