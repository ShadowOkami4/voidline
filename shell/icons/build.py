#!/usr/bin/env python3
"""Builds the Voidline icon theme, in the colours of the shell.

Voidline draws the icons you see most itself: folders and the special
folders, drives, the bin, devices, about 150 file types and about 200
common Linux apps (apps.py). Everything else comes from the themes it
inherits: Papirus-Dark, then Adwaita.

The shapes follow Material 3: flat tonal fills, large rounded corners,
symbols in the darker tone of the same colour. Folders, drives and devices
take the accent's palette; each file type keeps its own colour (PDFs stay
red), pulled up to 15° towards the accent as Material's "harmonize" does.
App tiles keep the colours people know the app by.

    python3 build.py [out]                       default colours, into ./Voidline
    python3 build.py --hue 265 --chroma 48 OUT   the colours of an accent
    python3 build.py --install --hue .. DIR      rewrite an installed theme in place:
                                                 links the other names and updates
                                                 the icon cache

The shell runs the last form when its accent changes (Appearance.qml).
"""
import math
import os
import sys

# ---- colour: CIE LCh tones, as the shell's Md.qml picks them ----------------------
def _lin(v): return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
def _gam(v): return 12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055


def _rgb(L, C, H):
    A, B = C * math.cos(math.radians(H)), C * math.sin(math.radians(H))
    fy = (L + 16) / 116
    fx, fz = fy + A / 500, fy - B / 200
    inv = lambda t: t ** 3 if t ** 3 > 0.008856 else (t - 16 / 116) / 7.787
    x, y, z = inv(fx) * 0.95047, inv(fy), inv(fz) * 1.08883
    return [_gam(max(0.0, v)) if v > 0 else v for v in (3.2406 * x - 1.5372 * y - 0.4986 * z,
            -0.9689 * x + 1.8758 * y + 0.0415 * z, 0.0557 * x - 0.2040 * y + 1.0570 * z)]


def lch(hexc):
    r, g, b = (_lin(int(hexc[i:i + 2], 16) / 255) for i in (1, 3, 5))
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
    f = lambda t: t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    fx, fy, fz = f(x), f(y), f(z)
    A, B = 500 * (fx - fy), 200 * (fy - fz)
    return 116 * fy - 16, math.hypot(A, B), (math.degrees(math.atan2(B, A)) + 360) % 360


def tone(h, c, T):
    """The colour at tone T of the palette (hue, chroma); chroma shrinks until it fits sRGB."""
    ok = lambda v: all(-0.0001 <= x <= 1.0001 for x in v)
    rgb = _rgb(T, c, h)
    if not ok(rgb):
        lo, hi = 0.0, c
        for _ in range(16):
            mid = (lo + hi) / 2
            lo, hi = (mid, hi) if ok(_rgb(T, mid, h)) else (lo, mid)
        rgb = _rgb(T, lo, h)
    return "#" + "".join(f"{round(max(0, min(1, v)) * 255):02X}" for v in rgb)


class Pal:
    """One palette: P(40) is its colour at tone 40."""
    def __init__(self, h, c): self.h, self.c = h % 360, c
    def __call__(self, T): return tone(self.h, self.c, T)


# Set by configure(): the accent palette, the neutral one, and the type colours.
A = N = None
HUES = {}
TYPE_HUES = {"red": 30, "orange": 55, "amber": 80, "green": 140, "teal": 185, "cyan": 215,
             "blue": 268, "indigo": 290, "purple": 315, "pink": 350}


def configure(hue=None, chroma=None):
    """Colours from an accent hue and chroma (default: Voidline's #8E6BFF)."""
    global A, N, HUES
    if hue is None:
        _, chroma, hue = lch("#8E6BFF")
    c = max(6.0, min(64.0, chroma))
    A = Pal(hue, c)
    N = Pal(hue, min(5.0, c * 0.12))

    def harm(h):
        d = ((hue - h + 540) % 360) - 180
        return h + math.copysign(min(15, abs(d) * 0.5), d)
    strength = max(24.0, min(56.0, 20 + c * 0.6))
    HUES = {k: Pal(harm(v), strength) for k, v in TYPE_HUES.items()}
    HUES["grey"] = Pal(hue, 6)
    HUES["accent"] = A


def colour(name):
    return HUES[name] if isinstance(name, str) else name


def svg(body):
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">\n'
            + body + '\n</svg>\n')


# ---- symbols, drawn around (0,0) in a box of about 20 x 20 ----------------------
def symbol(name, colour="#FFFFFF"):
    extra = symbol2(name, colour)
    if extra is not None:
        return extra
    s = f'fill="{colour}"'
    line = f'fill="none" stroke="{colour}" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"'
    return {
        "download": f'<path {line} d="M0 -8 V5 M-6 0 L0 6 L6 0 M-8 10 H8"/>',
        "documents": f'<path {line} d="M-8 -7 H8 M-8 0 H8 M-8 7 H3"/>',
        "music": f'<path {s} d="M-3 -9 L8 -11 V4 a4 4 0 1 1 -2.6 -3.7 V-6 L-0.4 -5 V7 a4 4 0 1 1 -2.6 -3.7 Z"/>',
        "pictures": f'<circle {s} cx="5" cy="-5" r="3"/><path {s} d="M-10 9 L-3 -2 L2 5 L5 1 L10 9 Z"/>',
        "videos": f'<path {s} d="M-5 -8 L9 0 L-5 8 Z" stroke="{colour}" stroke-width="2.4" stroke-linejoin="round"/>',
        "desktop": f'<rect {line} x="-10" y="-8" width="20" height="13" rx="2.5"/><path {line} d="M-5 10 H5 M0 5 V10"/>',
        "home": f'<path {s} d="M0 -10 L11 0 H8 V9 H2.5 V2.5 H-2.5 V9 H-8 V0 H-11 Z" stroke="{colour}" stroke-width="1.6" stroke-linejoin="round"/>',
        "templates": f'<rect {line} x="-9" y="-9" width="13" height="13" rx="2.5"/><path {line} d="M-3 9 H9 V-3"/>',
        "public": f'<circle {s} cx="-6" cy="0" r="3.4"/><circle {s} cx="6" cy="-7" r="3.4"/><circle {s} cx="6" cy="7" r="3.4"/><path {line} d="M-6 0 L6 -7 M-6 0 L6 7"/>',
        "network": f'<circle {line} cx="0" cy="0" r="9.5"/><path {line} d="M-9.5 0 H9.5 M0 -9.5 C-5 -4 -5 4 0 9.5 M0 -9.5 C5 -4 5 4 0 9.5"/>',
        "recent": f'<circle {line} cx="0" cy="0" r="9.5"/><path {line} d="M0 -5 V0 L4 3"/>',
        "star": f'<path {s} d="M0 -10 L3 -3.2 L10.2 -2.6 L4.7 2.2 L6.4 9.4 L0 5.6 L-6.4 9.4 L-4.7 2.2 L-10.2 -2.6 L-3 -3.2 Z"/>',
        "code": f'<path {line} d="M-4 -7 L-10 0 L-4 7 M4 -7 L10 0 L4 7"/>',
        "games": f'<path {line} d="M-9 -4 H9 a3 3 0 0 1 3 3 L11 6 a3 3 0 0 1 -5 1 L4 5 H-4 L-6 7 a3 3 0 0 1 -5 -1 L-12 -1 a3 3 0 0 1 3 -3 Z M-6 -1 V3 M-8 1 H-4"/><circle {s} cx="6" cy="1" r="1.5"/>',
        "grid": f'<rect {line} x="-9" y="-8" width="18" height="16" rx="2.5"/><path {line} d="M-9 -2.5 H9 M-9 3 H9 M-3 -8 V8"/>',
        "slides": f'<rect {line} x="-10" y="-8" width="20" height="13" rx="2.5"/><path {line} d="M0 5 V9 M-4 9 H4"/><path {s} d="M-2.5 -4.5 L3.5 -1.5 L-2.5 1.5 Z"/>',
        "disc": f'<circle {line} cx="0" cy="0" r="9.5"/><circle {s} cx="0" cy="0" r="2.6"/>',
        "box": f'<path {line} d="M0 -10 L9 -5 V5 L0 10 L-9 5 V-5 Z M-9 -5 L0 0 L9 -5 M0 0 V10"/>',
        "gear": f'<circle {line} cx="0" cy="0" r="3.2"/><path {line} d="M0 -10 V-6.5 M0 6.5 V10 M-10 0 H-6.5 M6.5 0 H10 M-7 -7 L-4.6 -4.6 M4.6 4.6 L7 7 M7 -7 L4.6 -4.6 M-4.6 4.6 L-7 7"/>',
        "terminal": f'<rect {line} x="-10" y="-8" width="20" height="16" rx="3"/><path {line} d="M-5 -2 L-1.5 1 L-5 4 M1 4 H5.5"/>',
        "font": f'<text x="0" y="6.5" text-anchor="middle" font-family="sans-serif" font-weight="800" font-size="17" {s}>Aa</text>',
        "book": f'<path {line} d="M0 -6 C-3 -8.5 -7 -8.5 -10 -7.5 V7.5 C-7 6.5 -3 6.5 0 9 C3 6.5 7 6.5 10 7.5 V-7.5 C7 -8.5 3 -8.5 0 -6 Z M0 -6 V9"/>',
        "magnet": f'<path {line} d="M-7 -9 V1 a7 7 0 0 0 14 0 V-9 M-7 -4 H-2.6 M2.6 -4 H7"/>',
        "calendar": f'<rect {line} x="-9" y="-7" width="18" height="16" rx="3"/><path {line} d="M-9 -2 H9 M-4.5 -10 V-5 M4.5 -10 V-5"/><circle {s} cx="-3" cy="3.5" r="1.5"/><circle {s} cx="3" cy="3.5" r="1.5"/>',
        "person": f'<circle {s} cx="0" cy="-4" r="4.6"/><path {s} d="M-9 9.5 a9 7.5 0 0 1 18 0 Z"/>',
        "database": f'<ellipse {line} cx="0" cy="-6" rx="8.5" ry="3.5"/><path {line} d="M-8.5 -6 V6 a8.5 3.5 0 0 0 17 0 V-6 M-8.5 0 a8.5 3.5 0 0 0 17 0"/>',
        "key": f'<circle {line} cx="-4" cy="-3" r="5"/><path {line} d="M-0.5 0.5 L9 10 M5 6 L7.5 3.5 M7.5 8.5 L10 6"/>',
        "cube": f'<path {line} d="M0 -10 L9 -5 V5 L0 10 L-9 5 V-5 Z M-9 -5 L0 0 L9 -5 M0 0 V10"/><circle {s} cx="0" cy="0" r="1.6"/>',
        "mail": f'<rect {line} x="-10" y="-7.5" width="20" height="15" rx="3"/><path {line} d="M-9 -5.5 L0 1 L9 -5.5"/>',
        "app": f'<rect {s} x="-9.5" y="-9.5" width="8" height="8" rx="2.4"/><rect {s} x="1.5" y="-9.5" width="8" height="8" rx="2.4"/><rect {s} x="-9.5" y="1.5" width="8" height="8" rx="2.4"/><circle {s} cx="5.5" cy="5.5" r="4.2"/>',
        "globe": f'<circle {line} cx="0" cy="0" r="9.5"/><path {line} d="M-9.5 0 H9.5 M0 -9.5 C-5 -4 -5 4 0 9.5 M0 -9.5 C5 -4 5 4 0 9.5"/>',
        "lines": f'<path {line} d="M-8 -7 H8 M-8 -1.5 H8 M-8 4 H8 M-8 9.5 H2"/>',
        "phone": f'<rect {line} x="-6.5" y="-10.5" width="13" height="21" rx="3.2"/><path {line} d="M-2 7 H2"/>',
        "printer": f'<path {line} d="M-6 -4 V-10 H6 V-4 M-6 6 H-10 V-4 H10 V6 H6"/><rect {line} x="-6" y="2" width="12" height="8" rx="1"/>',
        "camera": f'<path {line} d="M-10 -4 a2.5 2.5 0 0 1 2.5 -2.5 H-4 L-2 -9 H2 L4 -6.5 H7.5 A2.5 2.5 0 0 1 10 -4 V6.5 A2.5 2.5 0 0 1 7.5 9 H-7.5 A2.5 2.5 0 0 1 -10 6.5 Z"/><circle {line} cx="0" cy="1.5" r="4"/>',
        "mouse": f'<rect {line} x="-6.5" y="-10" width="13" height="20" rx="6.5"/><path {line} d="M0 -10 V-3"/>',
        "keyboard": f'<rect {line} x="-11" y="-7" width="22" height="14" rx="3"/><path {line} d="M-7 -2.5 H-6 M-2.5 -2.5 H-1.5 M2 -2.5 H3 M6 -2.5 H7 M-5 3 H5"/>',
        "headphones": f'<path {line} d="M-9 4 V0 a9 9 0 0 1 18 0 V4"/><rect {s} x="-11" y="1" width="6" height="9" rx="2.5"/><rect {s} x="5" y="1" width="6" height="9" rx="2.5"/>',
        "speaker": f'<path {s} d="M-10 -4 H-5 L1 -9 V9 L-5 4 H-10 Z"/><path {line} d="M5 -4.5 a6 6 0 0 1 0 9 M8 -8 a11 11 0 0 1 0 16"/>',
        "wifi": f'<path {line} d="M-11 -3 a15.5 15.5 0 0 1 22 0 M-7 1.5 a9.5 9.5 0 0 1 14 0 M-3.2 5.6 a4.2 4.2 0 0 1 6.4 0"/><circle {s} cx="0" cy="9" r="1.8"/>',
        "ethernet": f'<path {line} d="M-9 -6 H9 V5 H4 V9 H-4 V5 H-9 Z M-4.5 -6 V-1.5 M0 -6 V-1.5 M4.5 -6 V-1.5"/>',
        "laptop": f'<rect {line} x="-8.5" y="-8" width="17" height="12" rx="2"/><path {line} d="M-11.5 8 H11.5"/>',
        "monitor": f'<rect {line} x="-10.5" y="-8.5" width="21" height="14" rx="2.5"/><path {line} d="M-4.5 10 H4.5 M0 5.5 V10"/>',
        "stylus": f'<path {line} d="M6 -10 L10 -6 L-3 7 L-9 9 L-7 3 Z M3 -7 L7 -3"/>',
        "webcam": f'<circle {line} cx="0" cy="-2" r="7.5"/><circle {s} cx="0" cy="-2" r="2.8"/><path {line} d="M-6 9.5 H6 M0 5.5 V9.5"/>',
        "bluetooth": f'<path {line} d="M-6 -5 L6 5 L0 10 V-10 L6 -5 L-6 5"/>',
        "cloud": f'<path {s} d="M-6 8 a6 6 0 0 1 -0.8 -11.9 A8 8 0 0 1 9.6 -1.6 A4.9 4.9 0 0 1 8 8 Z"/>',
        "lock": f'<rect {s} x="-8" y="-2" width="16" height="12" rx="3"/><path {line} d="M-4.8 -2 V-5 a4.8 4.8 0 0 1 9.6 0 V-2"/>',
        "screenshot": f'<path {line} d="M-10 -4 V-10 H-4 M4 -10 H10 V-4 M10 4 V10 H4 M-4 10 H-10 V4"/><circle {s} cx="0" cy="0" r="3.4"/>',
        "backup": f'<path {line} d="M-8.5 -3 A9.5 9.5 0 1 1 -8 5 M-9.5 -9 V-3 H-3.5"/><path {line} d="M0 -4.5 V0.5 L3.5 3"/>',
        "gamepad": f'<path {line} d="M-9 -4 H9 a3 3 0 0 1 3 3 L11 6 a3 3 0 0 1 -5 1 L4 5 H-4 L-6 7 a3 3 0 0 1 -5 -1 L-12 -1 a3 3 0 0 1 3 -3 Z M-6 -1 V3 M-8 1 H-4"/><circle {s} cx="6" cy="1" r="1.5"/>',
        "battery": f'<rect {line} x="-10.5" y="-6" width="19" height="12" rx="3"/><path {line} d="M11 -2 V2"/><rect {s} x="-7.5" y="-3" width="9" height="6" rx="1.2"/>',
        "scanner": f'<rect {line} x="-11" y="-1" width="22" height="9" rx="2.5"/><path {line} d="M-9 -1 L7 -9 M5 4.5 H7"/>',
        "blank": "",
        "": "",
    }[name]


# A few more symbols for the file types.
def symbol2(name, colour):
    s = f'fill="{colour}"'
    line = f'fill="none" stroke="{colour}" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"'
    return {
        "zip": f'<rect {line} x="-8" y="-10" width="16" height="20" rx="3"/><path {line} d="M0 -10 V-7 M0 -4 V-2 M0 1 V3"/><rect {s} x="-2.6" y="4" width="5.2" height="5" rx="1.4"/>',
        "brackets": f'<path {line} d="M-4 -10 C-8 -10 -8 -7 -8 -4 C-8 -1 -10 0 -10 0 C-10 0 -8 1 -8 4 C-8 7 -8 10 -4 10 M4 -10 C8 -10 8 -7 8 -4 C8 -1 10 0 10 0 C10 0 8 1 8 4 C8 7 8 10 4 10"/>',
        "tag": f'<path {line} d="M-6 -8 L-11 0 L-6 8 M6 -8 L11 0 L6 8 M3 -10 L-3 10"/>',
        "sliders": f'<path {line} d="M-9 -6 H9 M-9 6 H9"/><circle {s} cx="-3" cy="-6" r="3.4"/><circle {s} cx="4" cy="6" r="3.4"/>',
        "diff": f'<path {line} d="M-6 -10 V-2 M-10 -6 H-2 M2 6 H10"/><path {line} d="M-10 10 L10 -10" opacity="0.5"/>',
        "chart": f'<path {line} d="M-10 10 H10 M-6 6 V-1 M0 6 V-8 M6 6 V-4"/>',
        "image": f'<rect {line} x="-10" y="-9" width="20" height="18" rx="3.5"/><circle {s} cx="4" cy="-3" r="2.4"/><path {s} d="M-8 7 L-3 0 L1 4.5 L4 2 L8 7 Z"/>',
        "film": f'<rect {line} x="-10" y="-8" width="20" height="16" rx="3.5"/><path {s} d="M-3 -4 L4.5 0 L-3 4 Z"/>',
        "wave": f'<path {line} d="M-10 0 H-7 L-5 -6 L-2 7 L1 -9 L4 6 L6 -3 L8 0 H10"/>',
        "web": f'<circle {line} cx="0" cy="0" r="9.5"/><path {line} d="M-9.5 0 H9.5 M0 -9.5 C-5 -4 -5 4 0 9.5 M0 -9.5 C5 -4 5 4 0 9.5"/>',
        "cert": f'<circle {line} cx="0" cy="-3" r="6"/><path {line} d="M-4 2 L-6 10 L0 7.5 L6 10 L4 2"/>',
        "windows": f'<path {s} d="M-10 -8.5 L-1.5 -9.8 V-1 H-10 Z M0.5 -10.1 L10 -11.5 V-1 H0.5 Z M-10 1 H-1.5 V9.8 L-10 8.5 Z M0.5 1 H10 V11.5 L0.5 10.1 Z"/>',
        "android": f'<path {s} d="M-9 2 a9 9 0 0 1 18 0 Z"/><path {line} d="M-6 -8 L-4 -5 M6 -8 L4 -5"/><rect {s} x="-9" y="4" width="18" height="7" rx="2.5"/>',
        "flat": f'<path {line} d="M0 -10 L9 -5 V5 L0 10 L-9 5 V-5 Z"/><circle {s} cx="0" cy="0" r="3"/>',
        "subtitle": f'<rect {line} x="-10" y="-8" width="20" height="16" rx="3.5"/><path {line} d="M-6 2 H0 M3 2 H6 M-6 -2.5 H-3 M0 -2.5 H6"/>',
        "lines": f'<path {line} d="M-8 -7 H8 M-8 -1 H8 M-8 5 H3"/>',
        "playlist": f'<path {line} d="M-10 -7 H4 M-10 -1 H4 M-10 5 H-2"/><path {s} d="M4 3 L10 6.5 L4 10 Z"/>',
        "maths": f'<path {line} d="M-9 -4 H-1 M-5 -8 V0 M2 -4 H9 M-8 5 L-2 11 M-2 5 L-8 11 M3 6.5 H9 M3 9.5 H9"/>',
        "ruler": f'<rect {line} x="-10" y="-5" width="20" height="10" rx="2.5"/><path {line} d="M-5 -5 V-1 M0 -5 V1 M5 -5 V-1"/>',
        "chip": f'<rect {line} x="-7" y="-7" width="14" height="14" rx="3"/><path {line} d="M-3 -10 V-7 M3 -10 V-7 M-3 7 V10 M3 7 V10 M-10 -3 H-7 M-10 3 H-7 M7 -3 H10 M7 3 H10"/>',
        "bolt": f'<path {s} d="M2 -11 L-7 2 H-1 L-3 11 L7 -2 H1 Z"/>',
    }.get(name)


def at(x, y, inner, scale=1.0):
    return f'<g transform="translate({x} {y}) scale({scale})">{inner}</g>'


# ---- the big shapes --------------------------------------------------------------
def folder(what=""):
    """A folder: the back and its tab in a deeper tone, the front in the light
    tone, the symbol in the dark tone of the same palette."""
    return svg(
        f'<path fill="{A(46)}" d="M6 17 a7 7 0 0 1 7 -7 h11 a6 6 0 0 1 4.4 1.9 l3.2 3.4 a4 4 0 0 0 2.9 1.3 H51 a7 7 0 0 1 7 7 V46 a7 7 0 0 1 -7 7 H13 a7 7 0 0 1 -7 -7 Z"/>\n'
        f'<rect fill="{A(72)}" x="6" y="23" width="52" height="31" rx="9"/>\n'
        + (at(32, 39.5, symbol(what, A(26)), 0.9) if what else ""))


def sheet(what, hue, tag=""):
    """A file: a pale sheet with a rounded fold in the type's colour, its symbol
    in a tonal circle, the type on a pill along the bottom."""
    t = colour(hue)
    label = ""
    if tag:
        size = 9.6 if len(tag) <= 3 else (8.2 if len(tag) == 4 else 7)
        w = min(40, 12 + len(tag) * size * 0.66)
        label = (f'<rect fill="{t(40)}" x="{32 - w / 2:.1f}" y="43" width="{w:.1f}" height="12" rx="6"/>'
                 f'<text x="32" y="52.2" text-anchor="middle" font-family="sans-serif" font-weight="800" '
                 f'font-size="{size}" letter-spacing="0.3" fill="{t(98)}">{tag}</text>')
    cy = 27 if tag else 33
    mark = (f'<circle fill="{t(88)}" cx="32" cy="{cy}" r="{12 if tag else 14}"/>'
            + at(32, cy, symbol(what, t(36)), 0.66 if tag else 0.78)) if what != "blank" else ""
    return svg(
        f'<path fill="{N(97)}" stroke="{N(84)}" stroke-width="1" d="M11.5 13 a8 8 0 0 1 8 -8 h18 l15 15 V51 a8 8 0 0 1 -8 8 H19.5 a8 8 0 0 1 -8 -8 Z"/>\n'
        f'<path fill="{t(78)}" d="M37.5 5 l15 15 H43.5 a6 6 0 0 1 -6 -6 Z"/>\n'
        + mark + label)


def tile(what, hue="accent"):
    """A device: a rounded tonal tile, the symbol in the dark tone."""
    t = colour(hue)
    soft = Pal(t.h, min(t.c, 30))
    return svg(f'<rect fill="{soft(84)}" x="6" y="6" width="52" height="52" rx="18"/>'
               + at(32, 32, symbol(what, t(28)), 1.3))


def bin_(full):
    lid = f'<rect fill="{A(46)}" x="13" y="12" width="38" height="7" rx="3.5"/><rect fill="{A(46)}" x="26" y="7" width="12" height="7" rx="3.5"/>'
    body = f'<path fill="{A(72)}" d="M16.5 22 H47.5 L45 51 a6.5 6.5 0 0 1 -6.5 6 H25.5 a6.5 6.5 0 0 1 -6.5 -6 Z"/>'
    ribs = f'<path fill="none" stroke="{A(30)}" stroke-width="2.8" stroke-linecap="round" d="M26.5 30 L27.3 48 M32 30 V48 M37.5 30 L36.7 48"/>'
    paper = f'<path fill="{N(96)}" stroke="{N(84)}" d="M21 22 L25 10 L32 14 L38 7 L44 22 Z"/>'
    return svg((paper + body + ribs) if full else (lid + body + ribs))


def drive(removable):
    if removable:
        return svg(f'<rect fill="{A(46)}" x="23" y="5" width="18" height="15" rx="4"/>'
                   f'<rect fill="{A(88)}" x="27" y="9.5" width="3.6" height="4.5" rx="1.2"/><rect fill="{A(88)}" x="33.4" y="9.5" width="3.6" height="4.5" rx="1.2"/>'
                   f'<rect fill="{A(72)}" x="16" y="18" width="32" height="41" rx="11"/>'
                   f'<circle fill="{A(30)}" cx="32" cy="46" r="3.4"/>')
    return svg(f'<rect fill="{A(46)}" x="7" y="11" width="50" height="42" rx="12"/>'
               f'<rect fill="{A(72)}" x="7" y="33" width="50" height="20" rx="10"/>'
               f'<circle fill="{HUES["teal"](70)}" cx="19" cy="43" r="3.4"/><rect fill="{A(30)}" x="30" y="41.3" width="18" height="3.4" rx="1.7"/>')


def computer():
    return svg(f'<rect fill="{A(46)}" x="5" y="9" width="54" height="36" rx="10"/>'
               f'<rect fill="{A(80)}" x="10" y="14" width="44" height="26" rx="6"/>'
               f'<rect fill="{A(46)}" x="28" y="44" width="8" height="7"/><rect fill="{A(46)}" x="19" y="50" width="26" height="6" rx="3"/>')


def settings():
    """Voidline Settings: three tuning sliders on an accent tile."""
    return svg(f'<rect fill="{A(40)}" x="5" y="5" width="54" height="54" rx="19"/>'
               f'<rect fill="{A(34)}" x="5" y="34" width="54" height="25" rx="12" opacity="0.6"/>'
               + "".join(f'<rect fill="{A(62)}" x="15" y="{y - 2.5}" width="34" height="5" rx="2.5"/>'
                         f'<rect fill="{A(88)}" x="15" y="{y - 2.5}" width="{x - 15}" height="5" rx="2.5"/>'
                         f'<circle fill="{A(97)}" cx="{x}" cy="{y}" r="5.6"/>'
                         for x, y in ((38, 21), (25, 32), (42, 43))))


# ---- what is drawn under which names -----------------------------------------------
# file name -> (symbol, colour, label, other names). One line, one icon.
FILES = [
    # writing
    ("text-x-generic", "lines", "grey", "TXT", "text-plain text-x-plain application-text text-x-readme text-x-changelog text-x-authors text-x-copying text-x-install"),
    ("text-markdown", "lines", "indigo", "MD", "text-x-markdown"),
    ("text-x-log", "lines", "grey", "LOG", "text-x-syslog"),
    ("application-pdf", "documents", "red", "PDF", "application-x-pdf gnome-mime-application-pdf"),
    ("application-postscript", "documents", "red", "PS", "image-x-eps application-x-dvi"),
    ("x-office-document", "documents", "blue", "DOC", "application-msword application-vnd.openxmlformats-officedocument.wordprocessingml.document application-vnd.ms-word application-x-abiword"),
    ("application-vnd.oasis.opendocument.text", "documents", "blue", "ODT", "application-vnd.oasis.opendocument.text-template application-vnd.oasis.opendocument.text-master"),
    ("application-rtf", "documents", "blue", "RTF", "text-rtf"),
    ("text-x-tex", "maths", "teal", "TEX", "text-x-latex application-x-tex application-x-latex text-x-bibtex"),
    ("application-epub+zip", "book", "teal", "EPUB", "application-x-fictionbook+xml application-vnd.amazon.ebook"),
    ("application-x-mobipocket-ebook", "book", "teal", "MOBI", "application-x-kindle-ebook"),
    ("image-vnd.djvu", "book", "teal", "DJVU", "image-x-djvu"),
    ("application-x-cbz", "book", "orange", "CBZ", "application-x-cbr application-x-cb7 application-vnd.comicbook+zip application-vnd.comicbook-rar"),
    # numbers and slides
    ("x-office-spreadsheet", "grid", "green", "XLS", "application-vnd.ms-excel application-vnd.openxmlformats-officedocument.spreadsheetml.sheet application-x-gnumeric"),
    ("application-vnd.oasis.opendocument.spreadsheet", "grid", "green", "ODS", "application-vnd.oasis.opendocument.spreadsheet-template"),
    ("text-csv", "grid", "green", "CSV", "text-x-csv"),
    ("text-tab-separated-values", "grid", "green", "TSV", ""),
    ("x-office-presentation", "slides", "orange", "PPT", "application-vnd.ms-powerpoint application-vnd.openxmlformats-officedocument.presentationml.presentation application-vnd.apple.keynote"),
    ("application-vnd.oasis.opendocument.presentation", "slides", "orange", "ODP", "application-vnd.oasis.opendocument.presentation-template"),
    ("application-vnd.oasis.opendocument.graphics", "pictures", "amber", "ODG", "x-office-drawing application-vnd.oasis.opendocument.graphics-template"),
    ("application-vnd.oasis.opendocument.formula", "maths", "teal", "ODF", "x-office-formula"),
    ("application-vnd.oasis.opendocument.database", "database", "purple", "ODB", ""),
    # mail, contacts, dates
    ("text-calendar", "calendar", "red", "ICS", "x-office-calendar text-x-vcalendar"),
    ("text-vcard", "person", "blue", "VCF", "x-office-address-book text-x-vcard text-directory"),
    ("message-rfc822", "mail", "blue", "EML", "message-x-generic application-mbox application-vnd.ms-outlook"),
    # pictures
    ("image-x-generic", "pictures", "cyan", "IMG", "image-x-portable-pixmap image-x-portable-bitmap image-x-tga image-jxl image-x-pcx"),
    ("image-png", "pictures", "cyan", "PNG", "image-apng"),
    ("image-jpeg", "pictures", "cyan", "JPG", "image-jpg image-pjpeg"),
    ("image-gif", "pictures", "pink", "GIF", ""),
    ("image-webp", "pictures", "cyan", "WEBP", ""),
    ("image-heic", "pictures", "cyan", "HEIC", "image-heif"),
    ("image-avif", "pictures", "cyan", "AVIF", ""),
    ("image-tiff", "pictures", "cyan", "TIFF", "image-bmp image-x-bmp image-x-ms-bmp"),
    ("image-x-icon", "pictures", "cyan", "ICO", "image-vnd.microsoft.icon"),
    ("image-x-dcraw", "camera", "amber", "RAW", "image-x-adobe-dng image-x-canon-cr2 image-x-canon-cr3 image-x-nikon-nef image-x-sony-arw image-x-fuji-raf image-x-panasonic-rw2 image-x-olympus-orf"),
    ("image-svg+xml", "stylus", "orange", "SVG", "image-svg+xml-compressed application-illustrator"),
    ("image-vnd.adobe.photoshop", "pictures", "blue", "PSD", "image-x-psd application-photoshop"),
    ("image-x-xcf", "pictures", "amber", "XCF", "image-x-compressed-xcf"),
    ("application-x-krita", "stylus", "pink", "KRA", "image-x-krita"),
    ("image-openraster", "stylus", "pink", "ORA", ""),
    # sound
    ("audio-x-generic", "music", "pink", "AUD", "audio-x-aiff audio-basic audio-x-ms-wma audio-ac3 audio-x-ape audio-x-wavpack audio-midi audio-x-mod"),
    ("audio-mpeg", "music", "pink", "MP3", "audio-mp3 audio-x-mp3"),
    ("audio-flac", "music", "pink", "FLAC", "audio-x-flac"),
    ("audio-x-wav", "wave", "pink", "WAV", "audio-wav audio-vnd.wave"),
    ("audio-ogg", "music", "pink", "OGG", "audio-x-vorbis+ogg audio-vorbis"),
    ("audio-x-opus+ogg", "music", "pink", "OPUS", "audio-opus"),
    ("audio-mp4", "music", "pink", "M4A", "audio-x-m4a audio-aac audio-x-aac"),
    ("audio-x-mpegurl", "playlist", "pink", "M3U", "audio-x-scpls audio-x-generic-playlist application-vnd.apple.mpegurl application-xspf+xml"),
    # video
    ("video-x-generic", "film", "red", "VID", "video-mpeg video-x-flv video-ogg video-3gpp video-x-ms-wmv video-x-theora+ogg"),
    ("video-mp4", "film", "red", "MP4", "video-x-m4v"),
    ("video-x-matroska", "film", "red", "MKV", "video-x-matroska-3d video-matroska"),
    ("video-webm", "film", "red", "WEBM", ""),
    ("video-quicktime", "film", "red", "MOV", ""),
    ("video-x-msvideo", "film", "red", "AVI", "video-avi video-vnd.avi"),
    ("application-x-subrip", "subtitle", "red", "SRT", "text-x-ssa text-vtt application-x-subtitle text-x-subviewer"),
    # fonts, 3D
    ("font-x-generic", "font", "indigo", "FONT", "application-x-font-type1 application-x-font-pcf application-x-font-bdf"),
    ("font-ttf", "font", "indigo", "TTF", "application-x-font-ttf font-ttc font-collection"),
    ("font-otf", "font", "indigo", "OTF", "application-x-font-otf"),
    ("font-woff", "font", "indigo", "WOFF", "font-woff2 application-font-woff"),
    ("model-x-generic", "cube", "orange", "3D", "model-obj model-gltf+json model-gltf-binary application-x-3ds model-vnd.collada+xml"),
    ("model-stl", "cube", "orange", "STL", "application-sla model-x.stl-binary model-x.stl-ascii model-3mf application-vnd.ms-3mfdocument"),
    ("application-x-blender", "cube", "orange", "BLEND", ""),
    ("application-x-fcstd", "ruler", "teal", "CAD", "application-dxf image-vnd.dxf application-x-freecad model-step application-step"),
    # archives and disks
    ("package-x-generic", "zip", "amber", "ZIP", "application-zip application-x-zip application-x-zip-compressed application-x-archive application-x-ar"),
    ("application-x-tar", "zip", "amber", "TAR", "application-x-compressed-tar application-x-gtar"),
    ("application-gzip", "zip", "amber", "GZ", "application-x-gzip"),
    ("application-x-xz", "zip", "amber", "XZ", "application-x-xz-compressed-tar application-x-lzma application-x-lzma-compressed-tar"),
    ("application-zstd", "zip", "amber", "ZST", "application-x-zstd application-x-zstd-compressed-tar"),
    ("application-x-bzip2", "zip", "amber", "BZ2", "application-x-bzip application-x-bzip-compressed-tar application-x-bzip2-compressed-tar"),
    ("application-x-7z-compressed", "zip", "amber", "7Z", ""),
    ("application-vnd.rar", "zip", "amber", "RAR", "application-x-rar application-x-rar-compressed"),
    ("application-x-iso9660-image", "disc", "amber", "ISO", "application-x-cd-image application-vnd.efi.iso"),
    ("application-x-raw-disk-image", "disc", "grey", "IMG", "application-vnd.efi.img application-x-qemu-disk application-x-vmdk application-x-virtualbox-vdi application-x-apple-diskimage"),
    # software
    ("application-x-alpm-package", "box", "blue", "PKG", "application-x-arch-package"),
    ("application-vnd.debian.binary-package", "box", "red", "DEB", "application-x-deb"),
    ("application-x-rpm", "box", "red", "RPM", "application-x-redhat-package-manager"),
    ("application-vnd.flatpak", "flat", "blue", "FLAT", "application-vnd.flatpak.ref application-vnd.flatpak.repo"),
    ("application-x-appimage", "app", "accent", "APP", "application-vnd.appimage"),
    ("application-x-desktop", "app", "accent", "LINK", "application-x-executable-script"),
    ("application-vnd.android.package-archive", "android", "green", "APK", ""),
    ("application-x-ms-dos-executable", "windows", "blue", "EXE", "application-x-msdownload application-x-dosexec application-x-ms-shortcut application-x-msi application-x-wine-extension-msp"),
    ("application-x-executable", "gear", "grey", "BIN", "application-x-sharedlib application-x-object application-x-pie-executable application-x-elf application-x-firmware application-x-installer"),
    ("application-x-shellscript", "terminal", "grey", "SH", "text-x-shellscript application-x-fishscript text-x-script text-x-sh application-x-csh text-x-fish application-x-zsh"),
    ("application-x-ms-bat", "terminal", "blue", "BAT", "application-x-bat text-x-ms-batch application-x-powershell text-x-powershell"),
    # code
    ("text-x-python", "tag", "amber", "PY", "text-x-python3 application-x-python-bytecode"),
    ("application-x-ipynb+json", "tag", "orange", "IPYNB", ""),
    ("text-x-csrc", "tag", "blue", "C", "text-x-c"),
    ("text-x-chdr", "tag", "purple", "H", "text-x-c++hdr"),
    ("text-x-c++src", "tag", "blue", "C++", "text-x-c++ text-x-cpp"),
    ("text-x-csharp", "tag", "purple", "C#", ""),
    ("text-rust", "tag", "orange", "RS", "text-x-rust"),
    ("text-x-go", "tag", "cyan", "GO", "text-x-golang"),
    ("text-x-java", "tag", "red", "JAVA", "text-x-java-source"),
    ("text-x-kotlin", "tag", "purple", "KT", ""),
    ("text-x-scala", "tag", "red", "SCALA", ""),
    ("application-javascript", "tag", "amber", "JS", "text-javascript application-x-javascript text-x-javascript"),
    ("application-typescript", "tag", "blue", "TS", "text-x-typescript"),
    ("text-x-vue", "tag", "green", "VUE", "text-x-svelte"),
    ("text-x-php", "tag", "indigo", "PHP", "application-x-php"),
    ("application-x-ruby", "tag", "red", "RB", "text-x-ruby"),
    ("text-x-lua", "tag", "blue", "LUA", ""),
    ("text-x-swift", "tag", "orange", "SWIFT", ""),
    ("text-x-dart", "tag", "cyan", "DART", "application-vnd.dart"),
    ("text-x-haskell", "tag", "purple", "HS", "text-x-literate-haskell"),
    ("text-x-zig", "tag", "amber", "ZIG", ""),
    ("text-x-nim", "tag", "amber", "NIM", ""),
    ("text-x-elixir", "tag", "purple", "EX", "text-x-erlang"),
    ("text-x-perl", "tag", "blue", "PL", "application-x-perl"),
    ("text-x-r", "chart", "blue", "R", ""),
    ("text-x-qml", "tag", "green", "QML", "text-x-qml-source"),
    ("text-x-source", "tag", "grey", "CODE", "text-x-ocaml text-x-fortran text-x-pascal text-x-asm text-x-d text-x-vala text-x-julia text-x-clojure text-x-lisp text-x-scheme"),
    ("text-html", "web", "orange", "HTML", "application-xhtml+xml text-x-html"),
    ("text-css", "brackets", "blue", "CSS", ""),
    ("text-x-scss", "brackets", "pink", "SCSS", "text-x-sass text-x-less"),
    ("application-json", "brackets", "amber", "JSON", "application-x-json text-x-json application-ld+json application-geo+json application-json5"),
    ("application-xml", "tag", "orange", "XML", "text-xml application-x-xml application-rss+xml application-atom+xml"),
    ("text-x-yaml", "sliders", "red", "YAML", "application-x-yaml application-yaml"),
    ("application-toml", "sliders", "amber", "TOML", "text-x-toml"),
    ("text-x-ini", "sliders", "grey", "INI", "application-x-desktop-config text-x-config text-x-conf"),
    ("text-x-makefile", "gear", "grey", "MAKE", "text-x-cmake text-x-meson text-x-ninja"),
    ("text-x-dockerfile", "box", "blue", "DOCK", "text-x-containerfile"),
    ("text-x-nix", "tag", "blue", "NIX", ""),
    ("text-x-patch", "diff", "green", "DIFF", "text-x-diff"),
    ("text-x-gettext-translation", "globe", "teal", "PO", "text-x-gettext-translation-template application-x-gettext-translation"),
    ("application-sql", "database", "teal", "SQL", "application-x-sql text-x-sql"),
    ("application-vnd.sqlite3", "database", "teal", "DB", "application-x-sqlite3 application-x-sqlite2"),
    ("application-wasm", "chip", "purple", "WASM", ""),
    # keys, links and the rest
    ("application-pgp-keys", "key", "amber", "KEY", "application-pkcs7-mime application-pgp-encrypted application-x-ssh-key application-pkcs12 application-x-pkcs12 application-x-pem-file application-x-pem-key"),
    ("application-pgp-signature", "cert", "amber", "SIG", "application-pkcs7-signature application-x-pkcs7-signature"),
    ("application-pkix-cert", "cert", "green", "CRT", "application-x-x509-ca-cert application-x-x509-user-cert"),
    ("application-x-bittorrent", "magnet", "green", "TOR", "application-x-torrent"),
    ("application-x-mswinurl", "globe", "blue", "URL", "text-uri-list application-x-url"),
    ("application-x-trash", "blank", "grey", "BAK", "application-x-backup"),
    ("application-octet-stream", "blank", "grey", "", "unknown empty application-x-zerosize inode-x-generic application-x-generic"),
]


def catalogue():
    F = folder
    places = {
        "folder": (F(), "inode-directory folder-open folder-drag-accept folder-visiting gnome-fs-directory folder-blue folder-violet"),
        "user-home": (F("home"), "folder-home go-home-folder gnome-fs-home user-home-open"),
        "user-desktop": (F("desktop"), "folder-desktop gnome-fs-desktop"),
        "folder-documents": (F("documents"), "folder-document folder-text folder-documents-open"),
        "folder-download": (F("download"), "folder-downloads folder-download-open"),
        "folder-music": (F("music"), "folder-sound folder-audio"),
        "folder-pictures": (F("pictures"), "folder-image folder-images folder-photos folder-picture"),
        "folder-videos": (F("videos"), "folder-video folder-movies"),
        "folder-templates": (F("templates"), "folder-template"),
        "folder-publicshare": (F("public"), "folder-public folder-share folder-shared"),
        "folder-remote": (F("network"), "network-workgroup folder-network network-server folder-remote-ftp folder-remote-smb"),
        "folder-recent": (F("recent"), "document-open-recent-folder folder-history"),
        "folder-favorites": (F("star"), "user-bookmarks folder-bookmark starred folder-important"),
        "folder-development": (F("code"), "folder-code folder-git folder-projects folder-github folder-gitlab"),
        "folder-games": (F("games"), "folder-steam folder-game"),
        "folder-cloud": (F("cloud"), "folder-nextcloud folder-owncloud folder-dropbox folder-gdrive folder-google-drive folder-onedrive folder-sync folder-mega"),
        "folder-locked": (F("lock"), "folder-encrypted folder-vault folder-private folder-crypt folder-important-locked"),
        "folder-screenshots": (F("screenshot"), "folder-screenshot folder-pictures-screenshots"),
        "folder-books": (F("book"), "folder-book folder-ebooks folder-library"),
        "folder-backup": (F("backup"), "folder-backups folder-timeshift deja-dup-folder"),
        "folder-applications": (F("app"), "folder-apps folder-appimages folder-flatpak folder-bin"),
        "folder-root": (F("disc"), "folder-system folder-root-open inode-mount-point"),
        "folder-camera": (F("camera"), "folder-dcim folder-camera-roll"),
        "user-trash": (bin_(False), "trashcan_empty gnome-fs-trash-empty user-trash-symbolic-full"),
        "user-trash-full": (bin_(True), "trashcan_full gnome-fs-trash-full"),
    }
    devices = {
        "drive-harddisk": (drive(False), "drive-harddisk-system drive-harddisk-solidstate gnome-dev-harddisk drive-harddisk-ieee1394 drive-multidisk drive-harddisk-nvme"),
        "drive-removable-media": (drive(True), "drive-removable-media-usb media-removable media-flash drive-harddisk-usb media-flash-sd-mmc media-flash-memory-stick drive-removable-media-usb-pendrive"),
        "computer": (computer(), "video-display computer-desktop"),
        "computer-laptop": (tile("laptop"), "laptop"),
        "phone": (tile("phone", "teal"), "smartphone phone-android phone-apple-iphone kdeconnect multimedia-player pda"),
        "printer": (tile("printer", "grey"), "printer-network printer-remote printer-printing"),
        "scanner": (tile("scanner", "grey"), "scanner-network"),
        "camera-photo": (tile("camera", "pink"), "camera camera-digital gphoto2"),
        "camera-web": (tile("webcam", "pink"), "camera-video webcam"),
        "media-optical": (tile("disc", "amber"), "drive-optical media-optical-cd media-optical-dvd media-optical-bd drive-cdrom media-cdrom"),
        "input-mouse": (tile("mouse"), "input-touchpad mouse"),
        "input-keyboard": (tile("keyboard"), "keyboard input-keyboard-virtual"),
        "input-gaming": (tile("gamepad", "red"), "input-gamepad joystick gamepad"),
        "input-tablet": (tile("stylus", "cyan"), "tablet input-pen wacom"),
        "audio-headphones": (tile("headphones", "pink"), "audio-headset headphones audio-headset-bluetooth"),
        "audio-speakers": (tile("speaker", "pink"), "audio-card audio-speaker speaker audio-input-microphone"),
        "network-wireless": (tile("wifi", "blue"), "network-wireless-connected wifi-radar preferences-system-network"),
        "network-wired": (tile("ethernet", "blue"), "network-wired-connected network-card"),
        "bluetooth": (tile("bluetooth", "blue"), "preferences-bluetooth bluetooth-active"),
        "battery": (tile("battery", "green"), "ac-adapter uninterruptible-power-supply"),
    }
    mimes = {name: (sheet(sym, hue, tag), others) for name, sym, hue, tag, others in FILES}
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from apps import APPS as APP_TILES
    apps = {"voidline-settings": (settings(), "voidline org.voidline.Settings")}
    apps.update({k: (v[0], " ".join(v[1])) for k, v in APP_TILES.items()})
    return (("places", "Places", places), ("devices", "Devices", devices),
            ("mimetypes", "MimeTypes", mimes), ("apps", "Applications", apps))


def write(path, text):
    """Writes only when the text changed, through a temporary file."""
    try:
        with open(path, encoding="utf-8") as f:
            if f.read() == text:
                return False
    except OSError:
        pass
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    os.replace(tmp, path)
    return True


def main(argv):
    args, hue, chroma, install = [], None, None, False
    it = iter(argv)
    for a in it:
        if a == "--hue": hue = float(next(it))
        elif a == "--chroma": chroma = float(next(it))
        elif a == "--install": install = True
        else: args.append(a)
    if hue is not None and chroma is None:
        chroma = 48.0
    configure(hue, chroma)
    out = args[0] if args else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "icons", "Voidline")
    out = os.path.abspath(out)
    if install and not os.path.isfile(os.path.join(out, "index.theme")):
        print("no Voidline icon theme in", out); return 1
    groups = catalogue()
    aliases, changed = [], 0
    for folder_name, _, icons in groups:
        target = os.path.join(out, "scalable", folder_name)
        os.makedirs(target, exist_ok=True)
        for name, (picture, others) in icons.items():
            changed += write(os.path.join(target, name + ".svg"), picture)
            others = others.split()
            if others:
                aliases.append(f"scalable/{folder_name} {name}.svg " + " ".join(o + ".svg" for o in others))
            if install:
                for o in others:
                    link = os.path.join(target, o + ".svg")
                    if os.path.islink(link) and os.readlink(link) == name + ".svg":
                        continue
                    if os.path.lexists(link):
                        os.remove(link)
                    os.symlink(name + ".svg", link)
                    changed += 1
    directories = ",".join(f"scalable/{g[0]}" for g in groups)
    index = ("[Icon Theme]\nName=Voidline\nComment=Icons and mouse pointers of the Voidline shell\n"
             "Inherits=Papirus-Dark,Papirus,Adwaita,hicolor\n"
             f"Directories={directories}\n\n")
    for folder_name, context, _ in groups:
        index += f"[scalable/{folder_name}]\nSize=64\nMinSize=16\nMaxSize=512\nContext={context}\nType=Scalable\n\n"
    if install:
        # The installed index may name the pointers too: keep its other lines.
        with open(os.path.join(out, "index.theme"), encoding="utf-8") as f:
            old = f.read()
        if "Directories=" + directories not in old:
            changed += write(os.path.join(out, "index.theme"), index)
    else:
        write(os.path.join(out, "index.theme"), index)
        write(os.path.join(out, "aliases.txt"), "\n".join(aliases) + "\n")
    if install and changed:
        os.utime(out)
        if os.path.exists(os.path.join(out, "icon-theme.cache")):
            os.system(f"gtk-update-icon-cache -f -q '{out}' >/dev/null 2>&1")
    print(f"{changed} of {sum(len(g[2]) for g in groups)} icons changed in {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
