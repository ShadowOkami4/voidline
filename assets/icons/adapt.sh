#!/bin/sh
# Puts the apps' own logos into the Voidline icon shape.
#
# The Voidline theme has its own tiles for about 200 apps. For an app that
# is installed, its real logo says more than any drawing, so this makes a
# Voidline tile from it, on this computer only: a logo that fills its
# square (Discord, Ghostty) is cut to the Voidline shape, a logo with a
# shape of its own (Firefox, Steam, Obsidian) sits on a dark Voidline tile.
# Apps that are not installed keep the drawn tile; so do generic names.
#
#   sh adapt.sh [theme-dir]      default: ~/.local/share/icons/Voidline
#
# Needs ImageMagick (magick or convert) and, for SVG logos, rsvg-convert.
# Run again after installing apps; it only redoes what changed.
theme=${1:-${XDG_DATA_HOME:-$HOME/.local/share}/icons/Voidline}
apps="$theme/scalable/apps"
[ -d "$apps" ] && [ -f "$theme/aliases.txt" ] || { echo "no Voidline theme in $theme" >&2; exit 1; }
if command -v magick >/dev/null; then im=magick; elif command -v convert >/dev/null; then im=convert; else echo "needs ImageMagick" >&2; exit 1; fi
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT

# Where apps keep their own icons: biggest first, the theme's own never.
dirs="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor /usr/share/icons/hicolor /usr/local/share/icons/hicolor
${XDG_DATA_HOME:-$HOME/.local/share}/flatpak/exports/share/icons/hicolor /var/lib/flatpak/exports/share/icons/hicolor /usr/share/pixmaps"
own() {
    for d in $dirs; do
        [ -d "$d" ] || continue
        for f in "$d/scalable/apps/$1.svg" "$d/1024x1024/apps/$1.png" "$d/512x512/apps/$1.png" "$d/256x256/apps/$1.png" "$d/$1.svg" "$d/$1.png" \
                 "$d/192x192/apps/$1.png" "$d/128x128/apps/$1.png"; do
            [ -f "$f" ] && { echo "$f"; return 0; }
        done
    done
    return 1
}

# The Voidline shape at 256 px: 216 x 216 with round corners, a soft shadow.
S=256
# PNG32 everywhere: ImageMagick would otherwise save a grey tile as a grey
# picture, and every logo put on it would lose its colour.
$im -size ${S}x${S} xc:none -fill white -draw "roundrectangle 20,16 235,231 68,68" "PNG32:$work/mask.png"
$im -size ${S}x${S} xc:none -fill "rgba(0,0,0,0.30)" -draw "roundrectangle 20,24 235,239 68,68" -blur 0x6 "PNG32:$work/shadow.png"
$im -size ${S}x${S} xc:none \( -size 216x216 gradient:"#3B3449"-"#1E1A28" \) -geometry +20+16 -composite "$work/mask.png" -compose DstIn -composite "PNG32:$work/back.png"
# Light rim along the top, as on the drawn tiles.
$im -size ${S}x${S} xc:none -fill none -stroke "rgba(255,255,255,0.16)" -strokewidth 3 -draw "roundrectangle 21,17 234,230 67,67" \
    \( -size ${S}x${S} xc:none -fill white -draw "rectangle 0,0 256,90" \) -compose DstIn -composite "PNG32:$work/rim.png"

stamp="$theme/.adapted"
touch "$stamp.new"
made=0
for f in "$apps"/*.svg "$apps"/*.png; do
    # Only the real files: the other names are links to them.
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    real=${f##*/}
    name=${real%.*}
    aliases=$(grep "^scalable/apps $name.svg " "$theme/aliases.txt" | cut -d' ' -f3-)
    # The app's own icon under its main name or any of the others.
    src=""
    for n in $name $(echo "$aliases" | sed 's/\.svg//g; s/\.png//g'); do
        src=$(own "$n") && break
    done
    [ -n "$src" ] || continue
    out="$apps/$name.png"
    echo "$name $src $(stat -c %Y "$src" 2>/dev/null)" >> "$stamp.new"
    grep -qxF "$name $src $(stat -c %Y "$src" 2>/dev/null)" "$stamp" 2>/dev/null && [ -f "$out" ] && continue

    case $src in
        *.svg) rsvg-convert -w 512 -h 512 -a "$src" -o "$work/raw.png" 2>/dev/null || continue ;;
        *) cp "$src" "$work/raw.png" ;;
    esac
    $im "$work/raw.png" -colorspace sRGB -background none -resize 512x512 "PNG32:$work/logo.png" || continue
    # Trim empty edges, then see how much of its square the logo covers.
    $im "$work/logo.png" -trim +repage "PNG32:$work/trim.png"
    side=$($im "$work/trim.png" -format "%[fx:max(w,h)]" info:)
    $im "$work/trim.png" -background none -gravity center -extent "${side}x${side}" "PNG32:$work/sq.png"
    cover=$($im "$work/sq.png" -alpha extract -format "%[fx:mean]" info: 2>/dev/null)
    if awk "BEGIN { exit !(${cover:-0} > 0.86) }"; then
        # Fills its square: becomes the tile itself.
        $im -size ${S}x${S} xc:none \( "$work/sq.png" -resize 216x216^ -gravity center -extent 216x216 +gravity \) -geometry +20+16 -composite \
            "$work/mask.png" -compose DstIn -composite "PNG32:$work/front.png"
        $im "$work/shadow.png" "$work/front.png" -composite "$work/rim.png" -composite "PNG32:$out"
    else
        # A shape of its own: on the dark tile, with room around it.
        $im "$work/shadow.png" "$work/back.png" -composite \( "$work/sq.png" -resize 150x150 \) -gravity center -geometry +0-4 -composite \
            +gravity "$work/rim.png" -composite "PNG32:$out"
    fi
    # The drawn tile and its other names now point at the logo.
    rm -f "$apps/$name.svg"
    for a in $aliases; do
        a=${a%.svg}
        a=${a%.png}
        rm -f "$apps/$a.svg"
        ln -sf "$name.png" "$apps/$a.png"
    done
    made=$((made + 1))
done
mv -f "$stamp.new" "$stamp"
command -v gtk-update-icon-cache >/dev/null && gtk-update-icon-cache -q -f "$theme" 2>/dev/null
echo "adapted $made app icons"
