#!/usr/bin/env python3
"""Writes the Voidline logo as layered SVGs (Inkscape layers, also read as groups by
Illustrator, Figma and Affinity).

The idea of the old logo stays: a planet made of ring segments, crossed by an orbit.
Redrawn in Material 3 Expressive: round caps, three tones of the accent, a dark void in
the middle, the orbit passing in front of and behind the planet, and a small moon.

    python make_logo.py      ->  voidline-logo.svg (the mark, transparent)
                                 voidline-icon.svg (the mark on a rounded tile)
                                 voidline-logo-mono.svg (one colour, for small sizes)
"""
import math
from pathlib import Path

HERE = Path(__file__).parent
C = 512                     # centre of the 1024 canvas
R = 286                     # ring radius (middle of the stroke)
RING_W = 96                 # ring thickness
VOID_R = R - RING_W / 2 - 26
TILT = -22                  # orbit tilt in degrees
ORX, ORY, ORBIT_W = 452, 136, 40
GAP_W = ORBIT_W + 40        # the cut the front orbit makes in the planet

PAL = {
    "seg1": "#C3B1FF",      # primary (light)
    "seg2": "#8E6BFF",      # accent
    "seg3": "#5B3FD1",      # deep
    "void": "#0B0910",
    "orbit": "#E6DDFF",
    "moon": "#5ED3DC",
    "tile": "#121019",
}
# Ring segments: start and end angle in degrees (0 = right, clockwise, SVG y points down).
# Two of the gaps sit exactly where the orbit passes in front of the ring (see crossings()),
# so the orbit threads through the planet like in the old logo; the third breaks the top.
def crossings():
    """Angles where the front half of the orbit crosses the ring's centre line."""
    x = math.sqrt((R * R - ORY * ORY) / (1 - ORY * ORY / (ORX * ORX)))
    a = math.degrees(math.atan2(math.sqrt(max(R * R - x * x, 0)), x))
    return (a + TILT) % 360, (180 - a + TILT) % 360


HALF_GAP = 21               # degrees from a gap's centre to a segment's end
_r, _l = crossings()
_t = 258
SEGMENTS = [("seg2", _r + HALF_GAP, _l - HALF_GAP),
            ("seg1", _l + HALF_GAP, _t - HALF_GAP),
            ("seg3", _t + HALF_GAP, _r - HALF_GAP + 360)]


def pt(a, r=R):
    a = math.radians(a)
    return C + r * math.cos(a), C + r * math.sin(a)


def arc(a0, a1, r=R):
    span = (a1 - a0) % 360
    (x0, y0), (x1, y1) = pt(a0, r), pt(a1, r)
    return f"M{x0:.2f},{y0:.2f} A{r},{r} 0 {1 if span > 180 else 0} 1 {x1:.2f},{y1:.2f}"


def layer(lid, label, body, extra=""):
    return (f'  <g id="{lid}" inkscape:groupmode="layer" inkscape:label="{label}"{extra}>\n'
            f'{body}  </g>\n')


def mark(mono=None):
    col = (lambda k: mono) if mono else (lambda k: PAL[k])
    orbit = f'rotate({TILT} {C} {C})'
    ell = f'cx="{C}" cy="{C}" rx="{ORX}" ry="{ORY}"'
    defs = f"""  <defs>
    <!-- The front half of the orbit: below its long axis. Used on the tilted ellipse, so it
         is in the ellipse's own (tilted) coordinates. -->
    <clipPath id="front-half"><rect x="-200" y="{C}" width="1424" height="600"/></clipPath>
    <!-- Cuts a clean gap into the planet where the orbit passes in front of it. -->
    <mask id="orbit-gap" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">
      <rect width="1024" height="1024" fill="#fff"/>
      <ellipse {ell} fill="none" stroke="#000" stroke-width="{GAP_W}" transform="{orbit}" clip-path="url(#front-half)"/>
    </mask>
    <!-- Hides the back of the orbit behind the planet (the void covers it in colour). -->
    <mask id="behind-planet" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">
      <rect width="1024" height="1024" fill="#fff"/>
      <circle cx="{C}" cy="{C}" r="{R}" fill="#000"/>
    </mask>
  </defs>
"""
    out = defs
    out += layer("orbit-back", "Orbit (back)",
                 f'    <ellipse {ell} fill="none" stroke="{col("orbit")}" stroke-width="{ORBIT_W}" transform="{orbit}" opacity="{1 if mono else .55}"/>\n',
                 ' mask="url(#behind-planet)"')
    planet = ""
    if not mono:
        planet += f'    <circle id="void" cx="{C}" cy="{C}" r="{VOID_R:.1f}" fill="{PAL["void"]}"/>\n'
    for key, a0, a1 in SEGMENTS:
        planet += (f'    <path id="ring-{key}" d="{arc(a0, a1)}" fill="none" stroke="{col(key)}" '
                   f'stroke-width="{RING_W}" stroke-linecap="round"/>\n')
    out += layer("planet", "Planet", planet, ' mask="url(#orbit-gap)"')
    out += layer("orbit-front", "Orbit (front)",
                 f'    <ellipse {ell} fill="none" stroke="{col("orbit")}" stroke-width="{ORBIT_W}" transform="{orbit}" clip-path="url(#front-half)"/>\n')
    # Moon: on the front of the orbit, near its right end, clear of the planet.
    t = math.radians(18)
    mx, my = ORX * math.cos(t), ORY * math.sin(t)
    r = math.radians(TILT)
    x, y = C + mx * math.cos(r) - my * math.sin(r), C + mx * math.sin(r) + my * math.cos(r)
    out += layer("moon", "Moon",
                 f'    <circle cx="{x:.2f}" cy="{y:.2f}" r="40" fill="{col("moon")}"/>\n')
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
(HERE / "voidline-logo.svg").write_text(svg(mark(), "Voidline logo"), encoding="utf-8")
(HERE / "voidline-icon.svg").write_text(svg(tile + icon_mark, "Voidline app icon"), encoding="utf-8")
(HERE / "voidline-logo-mono.svg").write_text(svg(mark(mono="#FFFFFF"), "Voidline logo, one colour"), encoding="utf-8")
print("ok")
