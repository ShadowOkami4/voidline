#!/usr/bin/env python3
"""Builds the Voidline icon theme.

Voidline draws the icons you see most itself: folders, the special folders
(Downloads, Music, ...), drives, the bin, the common file types, and about
200 common Linux apps (apps.py) under all the names they go by. Everything
else (the long tail) comes from the themes it inherits: Papirus-Dark, then
Adwaita.

The icons are written as SVG text, so this needs nothing but Python:

    python3 build.py [output-dir]        default: ./Voidline

The result shares its folder with the Voidline mouse pointers, so "Voidline"
is one theme for both.
"""
import os
import sys

# Voidline palette: purple body, lilac front, pale ink for the symbols.
BACK = "#6A4FD8"
FRONT = "#9A80FF"
FRONT_TOP = "#B29DFF"
INK = "#F4EFFF"
SHEET = "#ECE6FA"
SHEET_FOLD = "#CFC4EC"
SHEET_INK = "#5B43C9"
DARK = "#1C1826"
CYAN = "#4FD1DC"
PINK = "#F08CC0"
AMBER = "#E0B45A"
RED = "#E5606B"
BLUE = "#5B8DEF"
GREEN = "#3FB27F"
ORANGE = "#EE8A4A"
TEAL = "#2FA6A0"
GREY = "#8A84A0"


def svg(body):
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">\n'
            '<defs><linearGradient id="f" x1="0" y1="0" x2="0" y2="1">'
            f'<stop offset="0" stop-color="{FRONT_TOP}"/><stop offset="1" stop-color="{FRONT}"/></linearGradient></defs>\n'
            + body + '\n</svg>\n')


# ---- symbols, drawn around (0,0) in a box of about 20 x 20 ----------------------
def symbol(name, colour=INK):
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


def at(x, y, inner, scale=1.0):
    return f'<g transform="translate({x} {y}) scale({scale})">{inner}</g>'


# ---- the big shapes --------------------------------------------------------------
def folder(what="", colour_back=BACK, front="url(#f)"):
    return svg(
        f'<path fill="{colour_back}" d="M6 18 a7 7 0 0 1 7 -7 h11.5 a6 6 0 0 1 4.6 2.2 l2.6 3.1 a4 4 0 0 0 3 1.4 H51 a7 7 0 0 1 7 7 V46 a7 7 0 0 1 -7 7 H13 a7 7 0 0 1 -7 -7 Z"/>\n'
        f'<rect fill="{front}" x="6" y="24" width="52" height="30" rx="8"/>\n'
        + at(32, 39, symbol(what), 0.92))


def sheet(what, badge, tag=""):
    """A file: a pale sheet with a folded corner, its symbol in the type's
    colour, and the type written on a coloured label along the bottom."""
    label = ""
    if tag:
        size = 9.5 if len(tag) <= 3 else (8 if len(tag) == 4 else 6.8)
        label = (f'<rect fill="{badge}" x="9" y="40" width="{min(46, 14 + len(tag) * size * 0.72):.1f}" height="14" rx="5"/>'
                 f'<text x="{9 + min(46, 14 + len(tag) * size * 0.72) / 2:.1f}" y="50.6" text-anchor="middle" font-family="sans-serif" '
                 f'font-weight="800" font-size="{size}" letter-spacing="0.4" fill="#FFFFFF">{tag}</text>')
    mark = at(32, 27 if tag else 34, symbol(what, badge), 0.82 if tag else 0.95)
    return svg(
        f'<path fill="{SHEET}" d="M13 12 a7 7 0 0 1 7 -7 h18.5 l12.5 12.5 V52 a7 7 0 0 1 -7 7 H20 a7 7 0 0 1 -7 -7 Z"/>\n'
        f'<path fill="#FFFFFF" opacity="0.55" d="M13 12 a7 7 0 0 1 7 -7 h18.5 v4 H20 a3 3 0 0 0 -3 3 V52 a3 3 0 0 0 1 2.2 A7 7 0 0 1 13 52 Z"/>\n'
        f'<path fill="{SHEET_FOLD}" d="M38.5 5 l12.5 12.5 H44 a5.5 5.5 0 0 1 -5.5 -5.5 Z"/>\n'
        + mark + label)


def tile(what, colour=BACK):
    """A device: a rounded tile in its colour with the symbol on a lighter face."""
    return svg(f'<rect fill="{colour}" x="6" y="6" width="52" height="52" rx="16"/>'
               f'<rect fill="url(#f)" x="10" y="10" width="44" height="44" rx="13"/>'
               f'<rect fill="#FFFFFF" opacity="0.18" x="10" y="10" width="44" height="18" rx="13"/>'
               + at(32, 32, symbol(what, DARK), 1.35))


def bin_(full):
    lid = f'<rect fill="{BACK}" x="14" y="13" width="36" height="7" rx="3.5"/><rect fill="{BACK}" x="26" y="8" width="12" height="7" rx="3"/>'
    body = f'<path fill="url(#f)" d="M17 23 H47 L44.6 51 a6 6 0 0 1 -6 5.5 H25.4 a6 6 0 0 1 -6 -5.5 Z"/>'
    ribs = f'<path fill="none" stroke="{INK}" stroke-width="2.6" stroke-linecap="round" d="M26.5 31 L27.5 48 M32 31 V48 M37.5 31 L36.5 48"/>'
    paper = f'<path fill="{SHEET}" d="M22 23 L26 12 L33 16 L38 9 L43 23 Z"/>' if full else ""
    return svg((paper if full else "") + lid + body + ribs) if not full else svg(paper + body + ribs)


def drive(removable):
    if removable:
        return svg(f'<rect fill="{BACK}" x="24" y="6" width="16" height="14" rx="3"/>'
                   f'<rect fill="{INK}" x="27.5" y="10" width="3.4" height="4" rx="1"/><rect fill="{INK}" x="33" y="10" width="3.4" height="4" rx="1"/>'
                   f'<rect fill="url(#f)" x="17" y="18" width="30" height="40" rx="9"/>'
                   f'<circle fill="{INK}" cx="32" cy="45" r="3"/>')
    return svg(f'<rect fill="{BACK}" x="8" y="12" width="48" height="40" rx="10"/>'
               f'<rect fill="url(#f)" x="8" y="34" width="48" height="18" rx="9"/>'
               f'<circle fill="{CYAN}" cx="19" cy="43" r="3"/><rect fill="{INK}" x="30" y="41.5" width="18" height="3" rx="1.5"/>')


def computer():
    return svg(f'<rect fill="{BACK}" x="6" y="10" width="52" height="34" rx="8"/>'
               f'<rect fill="url(#f)" x="10" y="14" width="44" height="26" rx="5"/>'
               f'<rect fill="{BACK}" x="27" y="44" width="10" height="7"/><rect fill="{BACK}" x="19" y="50" width="26" height="6" rx="3"/>')


def settings():
    """The Voidline Settings app: a cookie shape with a dark void in the middle."""
    import math
    points = []
    for i in range(72):
        a = 2 * math.pi * i / 72
        r = 25 + 2.6 * math.cos(9 * a)
        points.append(f"{32 + r * math.cos(a):.2f} {32 + r * math.sin(a):.2f}")
    return svg(f'<path fill="url(#f)" d="M{" L".join(points)} Z"/>'
               f'<circle fill="{DARK}" cx="32" cy="32" r="10.5"/><circle fill="none" stroke="{CYAN}" stroke-width="1.6" cx="32" cy="32" r="10.5"/>')


# file name -> (picture, other names for the same icon)
PLACES = {
    "folder": (folder(), ["inode-directory", "folder-open", "folder-drag-accept", "folder-visiting", "gnome-fs-directory", "folder-blue", "folder-violet"]),
    "user-home": (folder("home"), ["folder-home", "go-home-folder", "gnome-fs-home", "user-home-open"]),
    "user-desktop": (folder("desktop"), ["folder-desktop", "gnome-fs-desktop"]),
    "folder-documents": (folder("documents"), ["folder-document", "folder-text", "folder-documents-open"]),
    "folder-download": (folder("download"), ["folder-downloads", "folder-download-open"]),
    "folder-music": (folder("music"), ["folder-sound", "folder-audio"]),
    "folder-pictures": (folder("pictures"), ["folder-image", "folder-images", "folder-photos", "folder-picture"]),
    "folder-videos": (folder("videos"), ["folder-video", "folder-movies"]),
    "folder-templates": (folder("templates"), ["folder-template"]),
    "folder-publicshare": (folder("public"), ["folder-public", "folder-share", "folder-shared"]),
    "folder-remote": (folder("network"), ["network-workgroup", "folder-network", "network-server", "folder-remote-ftp", "folder-remote-smb"]),
    "folder-recent": (folder("recent"), ["document-open-recent-folder", "folder-history"]),
    "folder-favorites": (folder("star"), ["user-bookmarks", "folder-bookmark", "starred", "folder-important"]),
    "folder-development": (folder("code"), ["folder-code", "folder-git", "folder-projects", "folder-github", "folder-gitlab"]),
    "folder-games": (folder("games"), ["folder-steam", "folder-game"]),
    "folder-cloud": (folder("cloud"), ["folder-nextcloud", "folder-owncloud", "folder-dropbox", "folder-gdrive", "folder-google-drive", "folder-onedrive", "folder-sync", "folder-mega"]),
    "folder-locked": (folder("lock"), ["folder-encrypted", "folder-vault", "folder-private", "folder-crypt", "folder-important-locked"]),
    "folder-screenshots": (folder("screenshot"), ["folder-screenshot", "folder-pictures-screenshots"]),
    "folder-books": (folder("book"), ["folder-book", "folder-ebooks", "folder-library"]),
    "folder-backup": (folder("backup"), ["folder-backups", "folder-timeshift", "deja-dup-folder"]),
    "folder-applications": (folder("app"), ["folder-apps", "folder-appimages", "folder-flatpak", "folder-bin"]),
    "folder-root": (folder("disc"), ["folder-system", "folder-root-open", "inode-mount-point"]),
    "folder-camera": (folder("camera"), ["folder-dcim", "folder-camera-roll"]),
    "user-trash": (bin_(False), ["trashcan_empty", "gnome-fs-trash-empty", "user-trash-symbolic-full"]),
    "user-trash-full": (bin_(True), ["trashcan_full", "gnome-fs-trash-full"]),
}
DEVICES = {
    "drive-harddisk": (drive(False), ["drive-harddisk-system", "drive-harddisk-solidstate", "gnome-dev-harddisk", "drive-harddisk-ieee1394", "drive-multidisk", "drive-harddisk-nvme"]),
    "drive-removable-media": (drive(True), ["drive-removable-media-usb", "media-removable", "media-flash", "drive-harddisk-usb", "media-flash-sd-mmc", "media-flash-memory-stick", "drive-removable-media-usb-pendrive"]),
    "computer": (computer(), ["video-display", "computer-desktop"]),
    "computer-laptop": (tile("laptop"), ["laptop"]),
    "phone": (tile("phone", TEAL), ["smartphone", "phone-android", "phone-apple-iphone", "kdeconnect", "multimedia-player", "pda"]),
    "printer": (tile("printer", GREY), ["printer-network", "printer-remote", "printer-printing"]),
    "scanner": (tile("scanner", GREY), ["scanner-network"]),
    "camera-photo": (tile("camera", PINK), ["camera", "camera-digital", "gphoto2"]),
    "camera-web": (tile("webcam", PINK), ["camera-video", "webcam"]),
    "media-optical": (tile("disc", AMBER), ["drive-optical", "media-optical-cd", "media-optical-dvd", "media-optical-bd", "drive-cdrom", "media-cdrom"]),
    "input-mouse": (tile("mouse"), ["input-touchpad", "mouse"]),
    "input-keyboard": (tile("keyboard"), ["keyboard", "input-keyboard-virtual"]),
    "input-gaming": (tile("gamepad", RED), ["input-gamepad", "joystick", "gamepad"]),
    "input-tablet": (tile("stylus", CYAN), ["tablet", "input-pen", "wacom"]),
    "audio-headphones": (tile("headphones", PINK), ["audio-headset", "headphones", "audio-headset-bluetooth"]),
    "audio-speakers": (tile("speaker", PINK), ["audio-card", "audio-speaker", "speaker", "audio-input-microphone"]),
    "network-wireless": (tile("wifi", BLUE), ["network-wireless-connected", "wifi-radar", "preferences-system-network"]),
    "network-wired": (tile("ethernet", BLUE), ["network-wired-connected", "network-card"]),
    "bluetooth": (tile("bluetooth", BLUE), ["preferences-bluetooth", "bluetooth-active"]),
    "battery": (tile("battery", GREEN), ["ac-adapter", "uninterruptible-power-supply"]),
}

CODE = ("code", AMBER)
MIMES = {
    # documents
    "text-x-generic": (sheet("lines", SHEET_INK, "TXT"), ["text-plain", "text-x-plain", "application-text", "text-x-readme", "text-x-changelog"]),
    "text-markdown": (sheet("lines", SHEET_INK, "MD"), ["text-x-markdown"]),
    "text-x-log": (sheet("lines", GREY, "LOG"), ["text-x-authors", "text-x-copying", "text-x-install"]),
    "application-pdf": (sheet("documents", RED, "PDF"), ["application-x-pdf", "gnome-mime-application-pdf", "application-postscript"]),
    "x-office-document": (sheet("documents", BLUE, "DOC"), ["application-msword", "application-vnd.openxmlformats-officedocument.wordprocessingml.document",
        "application-vnd.oasis.opendocument.text", "application-rtf", "text-rtf", "application-vnd.ms-word", "libreoffice-oasis-text"]),
    "x-office-spreadsheet": (sheet("grid", GREEN, "XLS"), ["application-vnd.ms-excel", "application-vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        "application-vnd.oasis.opendocument.spreadsheet", "libreoffice-oasis-spreadsheet"]),
    "text-csv": (sheet("grid", GREEN, "CSV"), ["text-x-csv", "text-tab-separated-values"]),
    "x-office-presentation": (sheet("slides", ORANGE, "PPT"), ["application-vnd.ms-powerpoint", "application-vnd.openxmlformats-officedocument.presentationml.presentation",
        "application-vnd.oasis.opendocument.presentation", "libreoffice-oasis-presentation"]),
    "application-epub+zip": (sheet("book", TEAL, "EPUB"), ["application-x-mobipocket-ebook", "application-vnd.amazon.ebook", "application-x-fictionbook+xml", "application-x-cbz", "application-x-cbr"]),
    "text-calendar": (sheet("calendar", RED, "ICS"), ["x-office-calendar", "text-x-vcalendar"]),
    "text-vcard": (sheet("person", BLUE, "VCF"), ["x-office-address-book", "text-x-vcard", "text-directory"]),
    "message-rfc822": (sheet("mail", BLUE, "EML"), ["message-x-generic", "application-mbox", "application-vnd.ms-outlook"]),
    # media
    "image-x-generic": (sheet("pictures", CYAN, "IMG"), ["image-png", "image-jpeg", "image-gif", "image-webp", "image-bmp", "image-tiff", "image-x-xcf", "image-heic", "image-avif", "image-x-icon", "image-vnd.adobe.photoshop", "image-x-psd"]),
    "image-svg+xml": (sheet("stylus", CYAN, "SVG"), ["image-svg+xml-compressed", "image-x-eps", "application-illustrator", "image-x-krita", "application-x-krita"]),
    "audio-x-generic": (sheet("music", PINK, "AUD"), ["audio-mpeg", "audio-flac", "audio-x-wav", "audio-ogg", "audio-mp4", "audio-x-vorbis+ogg", "audio-x-opus+ogg", "audio-aac", "audio-x-m4a", "audio-x-mpegurl", "audio-x-generic-playlist"]),
    "video-x-generic": (sheet("videos", RED, "VID"), ["video-mp4", "video-x-matroska", "video-webm", "video-quicktime", "video-x-msvideo", "video-mpeg", "video-x-flv", "video-ogg"]),
    "font-x-generic": (sheet("font", SHEET_INK, "FONT"), ["font-ttf", "font-otf", "application-x-font-ttf", "application-x-font-otf", "font-woff", "font-woff2", "application-x-font-type1"]),
    "model-x-generic": (sheet("cube", ORANGE, "3D"), ["model-stl", "model-obj", "application-x-blender", "model-gltf+json", "model-gltf-binary", "application-sla"]),
    # archives and software
    "package-x-generic": (sheet("box", BACK, "ZIP"), ["application-zip", "application-x-tar", "application-x-compressed-tar", "application-x-7z-compressed", "application-gzip",
        "application-x-archive", "application-x-rar", "application-vnd.rar", "application-x-bzip", "application-x-xz", "application-x-xz-compressed-tar",
        "application-x-zstd-compressed-tar", "application-zstd", "application-x-lzma", "application-x-cpio", "application-java-archive", "application-x-java-archive"]),
    "application-x-iso9660-image": (sheet("disc", AMBER, "ISO"), ["application-x-cd-image", "application-x-raw-disk-image", "application-x-apple-diskimage", "application-x-qemu-disk", "application-x-vmdk"]),
    "application-x-installer": (sheet("download", GREEN, "PKG"), ["application-x-deb", "application-vnd.debian.binary-package", "application-x-rpm", "application-x-redhat-package-manager",
        "application-vnd.flatpak", "application-vnd.flatpak.ref", "application-vnd.flatpak.repo", "application-x-arch-pkg", "application-x-alpm-package", "application-vnd.snap", "application-x-msi", "application-x-ms-dos-executable", "application-x-msdownload"]),
    "application-x-appimage": (sheet("app", BACK, "APP"), ["application-vnd.appimage", "application-x-desktop", "application-x-executable-script"]),
    "application-x-executable": (sheet("gear", GREY, "BIN"), ["application-x-sharedlib", "application-x-object", "application-x-pie-executable", "application-x-elf", "application-x-firmware"]),
    "application-x-shellscript": (sheet("terminal", DARK, "SH"), ["text-x-script", "application-x-perl", "text-x-sh", "application-x-csh", "text-x-makefile", "text-x-cmake", "text-x-dockerfile"]),
    # code
    "text-x-python": (sheet(*CODE, "PY"), ["text-x-python3", "application-x-python-bytecode", "application-x-ipynb+json"]),
    "text-x-csrc": (sheet(*CODE, "C"), ["text-x-c", "text-x-chdr", "text-x-c++src", "text-x-c++hdr", "text-x-c++", "text-x-objcsrc"]),
    "text-rust": (sheet(*CODE, "RS"), ["text-x-rust"]),
    "text-x-go": (sheet(*CODE, "GO"), ["text-x-golang"]),
    "text-x-java": (sheet(*CODE, "JAVA"), ["text-x-java-source", "text-x-kotlin", "text-x-scala"]),
    "application-javascript": (sheet(*CODE, "JS"), ["text-javascript", "application-x-javascript", "text-x-javascript", "application-typescript", "text-x-typescript", "text-x-vue"]),
    "text-x-qml": (sheet(*CODE, "QML"), ["text-x-qml-source"]),
    "text-x-source": (sheet(*CODE, "CODE"), ["text-x-csharp", "text-x-php", "application-x-php", "text-x-ruby", "application-x-ruby", "text-x-lua", "text-x-haskell", "text-x-zig", "text-x-swift", "text-x-dart", "text-x-patch", "text-x-diff", "text-x-gettext-translation"]),
    "text-html": (sheet("globe", ORANGE, "HTML"), ["application-xhtml+xml", "text-x-html", "application-x-mswinurl", "text-uri-list"]),
    "text-css": (sheet(*CODE, "CSS"), ["text-x-scss", "text-x-sass", "text-x-less"]),
    "application-json": (sheet(*CODE, "JSON"), ["application-x-json", "text-x-json", "application-ld+json"]),
    "application-xml": (sheet(*CODE, "XML"), ["text-xml", "application-x-xml"]),
    "text-x-yaml": (sheet("gear", AMBER, "YAML"), ["application-x-yaml", "application-yaml", "application-toml", "text-x-toml", "text-x-ini", "application-x-desktop-config", "text-x-config"]),
    "application-sql": (sheet("database", TEAL, "SQL"), ["application-x-sqlite3", "application-vnd.sqlite3", "application-x-sql", "text-x-sql"]),
    # keys, links and the rest
    "application-pgp-keys": (sheet("key", AMBER, "KEY"), ["application-pgp-signature", "application-pgp-encrypted", "application-x-x509-ca-cert", "application-pkcs12", "application-x-pem-file", "application-x-ssh-key", "application-pkix-cert"]),
    "application-x-bittorrent": (sheet("magnet", GREEN, "TOR"), ["application-x-torrent"]),
    "application-octet-stream": (sheet("blank", GREY), ["unknown", "empty", "application-x-zerosize", "inode-x-generic", "application-x-generic"]),
}
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apps import APPS as APP_TILES  # noqa: E402

APPS = {
    "voidline-settings": (settings(), ["voidline"]),
    **APP_TILES,
}
GROUPS = (("places", "Places", PLACES), ("devices", "Devices", DEVICES), ("mimetypes", "MimeTypes", MIMES), ("apps", "Applications", APPS))


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "Voidline")
    aliases = []
    for folder_name, _, icons in GROUPS:
        target = os.path.join(out, "scalable", folder_name)
        os.makedirs(target, exist_ok=True)
        for name, (picture, others) in icons.items():
            with open(os.path.join(target, name + ".svg"), "w", encoding="utf-8", newline="\n") as f:
                f.write(picture)
            if others:
                aliases.append(f"scalable/{folder_name} {name}.svg " + " ".join(o + ".svg" for o in others))

    directories = ",".join(f"scalable/{g[0]}" for g in GROUPS)
    index = ("[Icon Theme]\nName=Voidline\nComment=Icons and mouse pointers of the Voidline shell\n"
             "Inherits=Papirus-Dark,Papirus,Adwaita,hicolor\n"
             f"Directories={directories}\n\n")
    for folder_name, context, _ in GROUPS:
        index += f"[scalable/{folder_name}]\nSize=64\nMinSize=16\nMaxSize=512\nContext={context}\nType=Scalable\n\n"
    with open(os.path.join(out, "index.theme"), "w", encoding="utf-8", newline="\n") as f:
        f.write(index)
    # Same idea as the pointer aliases: "<folder> <real file> <alias> ..." become links at install.
    with open(os.path.join(out, "aliases.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(aliases) + "\n")
    print("built", sum(len(g[2]) for g in GROUPS), "icons in", out)


if __name__ == "__main__":
    main()
