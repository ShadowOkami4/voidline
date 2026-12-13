#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
rsvg-convert sky.svg | magick - -depth 8 PNG24:voidline/sky.png
rsvg-convert -z 3 brand.svg | magick - -resize 300x100 -depth 8 PNG32:voidline/brand.png
# Nine stretchable tiles keep the selection corners round at any resolution.
magick -size 30x30 xc:none -fill '#bba4ff' -draw 'roundrectangle 0,0 29,29 9,9' -crop 10x10 -depth 8 PNG32:voidline/tile-%d.png
i=0
for part in nw n ne w c e sw s se; do
    mv "voidline/tile-$i.png" "voidline/focus_$part.png"
    i=$((i+1))
done
