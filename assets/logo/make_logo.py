#!/usr/bin/env python3
"""Writes the Voidline logo as layered SVGs (Inkscape layers, also read as groups by
Illustrator, Figma and Affinity).

A planet in the Material 3 Expressive "cookie" shape (the shapes of the Voidline
wallpapers) with a dark void in its middle, two sparkles in the void, an orbit passing
in front of and behind it, and a small four-lobed moon.

    python make_logo.py      ->  voidline-logo.svg (the mark, transparent)
                                 voidline-icon.svg (the mark on a rounded tile)
                                 voidline-logo-mono.svg (one colour, for small sizes)
"""
import math
from pathlib import Path

HERE = Path(__file__).parent
C = 512                     # centre of the 1024 canvas
PLANET_R = 334              # planet (cookie) outer radius
CORE_R = 160                # the void in the middle
LOBES, AMP = 9, .06         # cookie: number of lobes and their depth
TILT = -22                  # orbit tilt in degrees
ORX, ORY, ORBIT_W = 452, 136, 40
GAP_W = ORBIT_W + 40        # the cut the front orbit makes in the planet
HIDE_R = 286                # the back of the orbit is hidden inside this circle

PAL = {
    "light": "#C3B1FF",     # primary (light)
    "accent": "#8E6BFF",    # accent
    "deep": "#5B3FD1",      # deep
    "void": "#0B0910",
    "orbit": "#E6DDFF",
    "moon": "#5ED3DC",
    "tile": "#121019",
}


def cookie(lobes, amp, r, cx=C, cy=C, rot=0, n=360):
    """A closed M3 'cookie': a circle with soft lobes; r is the outer radius."""
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        rr = r * (1 + amp * math.cos(lobes * (a - math.radians(rot)))) / (1 + amp)
        pts.append(f"{cx + rr * math.cos(a):.1f},{cy + rr * math.sin(a):.1f}")
    return "M" + " L".join(pts) + "Z"


def sparkle(cx, cy, r):
    """A four-pointed star with curved sides."""
    k = r * .22
    return (f"M{cx},{cy - r} Q{cx + k},{cy - k} {cx + r},{cy} Q{cx + k},{cy + k} {cx},{cy + r} "
            f"Q{cx - k},{cy + k} {cx - r},{cy} Q{cx - k},{cy - k} {cx},{cy - r}Z")


def on_orbit(deg):
    """A point on the tilted orbit, deg measured in the orbit's own frame."""
    t, r = math.radians(deg), math.radians(TILT)
    mx, my = ORX * math.cos(t), ORY * math.sin(t)
    return C + mx * math.cos(r) - my * math.sin(r), C + mx * math.sin(r) + my * math.cos(r)


def layer(lid, label, body, extra=""):
    return (f'  <g id="{lid}" inkscape:groupmode="layer" inkscape:label="{label}"{extra}>\n'
            f'{body}  </g>\n')


def mark(mono=None):
    col = (lambda k: mono) if mono else (lambda k: PAL[k])
    orbit = f'rotate({TILT} {C} {C})'
    ell = f'cx="{C}" cy="{C}" rx="{ORX}" ry="{ORY}"'
    outer, core = cookie(LOBES, AMP, PLANET_R), cookie(LOBES, AMP + .01, CORE_R)
    grad = "" if mono else f"""
    <linearGradient id="planet-fill" x1="0.2" y1="0" x2="0.8" y2="1">
      <stop offset="0" stop-color="{PAL['light']}"/>
      <stop offset=".55" stop-color="{PAL['accent']}"/>
      <stop offset="1" stop-color="{PAL['deep']}"/>
    </linearGradient>"""
    out = f"""  <defs>{grad}
    <!-- The front half of the orbit: below its long axis. Used on the tilted ellipse, so it
         is in the ellipse's own (tilted) coordinates. -->
    <clipPath id="front-half"><rect x="-200" y="{C}" width="1424" height="600"/></clipPath>
    <!-- Cuts a clean gap into the planet where the orbit passes in front of it. -->
    <mask id="orbit-gap" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">
      <rect width="1024" height="1024" fill="#fff"/>
      <ellipse {ell} fill="none" stroke="#000" stroke-width="{GAP_W}" transform="{orbit}" clip-path="url(#front-half)"/>
    </mask>
    <!-- Hides the back of the orbit behind the planet (and behind the void). -->
    <mask id="behind-planet" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">
      <rect width="1024" height="1024" fill="#fff"/>
      <circle cx="{C}" cy="{C}" r="{HIDE_R}" fill="#000"/>
    </mask>
  </defs>
"""
    out += layer("orbit-back", "Orbit (back)",
                 f'    <ellipse {ell} fill="none" stroke="{col("orbit")}" stroke-width="{ORBIT_W}" transform="{orbit}"/>\n',
                 ' mask="url(#behind-planet)"')
    if mono:
        # One colour: the void is a hole, so whatever is behind shows through.
        planet = f'    <path id="planet-body" d="{outer} {core}" fill="{mono}" fill-rule="evenodd"/>\n'
    else:
        planet = (f'    <path id="planet-body" d="{outer}" fill="url(#planet-fill)"/>\n'
                  f'    <path id="void" d="{core}" fill="{PAL["void"]}"/>\n')
    planet += (f'    <path id="sparkle-big" d="{sparkle(C - 40, C - 40, 46)}" fill="{col("orbit")}"/>\n'
               f'    <path id="sparkle-small" d="{sparkle(C + 52, C + 24, 22)}" fill="{col("moon")}"/>\n')
    out += layer("planet", "Planet", planet, ' mask="url(#orbit-gap)"')
    out += layer("orbit-front", "Orbit (front)",
                 f'    <ellipse {ell} fill="none" stroke="{col("orbit")}" stroke-width="{ORBIT_W}" transform="{orbit}" clip-path="url(#front-half)"/>\n')
    mx, my = on_orbit(6)    # the right end of the orbit, well clear of the planet
    out += layer("moon", "Moon",
                 f'    <path d="{cookie(4, .14, 48, mx, my, rot=20)}" fill="{col("moon")}"/>\n')
    return out


def svg(body, title):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<!-- {title}. Generated by make_logo.py: change it there, not here. -->
<svg xmlns="http://www.w3.org/2000/svg" xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape"
     viewBox="0 0 1024 1024" width="1024" height="1024" role="img" aria-label="Voidline">
  <title>{title}</title>
{body}</svg>
"""


tile = layer("tile", "Tile", f'    <rect x="0" y="0" width="1024" height="1024" rx="232" fill="{PAL["tile"]}"/>\n')
# On the tile the mark is a bit smaller so the orbit keeps clear of the edge.
icon_mark = mark().replace('  <g id="orbit-back"', '  <g id="mark" inkscape:groupmode="layer" inkscape:label="Mark" transform="translate(512 512) scale(.86) translate(-512 -512)">\n  <g id="orbit-back"', 1) + "  </g>\n"

if __name__ == "__main__":
    (HERE / "voidline-logo.svg").write_text(svg(mark(), "Voidline logo"), encoding="utf-8")
    (HERE / "voidline-icon.svg").write_text(svg(tile + icon_mark, "Voidline app icon"), encoding="utf-8")
    (HERE / "voidline-logo-mono.svg").write_text(svg(mark(mono="#FFFFFF"), "Voidline logo, one colour"), encoding="utf-8")
    print("ok")
    # The shell is installed on its own, so it carries small copies of the two
    # marks (the start button in the Windows and macOS styles). As pictures:
    # Qt draws only SVG Tiny, without the masks and clip paths of the logo.
    # Made from the PNGs here, so export those first after changing the logo.
    try:
        from PIL import Image
    except ImportError:
        print("Pillow is missing: the shell's copies in shell/assets were not updated")
    else:
        shell = HERE.parent.parent / "shell" / "assets"
        shell.mkdir(exist_ok=True)
        for name in ("voidline-logo", "voidline-logo-mono"):
            Image.open(HERE / f"{name}.png").resize((384, 384), Image.LANCZOS).save(shell / f"{name}.png", optimize=True)
