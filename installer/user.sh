#!/usr/bin/env bash
# Sourced by desktop.sh. Only the user's files are journalled here.
# Each replacement has a preimage, an expected postimage and a destination.
# Python's bytecode caches are not edits: the shell's helpers leave them
# beside themselves when they run.
same() {
    [[ ! -L $1 && ! -L $2 ]] && diff -qr --no-dereference -x __pycache__ "$1" "$2" >/dev/null 2>&1
}
# Trees the shell rewrites itself, so a difference there is no edit of yours:
# the icon theme, recoloured for the accent (icons/build.py) and again a
# moment after every start. They are replaced and rolled back as they are.
rewritten() { [[ $1 == "${XDG_DATA_HOME:-$HOME/.local/share}/icons/Voidline" ]]; }
publish() {
    local src=$1 dest=$2 key item prev
    [[ $dest == /* && $dest != *$'\n'* && ! -L $dest ]] || die "Review symlink or invalid path: $dest"
    same "$src" "$dest" && return 0
    key=$(printf '%s' "$dest" | sha256sum | cut -d' ' -f1)
    item=$txn/$key
    for prev in "$state"/runs/*/"$key"; do
        ! rewritten "$dest" || break
        [[ -f $prev/path ]] || continue
        if ! same "$prev/after" "$dest"; then
            warn "Preserving local edits to $dest. Compare $src and rerun after merging."
            return 1
        fi
        break
    done
    mkdir -p "$item" "$(dirname "$dest")"
    cp -a "$src" "$item/after"
    if [[ -e $dest ]]; then cp -a "$dest" "$item/before"; fi
    printf '%s\n' "$dest" > "$item/path"
    # Move the old tree aside on its own filesystem. A failed stage retains
    # the complete backup and a path to recover even after power loss.
    local temp
    temp=$(mktemp -d "$(dirname "$dest")/.voidline-stage.XXXXXXXX")
    printf '%s\n' "$temp" > "$item/temp"
    cp -a "$item/after" "$temp/new"
    if [[ -e $dest ]]; then mv "$dest" "$temp/old"; fi
    mv "$temp/new" "$dest"
    rm -rf -- "$temp"
    say "Installed $dest"
}
rollback() {
    local run item dest saved failed=0
    for run in "$state"/runs/*; do
        [[ -d $run ]] || continue
        # Check the whole revision before removing an include's target.
        for item in "$run"/*; do
            [[ -f $item/path ]] || continue
            IFS= read -r dest < "$item/path"
            if [[ -L $dest ]] || { [[ -e $dest ]] && ! rewritten "$dest" && ! same "$dest" "$item/after" && ! same "$dest" "$item/before"; }; then
                die "Edited, left alone: $dest. Compare $item/after first."
            fi
        done
        for item in "$run"/*; do
            [[ -f $item/path ]] || continue
            IFS= read -r dest < "$item/path"
            if [[ -L $dest ]] || { [[ -e $dest ]] && ! rewritten "$dest" && ! same "$dest" "$item/after"; }; then
                if [[ -e $item/before ]] && same "$dest" "$item/before"; then
                    mv "$item/path" "$item/reverted"
                    continue
                fi
                warn "Edited, left alone: $dest (backup $item)"
                failed=1
                continue
            fi
            if [[ -e $dest ]]; then
                saved=$(mktemp -d "$(dirname "$dest")/.voidline-revert.XXXXXXXX")
                mv "$dest" "$saved/current"
            else saved=""; fi
            if [[ -e $item/before ]]; then cp -a "$item/before" "$dest"; fi
            if [[ -n $saved ]]; then rm -rf -- "$saved"; fi
            mv "$item/path" "$item/reverted"
            say "Reverted $dest"
        done
        (( failed == 0 )) || die "Review edited files before rolling back older revisions."
        mkdir -p "$state/history"
        mv "$run" "$state/history/"
        [[ $action == --uninstall ]] || break
    done
    if ! compgen -G "$state/runs/*" >/dev/null; then rm -f -- "$state/session"; fi
    say "System packages, services, login and boot files retained. See docs/desktop.md."
}
stage_session() {
    local wm=$1 dir main hookfile generated line stock
    if [[ $wm == hyprland ]]; then
        dir=hypr; main=hyprland.lua; hookfile=voidline.lua; generated=voidline-settings.lua
        line=$hypr_line; stock=/usr/share/hypr/hyprland.lua
    else
        dir=niri; main=config.kdl; hookfile=voidline.kdl; generated=voidline-settings.kdl
        line=$niri_line; stock=/usr/share/doc/niri/default-config.kdl
    fi
    local target=$config/$dir stage=$work/$dir
    mkdir -p "$stage"
    if [[ -f $target/$main ]]; then
        cp "$target/$main" "$stage/$main"
    else
        [[ -r $stock ]] || die "Missing $stock. Install the selected session first."
        if [[ $wm == niri ]]; then
            # Stock Niri binds collide with Voidline's managed shortcuts.
            # A fresh session gets a minimal independent rescue binding.
            printf 'binds {\n    Mod+Ctrl+Return { spawn "ghostty"; }\n}\n' > "$stage/$main"
        else
            sed 's/local terminal *= *"[^"]*"/local terminal = "ghostty"/' "$stock" > "$stage/$main"
        fi
    fi
    if ! grep -Fxq "$line" "$stage/$main"; then
        if grep -Eq '^[[:space:]]*(require.*voidline|include.*voidline\.kdl)' "$stage/$main"; then
            die "Review existing Voidline include in $target/$main before merging."
        fi
        printf '\n%s\n' "$line" >> "$stage/$main"
    fi
    cp "$here/config/$dir/$hookfile" "$stage/$hookfile"
    if [[ -f $target/$generated ]]; then cp "$target/$generated" "$stage/$generated"
    else : > "$stage/$generated"; fi
    if [[ $wm == niri ]]; then
        niri validate -c "$stage/$main" || die "Niri rejected the staged config. Check custom includes and duplicate binds."
    else
        XDG_CONFIG_HOME=$work Hyprland --verify-config -c "$stage/$main" || die "Hyprland validation failed. Check custom includes."
    fi
    [[ -s /usr/share/wayland-sessions/$wm.desktop ]] || die "Missing Wayland session for $wm"
    [[ -s /usr/share/xdg-desktop-portal/$wm-portals.conf || -s $config/xdg-desktop-portal/$wm-portals.conf ]] || die "Missing portal preferences for $wm"
}
apply_user() {
    local wm dir main hookfile generated f
    work=$(mktemp -d)
    trap 'rm -rf -- "$work"; if [[ ${paused:-no} == yes ]]; then qs -p "$shell_dir" ipc call shell resumeReload >/dev/null 2>&1 || :; fi' EXIT
    for wm in "${sessions[@]}"; do stage_session "$wm"; done
    cp -a "$here/shell" "$work/shell"
    find "$work/shell" -name __pycache__ -type d -prune -exec rm -rf {} +
    chmod +x "$work/shell/"*.sh
    printf '%s\n' "$here" > "$work/shell/source.txt"
    if [[ -f $here/build.txt ]]; then cp "$here/build.txt" "$work/shell/"; fi
    [[ -s $work/shell/shell.qml && -x $work/shell/start.sh ]] || die "Incomplete shell tree"
    [[ $shell_dir != *[\"\`\$%\\]* ]] || die "Unsupported desktop entry path"
    printf '[Desktop Entry]\nType=Application\nName=Voidline Settings\nExec=qs -p "%s" ipc call shell settings\nIcon=voidline-settings\nCategories=Settings;\n' "$shell_dir" > "$work/voidline-settings.desktop"
    mkdir -p "$state/runs"
    if [[ -n ${WAYLAND_DISPLAY:-} && -e $shell_dir/shell.qml ]] && qs -p "$shell_dir" ipc call shell pauseReload >/dev/null 2>&1; then
        paused=yes
    fi
    # Negative timestamp sorts newest first with LC_ALL=C.
    txn=$(mktemp -d "$state/runs/$((8999999999999999999-$(date +%s%N))).XXXXXXXX")
    printf '%s\n' "$choice" > "$work/session"
    publish "$work/session" "$state/session"
    publish "$work/shell" "$shell_dir"
    publish "$work/voidline-settings.desktop" "$data/applications/voidline-settings.desktop"
    for wm in "${sessions[@]}"; do
        if [[ $wm == hyprland ]]; then dir=hypr; main=hyprland.lua; hookfile=voidline.lua; generated=voidline-settings.lua
        else dir=niri; main=config.kdl; hookfile=voidline.kdl; generated=voidline-settings.kdl; fi
        # The generated settings are runtime data and survive uninstall.
        if [[ ! -e $config/$dir/$generated ]]; then install -Dm644 "$work/$dir/$generated" "$config/$dir/$generated"; fi
        publish "$work/$dir/$hookfile" "$config/$dir/$hookfile"
        publish "$work/$dir/$main" "$config/$dir/$main"
    done
    # The zsh prompt in the shell's colours, for Oh My Zsh. Oh My Zsh itself is
    # not fetched here; a ~/.zshrc is only written where there is none.
    local omz=${ZSH:-$HOME/.oh-my-zsh}
    if [[ -d $omz/custom ]]; then
        publish "$here/config/zsh/voidline.zsh-theme" "${ZSH_CUSTOM:-$omz/custom}/themes/voidline.zsh-theme"
        [[ -e $HOME/.zshrc ]] || publish "$here/config/zsh/zshrc" "$HOME/.zshrc"
    fi
    # Thunar: Voidline's right-click entries (the same scripts as for Files),
    # unless you have custom actions of your own.
    publish "$here/assets/nautilus/scripts" "$data/voidline/file-actions"
    # Thunar writes a stock file with only "Open Terminal Here" on first
    # start; that one is replaced, anything else is yours.
    if [[ ! -e $config/Thunar/uca.xml ]] || { grep -c '<unique-id>' "$config/Thunar/uca.xml" | grep -qx 1 && grep -q 'exo-open --working-directory %f --launch TerminalEmulator' "$config/Thunar/uca.xml"; }; then
        mkdir -p "$work/thunar"
        sed "s|@ACTIONS@|$data/voidline/file-actions|g" "$here/config/thunar/uca.xml" > "$work/thunar/uca.xml"
        publish "$work/thunar/uca.xml" "$config/Thunar/uca.xml"
    fi
    # Thunar without the old menu bar (its menu button takes its place),
    # unless you chose otherwise.
    # Also, once: no frames around thumbnails, folders first, larger side
    # pane icons, thumbnails for every file, and the location as path buttons.
    if command -v xfconf-query >/dev/null; then
        local prop type value
        while read -r prop type value; do
            xfconf-query -c thunar -p "$prop" >/dev/null 2>&1 ||
                xfconf-query -c thunar -p "$prop" -n -t "$type" -s "$value" || :
        done <<'EOF'
/last-menubar-visible bool false
/misc-thumbnail-draw-frames bool false
/misc-folders-first bool true
/shortcuts-icon-size string THUNAR_ICON_SIZE_24
/tree-icon-size string THUNAR_ICON_SIZE_16
/misc-thumbnail-mode string THUNAR_THUMBNAIL_MODE_ALWAYS
/last-location-bar string ThunarLocationButtons
/misc-full-path-in-tab-title bool false
/misc-show-delete-action bool true
EOF
    fi
    # Thunar opens folders (and Super+E) when no file manager is chosen yet,
    # or the chosen one is gone. Settings > Default apps changes it.
    if command -v thunar >/dev/null && command -v xdg-mime >/dev/null; then
        local fm; fm=$(xdg-mime query default inode/directory 2>/dev/null || :)
        if [[ -z $fm || ! ( -e /usr/share/applications/$fm || -e ${XDG_DATA_HOME:-$HOME/.local/share}/applications/$fm ) ]]; then
            xdg-mime default thunar.desktop inode/directory || :
        fi
    fi
    # fastfetch in Voidline's look, unless there is a config of your own.
    if [[ ! -e $config/fastfetch/config.jsonc && ! -e $config/fastfetch/config.json ]]; then
        publish "$here/config/fastfetch" "$config/fastfetch"
    fi
    for f in "$here"/assets/wallpapers/{16x9,16x10,live}/*; do
        [[ -e $f ]] || continue
        local dest=$data/voidline/wallpapers/${f#*assets/wallpapers/}
        [[ -e $dest ]] || publish "$f" "$dest"
    done
    local pointer=$work/Voidline real aliases a
    mkdir -p "$pointer"
    cp -R "$here"/assets/{cursors,icons}/Voidline/. "$pointer/"
    while read -r real aliases; do
        [[ -z $real || $real == \#* ]] && continue
        for a in $aliases; do ln -sf "$real" "$pointer/cursors/$a"; done
    done < "$here/assets/cursors/aliases.txt"
    while read -r dir real aliases; do
        [[ -z $dir ]] && continue
        for a in $aliases; do ln -sf "$real" "$pointer/$dir/$a"; done
    done < "$here/assets/icons/Voidline/aliases.txt"
    publish "$pointer" "$data/icons/Voidline"
    # Voidline's pointer and icons from the first login on: the shell, GTK apps
    # and the window manager read the choice from gsettings, X11 apps from
    # ~/.icons/default. Only while the stock ones are set; Settings > Apps &
    # startup changes them later.
    if command -v gsettings >/dev/null && gsettings list-keys org.gnome.desktop.interface >/dev/null 2>&1; then
        local key now
        for key in icon-theme cursor-theme; do
            now=$(gsettings get org.gnome.desktop.interface "$key" 2>/dev/null | tr -d "'")
            case $now in ''|Adwaita|default|hicolor) gsettings set org.gnome.desktop.interface "$key" Voidline 2>/dev/null || warn "Could not set the $key to Voidline" ;; esac
        done
    fi
    if [[ ! -e $HOME/.icons/default/index.theme ]]; then
        mkdir -p "$work/xcursor"
        printf '[Icon Theme]\nName=Default\nComment=Written by Voidline (Settings > Apps & startup)\nInherits=Voidline\n' > "$work/xcursor/index.theme"
        publish "$work/xcursor/index.theme" "$HOME/.icons/default/index.theme"
    fi
    if ! compgen -G "$txn/*/path" >/dev/null; then rmdir "$txn"; fi
    say "User setup complete. Recovery journal: $state/runs"
}
