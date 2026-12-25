"""App icons of the Voidline theme.

Every app is a tile in the Voidline shape (a rounded square with soft
corners) in the colours people know the app by, with a plain symbol of
what it does on top. They are drawn in the same hand as the folders, so a
dock or launcher full of different apps still looks like one set.

Not a copy of any app's own logo: the colour says which app, the symbol
says what it is for.

APPS maps an icon file name to (picture, other names). The other names
cover the names the same app goes by: package, Flatpak ID, older names.
"""

INK = "#FFFFFF"


def tile(top, bottom, glyph, accent=None):
    """A 64 x 64 app tile in Material 3's manner: a rounded square in the
    app's colour, deepening a little downwards, the symbol in white."""
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">\n'
            f'<defs><linearGradient id="t" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/>'
            f'<stop offset="1" stop-color="{bottom}"/></linearGradient></defs>\n'
            f'<rect x="5" y="5" width="54" height="54" rx="19" fill="url(#t)"/>\n'
            f'<g transform="translate(32 32) scale(1.18)">{glyph(accent or bottom)}</g>\n'
            '</svg>\n')


# ---- symbols, drawn around (0,0) inside about 24 x 24 -------------------------------
# Each takes the tile's colour, for cut-outs and details on white.
def _l(w=2.6):
    return f'fill="none" stroke="{INK}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"'


F = f'fill="{INK}"'

G = {
    "frames": lambda c: f'<rect {_l(2.4)} x="-11" y="-9" width="14" height="12" rx="3"/><rect {F} x="-3" y="-3" width="14" height="12" rx="3"/><path fill="{c}" d="M5 -1 L1 4 H4 L3 8 L7 2 H4 Z"/>',
    "heap": lambda c: f'<rect {F} x="-11" y="5" width="22" height="6" rx="2"/><rect {F} x="-8" y="-2" width="12" height="6" rx="2"/><rect {F} x="-5" y="-9" width="6" height="6" rx="2"/><path {_l(2.4)} d="M8 -10 V0 M5 -3 L8 0 L11 -3"/>',
    "duck": lambda c: f'<path {F} d="M-11 -6 a3 3 0 0 1 3 -3 h5 l3 3 h8 a3 3 0 0 1 3 3 v12 a3 3 0 0 1 -3 3 h-16 a3 3 0 0 1 -3 -3 Z"/><path fill="none" stroke="{c}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" d="M-5 0 L-1 3 L-5 6 M1 7 H6"/>',
    "globe": lambda c: f'<circle {_l()} r="10.5"/><path {_l(2.2)} d="M-10.5 0 H10.5 M0 -10.5 C-6 -5 -6 5 0 10.5 M0 -10.5 C6 -5 6 5 0 10.5 M-8.5 -6 H8.5 M-8.5 6 H8.5"/>',
    "fox": lambda c: f'<circle {F} r="11"/><path fill="{c}" d="M-2 -11 C6 -10 11 -4 10 3 C8 -2 4 -3 1 -1 C4 1 4 6 0 8 C-5 10 -10 6 -10 1 C-10 -4 -7 -7 -4 -8 C-5 -6 -4 -4 -2 -4 C-3 -7 -3 -9 -2 -11 Z" opacity="0.9"/>',
    "orbit": lambda c: f'<circle {F} r="5"/><circle {_l(2.4)} r="10.5"/><circle {F} cx="7.4" cy="-7.4" r="2.6"/>',
    "lion": lambda c: f'<path {F} d="M-9 -9 L-5 -11 H5 L9 -9 L11 -3 L8 6 L0 11 L-8 6 L-11 -3 Z"/><path fill="{c}" d="M-5 -3 L-2 -1 L-5 0 Z M5 -3 L2 -1 L5 0 Z M-3 4 H3 L0 7 Z"/>',
    "wolf": lambda c: f'<path {F} d="M-10 -11 L-4 -5 H4 L10 -11 L10 2 L0 11 L-10 2 Z"/><circle fill="{c}" cx="-4" cy="0" r="1.6"/><circle fill="{c}" cx="4" cy="0" r="1.6"/>',
    "zen": lambda c: f'<circle {_l()} r="10.5"/><circle {_l(2.4)} r="5.5"/><circle {F} r="1.8"/>',
    "edge": lambda c: f'<path {_l(3)} d="M10 3 A10.5 10.5 0 1 1 6 -8.5 C2 -11 -6 -9 -6 -2 C-6 4 4 6 10 3 C9 8 3 10 0 8"/>',
    "chat": lambda c: f'<path {F} d="M-10 -8 a4 4 0 0 1 4 -4 h12 a4 4 0 0 1 4 4 v9 a4 4 0 0 1 -4 4 H-1 L-7 10 V5 h1 a4 4 0 0 1 -4 -4 Z"/><circle fill="{c}" cx="-4" cy="-3.5" r="1.8"/><circle fill="{c}" cx="0" cy="-3.5" r="1.8"/><circle fill="{c}" cx="4" cy="-3.5" r="1.8"/>',
    "gamechat": lambda c: f'<path {F} d="M-11 -6 C-8 -9 -4 -9 -3 -8 H3 C4 -9 8 -9 11 -6 C12 0 12 6 9 9 C7 10 5 8 4 6 H-4 C-5 8 -7 10 -9 9 C-12 6 -12 0 -11 -6 Z"/><circle fill="{c}" cx="-4.5" cy="0" r="2.2"/><circle fill="{c}" cx="4.5" cy="0" r="2.2"/>',
    "send": lambda c: f'<path {F} d="M-11 -1 L10 -10 L6 10 L0 5 L-3 9 L-3 3 L7 -6 L-5 2 Z"/>',
    "safe_chat": lambda c: f'<path {_l(2.6)} d="M0 -11 a11 11 0 1 1 -8.5 18 L-11 11 L-10 7 A11 11 0 0 1 0 -11 Z"/><path {_l(2.4)} d="M-4 0 L-1 3 L5 -3"/>',
    "mail": lambda c: f'<rect {F} x="-11" y="-8" width="22" height="16" rx="3.5"/><path fill="none" stroke="{c}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" d="M-8 -4 L0 2 L8 -4"/>',
    "bird_mail": lambda c: f'<rect {F} x="-11" y="-6" width="22" height="15" rx="3.5"/><path fill="none" stroke="{c}" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" d="M-8 -2 L0 4 L8 -2"/><path {F} d="M2 -12 C6 -12 9 -10 10 -7 H-2 C-2 -10 0 -12 2 -12 Z"/>',
    "hash": lambda c: f'<path {_l(3)} d="M-4 -11 L-6 11 M5 -11 L3 11 M-10 -4 H10 M-11 4 H9"/>',
    "matrix": lambda c: f'<path {_l(2.6)} d="M-9 -11 H-11 V11 H-9 M9 -11 H11 V11 H9"/><path {_l(2.6)} d="M-5 5 V-4 M-5 -1 C-5 -4 0 -4 0 -1 V5 M0 -1 C0 -4 5 -4 5 -1 V5"/>',
    "camcall": lambda c: f'<rect {F} x="-11" y="-7" width="15" height="14" rx="4"/><path {F} d="M5 -2 L11 -6 V6 L5 2 Z"/>',
    "play": lambda c: f'<path {F} stroke="{INK}" stroke-width="3" stroke-linejoin="round" d="M-6 -10 L9 0 L-6 10 Z"/>',
    "cone": lambda c: f'<path {F} d="M-3 -11 H3 L9 7 H-9 Z"/><path fill="{c}" d="M-4.3 -5 H4.3 L5.4 -1.6 H-5.4 Z M-6.6 2 H6.6 L7.6 5 H-7.6 Z"/><rect {F} x="-11" y="7" width="22" height="4" rx="2"/>',
    "mpv": lambda c: f'<circle {_l(2.6)} r="10.5"/><circle {F} cx="1" cy="1" r="6.5"/><path fill="{c}" d="M-1.5 -2 L4 1 L-1.5 4 Z"/>',
    "note": lambda c: f'<path {F} d="M-4 -10 L10 -12 V5 a4 4 0 1 1 -2.8 -3.8 V-7 L-1.2 -5.8 V8 a4 4 0 1 1 -2.8 -3.8 Z"/>',
    "waves": lambda c: f'<path {_l(3)} d="M-9 -4 C-3 -7 3 -7 9 -4 M-7 1 C-2 -1 2 -1 7 1 M-5 6 C-2 5 2 5 5 6"/>',
    "record": lambda c: f'<circle {_l(2.6)} r="10.5"/><circle {F} cx="0" cy="-5" r="3.2"/><circle {F} cx="4.6" cy="3" r="3.2"/><circle {F} cx="-4.6" cy="3" r="3.2"/>',
    "wave": lambda c: f'<path {_l(2.6)} d="M-11 0 H-8 L-6 -6 L-3 8 L0 -10 L3 9 L6 -4 L8 0 H11"/>',
    "film": lambda c: f'<rect {F} x="-11" y="-9" width="22" height="18" rx="3.5"/><path fill="{c}" d="M-3 -4 L4 0 L-3 4 Z"/><path fill="{c}" d="M-9 -7 h2 v2 h-2 Z M-9 -1 h2 v2 h-2 Z M-9 5 h2 v2 h-2 Z M7 -7 h2 v2 h-2 Z M7 -1 h2 v2 h-2 Z M7 5 h2 v2 h-2 Z"/>',
    "cut": lambda c: f'<circle {_l(2.6)} cx="-6" cy="7" r="3.5"/><circle {_l(2.6)} cx="6" cy="7" r="3.5"/><path {_l(2.6)} d="M-4 4.5 L7 -11 M4 4.5 L-7 -11"/>',
    "pineapple": lambda c: f'<rect {F} x="-8" y="-3" width="16" height="14" rx="6"/><path {F} d="M0 -12 L3 -4 H-3 Z M-6 -9 L-1 -4 H-5 Z M6 -9 L1 -4 H5 Z"/><path fill="none" stroke="{c}" stroke-width="1.6" d="M-5 1 L5 9 M5 1 L-5 9"/>',
    "eq": lambda c: f'<path {_l(2.8)} d="M-8 -10 V10 M0 -10 V10 M8 -10 V10"/><circle {F} cx="-8" cy="3" r="3.4"/><circle {F} cx="0" cy="-4" r="3.4"/><circle {F} cx="8" cy="6" r="3.4"/>',
    "brush": lambda c: f'<path {F} d="M3 -3 L10 -11 L12 -9 L5 -1 Z"/><path {F} d="M-1 -1 C2 -1 4 1 4 4 C4 9 -3 11 -11 10 C-8 8 -8 5 -7 3 C-6 0 -4 -1 -1 -1 Z"/>',
    "nib": lambda c: f'<path {F} d="M0 -11 L8 -1 L4 10 H-4 L-8 -1 Z"/><circle fill="{c}" cx="0" cy="1" r="2.4"/><path stroke="{c}" stroke-width="1.8" d="M0 3 V10"/>',
    "palette": lambda c: f'<path {F} d="M0 -11 C7 -11 11 -6 11 -1 C11 3 8 4 5 3.5 C2 3 1 5 2.5 7 C4 9.5 2 11 0 11 C-7 11 -11 6 -11 0 C-11 -6 -6 -11 0 -11 Z"/><circle fill="{c}" cx="-5" cy="-4" r="2.2"/><circle fill="{c}" cx="1" cy="-6.5" r="2.2"/><circle fill="{c}" cx="-6" cy="3" r="2.2"/>',
    "cube": lambda c: f'<path {F} d="M0 -12 L10 -6 V6 L0 12 L-10 6 V-6 Z"/><path fill="none" stroke="{c}" stroke-width="2" stroke-linejoin="round" d="M-10 -6 L0 0 L10 -6 M0 0 V12"/>',
    "blender": lambda c: f'<circle {_l(2.8)} cx="2" cy="2" r="8"/><circle {F} cx="2" cy="2" r="3"/><path {_l(2.8)} d="M-6 -2 L-11 -7 M-3 -6 L-6 -11"/>',
    "aperture": lambda c: f'<circle {_l(2.6)} r="10.5"/><path {_l(2.2)} d="M-3 -10 L6 4 M8 -6 L-6 -1 M10 4 L-3 10 M3 10 L-6 -4 M-9 6 L5 -10"/>',
    "image": lambda c: f'<rect {F} x="-11" y="-9" width="22" height="18" rx="4"/><circle fill="{c}" cx="4.5" cy="-3.5" r="2.4"/><path fill="{c}" d="M-9 7 L-3 -1 L1 4 L4 1 L9 7 Z"/>',
    "camera": lambda c: f'<path {F} d="M-11 -5 a3 3 0 0 1 3 -3 h3 l2 -3 h6 l2 3 h3 a3 3 0 0 1 3 3 v12 a3 3 0 0 1 -3 3 h-16 a3 3 0 0 1 -3 -3 Z"/><circle fill="{c}" cx="0" cy="1.5" r="5"/><circle {F} cx="0" cy="1.5" r="2.4"/>',
    "doc": lambda c: f'<path {F} d="M-8 -12 H4 L9 -7 V12 H-8 Z"/><path fill="none" stroke="{c}" stroke-width="2.2" stroke-linecap="round" d="M-4.5 -3 H5.5 M-4.5 2 H5.5 M-4.5 7 H2"/>',
    "sheet": lambda c: f'<rect {F} x="-10" y="-11" width="20" height="22" rx="3"/><path fill="none" stroke="{c}" stroke-width="2" d="M-10 -4 H10 M-10 3 H10 M-3 -11 V11"/>',
    "slides": lambda c: f'<rect {F} x="-11" y="-9" width="22" height="15" rx="3"/><path {_l(2.4)} d="M0 6 V11 M-5 11 H5"/><path fill="{c}" d="M-6 2 V-2 H-3 V2 Z M-1 2 V-5 H2 V2 Z M4 2 V-1 H7 V2 Z"/>',
    "shapes": lambda c: f'<circle {F} cx="-4" cy="-4" r="7"/><rect {F} x="0" y="0" width="11" height="11" rx="2"/><path fill="{c}" d="M0 0 H3 a7 7 0 0 1 -3 2.9 Z"/>',
    "database": lambda c: f'<ellipse {F} cx="0" cy="-7" rx="9" ry="4"/><path {F} d="M-9 -4 C-9 -1 9 -1 9 -4 V1 C9 4 -9 4 -9 1 Z M-9 4 C-9 7 9 7 9 4 V8 C9 11 -9 11 -9 8 Z"/>',
    "sigma": lambda c: f'<path {_l(3)} d="M8 -10 H-8 L1 0 L-8 10 H8"/>',
    "office": lambda c: f'<path {F} d="M-9 -12 H4 L10 -6 V12 H-9 Z"/><path fill="{c}" d="M4 -12 V-6 H10 Z" opacity="0.55"/><path fill="{c}" d="M-6 -2 H6 V1 H-6 Z M-6 4 H6 V7 H-6 Z M-6 -8 H1 V-5 H-6 Z"/>',
    "book": lambda c: f'<path {F} d="M-11 -9 C-6 -10 -2 -9 0 -7 C2 -9 6 -10 11 -9 V9 C6 8 2 9 0 11 C-2 9 -6 8 -11 9 Z"/><path stroke="{c}" stroke-width="2" d="M0 -6 V10"/>',
    "pdf": lambda c: f'<path {F} d="M-8 -12 H4 L9 -7 V12 H-8 Z"/><path fill="none" stroke="{c}" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" d="M-4 7 C-1 2 1 -2 1 -6 C1 -8 -1 -8 -1 -6 C-1 -1 3 4 6 5 C7 5.5 6 7 4 6 C1 5 -2 5 -4 7 Z"/>',
    "gem": lambda c: f'<path {F} d="M-4 -12 L7 -6 L9 6 L0 12 L-9 4 L-7 -6 Z"/><path fill="none" stroke="{c}" stroke-width="1.8" stroke-linejoin="round" d="M-4 -12 L-1 2 L9 6 M-1 2 L-9 4 M-1 2 L0 12"/>',
    "notebook": lambda c: f'<rect {F} x="-9" y="-11" width="18" height="22" rx="3"/><path fill="none" stroke="{c}" stroke-width="2" stroke-linecap="round" d="M-5 -11 V11 M-1 -5 H5 M-1 0 H5"/>',
    "pencil": lambda c: f'<path {F} d="M6 -11 L11 -6 L-4 9 L-11 11 L-9 4 Z"/><path stroke="{c}" stroke-width="2" d="M3 -8 L8 -3"/>',
    "scanner": lambda c: f'<path {F} d="M-11 -1 H11 V8 a3 3 0 0 1 -3 3 H-8 a3 3 0 0 1 -3 -3 Z"/><path {_l(2.6)} d="M-9 -6 L9 -11"/><rect fill="{c}" x="-7" y="3" width="10" height="3" rx="1.5"/>',
    "code": lambda c: f'<path {_l(3)} d="M-4 -9 L-11 0 L-4 9 M4 -9 L11 0 L4 9"/>',
    "codeboard": lambda c: f'<path {F} d="M5 -12 L11 -9 V9 L5 12 L-8 2 L-11 4 V-4 L-8 -2 Z"/><path fill="{c}" d="M5 -5 L-2 0 L5 5 Z"/>',
    "zed": lambda c: f'<path {_l(3)} d="M-9 -9 H9 L-9 9 H9"/>',
    "prompt": lambda c: f'<path {_l(3)} d="M-10 -7 L-3 0 L-10 7 M1 8 H10"/>',
    "cat": lambda c: f'<path {F} d="M-11 -11 L-5 -6 H5 L11 -11 V3 C11 8 6 11 0 11 C-6 11 -11 8 -11 3 Z"/><circle fill="{c}" cx="-4.5" cy="1" r="2"/><circle fill="{c}" cx="4.5" cy="1" r="2"/><path fill="{c}" d="M-1.5 5 H1.5 L0 6.6 Z"/>',
    "ghost": lambda c: f'<path {F} d="M-9 0 a9 9.5 0 0 1 18 0 V11 L5.5 8.5 L2 11 L-2 8.5 L-5.5 11 L-9 8.5 Z"/><circle fill="{c}" cx="-3.5" cy="-1" r="2"/><circle fill="{c}" cx="3.5" cy="-1" r="2"/>',
    "vim": lambda c: f'<path {F} d="M0 -12 L12 0 L0 12 L-12 0 Z"/><path fill="none" stroke="{c}" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" d="M-5 -4 L0 5 L5 -4"/>',
    "lambda": lambda c: f'<path {_l(3)} d="M-7 -10 H-4 L7 10 M1 -1 L-7 10"/>',
    "branch": lambda c: f'<circle {F} cx="-6" cy="-8" r="3"/><circle {F} cx="-6" cy="8" r="3"/><circle {F} cx="7" cy="-3" r="3"/><path {_l(2.6)} d="M-6 -6 V6 M7 -1 C7 4 -6 2 -6 6"/>',
    "diff": lambda c: f'<rect {F} x="-11" y="-10" width="9" height="20" rx="2"/><rect {F} x="2" y="-10" width="9" height="20" rx="2"/><path fill="none" stroke="{c}" stroke-width="2" d="M-9 -4 H-4 M4 -4 H9 M-9 2 H-4 M4 5 H9"/>',
    "texteditor": lambda c: f'<path {F} d="M-9 -12 H5 L10 -7 V12 H-9 Z"/><path fill="none" stroke="{c}" stroke-width="2.2" stroke-linecap="round" d="M-5 -4 H6 M-5 1 H6 M-5 6 H2"/>',
    "box": lambda c: f'<path {F} d="M-11 -4 L0 -10 L11 -4 V7 L0 12 L-11 7 Z"/><path fill="none" stroke="{c}" stroke-width="2" stroke-linejoin="round" d="M-11 -4 L0 2 L11 -4 M0 2 V12"/>',
    "whale": lambda c: f'<path {F} d="M-11 1 H11 C11 7 5 11 -2 11 C-8 11 -11 7 -11 1 Z"/><path {F} d="M-8 -2 h4 v-4 h-4 Z M-3 -2 h4 v-4 h-4 Z M2 -2 h4 v-4 h-4 Z M-3 -7 h4 v-4 h-4 Z"/>',
    "vm": lambda c: f'<rect {F} x="-11" y="-10" width="22" height="15" rx="3"/><rect fill="{c}" x="-8" y="-7" width="16" height="9" rx="1.5"/><rect {F} x="-6" y="-5" width="7" height="5" rx="1"/><path {_l(2.4)} d="M-5 10 H5 M0 5 V10"/>',
    "folder": lambda c: f'<path {F} d="M-11 -7 a3 3 0 0 1 3 -3 h5 l3 3 h8 a3 3 0 0 1 3 3 v11 a3 3 0 0 1 -3 3 h-16 a3 3 0 0 1 -3 -3 Z"/><path fill="{c}" d="M-11 -2 H11 V0 H-11 Z" opacity="0.35"/>',
    "dolphin": lambda c: f'<path {F} d="M-11 4 C-8 -6 2 -10 9 -6 L7 -2 C10 0 11 4 9 7 C6 4 2 4 -1 6 C-4 8 -8 8 -11 4 Z"/><path {F} d="M0 -8 L2 -12 L5 -7 Z"/><circle fill="{c}" cx="4" cy="-3" r="1.4"/>',
    "gear": lambda c: f'<path {F} d="M-2 -11 H2 L3 -7.5 L6.5 -9 L9 -6.5 L7.5 -3 L11 -2 V2 L7.5 3 L9 6.5 L6.5 9 L3 7.5 L2 11 H-2 L-3 7.5 L-6.5 9 L-9 6.5 L-7.5 3 L-11 2 V-2 L-7.5 -3 L-9 -6.5 L-6.5 -9 L-3 -7.5 Z"/><circle fill="{c}" r="3.6"/>',
    "pulse": lambda c: f'<rect {_l(2.4)} x="-11" y="-9" width="22" height="18" rx="4"/><path {_l(2.4)} d="M-8 1 H-4 L-2 -4 L1 5 L3 -1 H8"/>',
    "bars": lambda c: f'<rect {F} x="-10" y="-1" width="5" height="11" rx="1.5"/><rect {F} x="-2.5" y="-10" width="5" height="20" rx="1.5"/><rect {F} x="5" y="-5" width="5" height="15" rx="1.5"/>',
    "disk": lambda c: f'<circle {F} r="11"/><circle fill="{c}" r="3"/><path fill="none" stroke="{c}" stroke-width="2" stroke-linecap="round" d="M5 -6 A8 8 0 0 1 7 2"/>',
    "pie": lambda c: f'<path {F} d="M-1 -11 V1 H11 A12 12 0 1 1 -1 -11 Z"/><path {F} d="M2 -11 A10 10 0 0 1 11 -2 H2 Z"/>',
    "clockback": lambda c: f'<path {_l(2.6)} d="M-9 -3 A10 10 0 1 1 -7 6"/><path {_l(2.6)} d="M-11 -9 L-9 -3 L-3 -5 M0 -5 V0 L4 3"/>',
    "bag": lambda c: f'<path {F} d="M-10 -4 H10 L9 10 a2 2 0 0 1 -2 2 H-7 a2 2 0 0 1 -2 -2 Z"/><path {_l(2.4)} d="M-5 -4 V-6 a5 5 0 0 1 10 0 V-4"/>',
    "shield": lambda c: f'<path {F} d="M0 -12 L10 -8 V0 C10 6 5 10 0 12 C-5 10 -10 6 -10 0 V-8 Z"/><path fill="none" stroke="{c}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" d="M-4 0 L-1 3 L5 -3"/>',
    "sliders": lambda c: f'<path {_l(2.6)} d="M-10 -6 H10 M-10 6 H10"/><circle {F} cx="-4" cy="-6" r="3.6"/><circle {F} cx="5" cy="6" r="3.6"/>',
    "speaker": lambda c: f'<path {F} d="M-11 -4 H-6 L1 -10 V10 L-6 4 H-11 Z"/><path {_l(2.4)} d="M5 -5 C7 -2 7 2 5 5 M8 -9 C12 -3 12 3 8 9"/>',
    "plug": lambda c: f'<rect {F} x="-7" y="-4" width="14" height="10" rx="3"/><path {_l(2.6)} d="M-3 -4 V-10 M3 -4 V-10 M0 6 V11"/>',
    "bluetooth": lambda c: f'<path {_l(2.6)} d="M-6 -5 L6 6 L0 11 V-11 L6 -6 L-6 5"/>',
    "wifi": lambda c: f'<path {_l(2.8)} d="M-11 -3 C-5 -9 5 -9 11 -3 M-7 1 C-3 -3 3 -3 7 1 M-3 5 C-1 3 1 3 3 5"/><circle {F} cx="0" cy="9" r="2"/>',
    "printer": lambda c: f'<rect {F} x="-6" y="-11" width="12" height="7" rx="1.5"/><rect {F} x="-11" y="-4" width="22" height="11" rx="3"/><rect fill="{c}" x="-6" y="2" width="12" height="2"/><rect {F} x="-6" y="4" width="12" height="7" rx="1.5"/>',
    "torrent": lambda c: f'<path {_l(3)} d="M0 -11 V7 M-7 0 L0 7 L7 0"/><path {_l(3)} d="M-10 11 H10"/>',
    "key": lambda c: f'<circle {F} cx="-4" cy="-3" r="7"/><circle fill="{c}" cx="-6" cy="-5" r="2.2"/><path {_l(3)} d="M1 2 L10 11 M6 7 L9 4"/>',
    "vault": lambda c: f'<rect {F} x="-11" y="-10" width="22" height="20" rx="4"/><circle fill="none" stroke="{c}" stroke-width="2.4" r="5"/><path fill="none" stroke="{c}" stroke-width="2.4" stroke-linecap="round" d="M0 -5 V-2 M5 0 H2"/>',
    "cloud": lambda c: f'<path {F} d="M-7 9 a6 6 0 0 1 -1 -12 a8 8 0 0 1 15 -2 a6 6 0 0 1 1 14 Z"/>',
    "sync": lambda c: f'<path {_l(2.8)} d="M-9 -1 A9 9 0 0 1 7 -6 M9 1 A9 9 0 0 1 -7 6"/><path {_l(2.8)} d="M8 -11 V-5 H2 M-8 11 V5 H-2"/>',
    "phone": lambda c: f'<rect {F} x="-7" y="-12" width="14" height="24" rx="3.5"/><rect fill="{c}" x="-4.5" y="-8" width="9" height="14" rx="1"/><circle {F} cx="0" cy="9" r="1.4"/>',
    "airdrop": lambda c: f'<path {_l(2.6)} d="M-9 3 A9 9 0 1 1 9 3 M-5 1 A5 5 0 1 1 5 1"/><path {_l(2.8)} d="M0 -1 V11 M-4 7 L0 11 L4 7"/>',
    "archive": lambda c: f'<rect {F} x="-11" y="-11" width="22" height="7" rx="2"/><path {F} d="M-9 -3 H9 V9 a2 2 0 0 1 -2 2 H-7 a2 2 0 0 1 -2 -2 Z"/><rect fill="{c}" x="-3" y="0" width="6" height="2.5" rx="1.2"/>',
    "calc": lambda c: f'<rect {F} x="-9" y="-12" width="18" height="24" rx="4"/><rect fill="{c}" x="-6" y="-9" width="12" height="6" rx="1.2"/><g fill="{c}"><circle cx="-4" cy="1" r="1.6"/><circle cx="0" cy="1" r="1.6"/><circle cx="4" cy="1" r="1.6"/><circle cx="-4" cy="6" r="1.6"/><circle cx="0" cy="6" r="1.6"/><circle cx="4" cy="6" r="1.6"/></g>',
    "calendar": lambda c: f'<rect {F} x="-11" y="-9" width="22" height="20" rx="4"/><rect fill="{c}" x="-11" y="-5" width="22" height="3"/><path {_l(2.6)} d="M-5 -12 V-7 M5 -12 V-7"/><g fill="{c}"><rect x="-6" y="2" width="4" height="4" rx="1"/><rect x="2" y="2" width="4" height="4" rx="1"/></g>',
    "clock": lambda c: f'<circle {F} r="11"/><path fill="none" stroke="{c}" stroke-width="2.6" stroke-linecap="round" d="M0 -6 V0 L4.5 3"/>',
    "weather": lambda c: f'<circle {F} cx="-3" cy="-4" r="6"/><path {F} stroke="{c}" stroke-width="1.6" d="M-6 10 a5 5 0 0 1 0 -10 a7 7 0 0 1 13 0 a5 5 0 0 1 0 10 Z"/>',
    "pin": lambda c: f'<path {F} d="M0 12 C-6 4 -9 -1 -9 -4 a9 9 0 0 1 18 0 C9 -1 6 4 0 12 Z"/><circle fill="{c}" cx="0" cy="-4" r="3.4"/>',
    "person": lambda c: f'<circle {F} cx="0" cy="-5" r="5.5"/><path {F} d="M-10 11 C-10 4 -5 1 0 1 C5 1 10 4 10 11 Z"/>',
    "font": lambda c: f'<path {_l(3)} d="M-10 10 L-3 -10 L4 10 M-7 3 H1"/><path {_l(2.6)} d="M11 2 V10 M11 6 a3.5 4 0 1 1 0 -0.1"/>',
    "crop": lambda c: f'<path {_l(3)} d="M-6 -12 V6 H12 M-12 -6 H6 V12"/>',
    "flame": lambda c: f'<path {F} d="M0 -12 C2 -6 9 -3 9 4 C9 9 5 12 0 12 C-5 12 -9 9 -9 4 C-9 -1 -5 -3 -4 -7 C-2 -4 -2 -1 0 0 C1 -4 1 -8 0 -12 Z"/>',
    "gamepad": lambda c: f'<path {F} d="M-10 -6 H10 C12 -6 13 -4 13 -2 L12 7 C11 10 8 10 6 8 L4 5 H-4 L-6 8 C-8 10 -11 10 -12 7 L-13 -2 C-13 -4 -12 -6 -10 -6 Z"/><path fill="none" stroke="{c}" stroke-width="2.2" stroke-linecap="round" d="M-7 -2 V3 M-9.5 0.5 H-4.5"/><circle fill="{c}" cx="5" cy="-1" r="1.6"/><circle fill="{c}" cx="8" cy="2" r="1.6"/>',
    "steam": lambda c: f'<circle {F} r="11.5"/><circle fill="none" stroke="{c}" stroke-width="2.4" cx="4" cy="-3" r="4"/><circle fill="{c}" cx="-5" cy="5" r="3"/><path stroke="{c}" stroke-width="2.4" d="M-11 2 L-5 5 L1 0"/>',
    "otter": lambda c: f'<circle {F} r="11"/><circle fill="{c}" cx="-4" cy="-2" r="2"/><circle fill="{c}" cx="4" cy="-2" r="2"/><path fill="none" stroke="{c}" stroke-width="2" stroke-linecap="round" d="M-3 4 C-1 6 1 6 3 4"/>',
    "helmet": lambda c: f'<path {F} d="M-10 4 C-10 -6 -5 -11 0 -11 C5 -11 10 -6 10 4 L7 10 H-7 Z"/><path fill="{c}" d="M-7 -1 H7 V4 H-7 Z"/>',
    "wine": lambda c: f'<path {F} d="M-7 -11 H7 C7 -3 4 1 0 1 C-4 1 -7 -3 -7 -11 Z"/><path {_l(2.6)} d="M0 1 V10 M-5 11 H5"/>',
    "bottle": lambda c: f'<path {F} d="M-3 -12 H3 V-7 C7 -5 8 -2 8 2 V9 a3 3 0 0 1 -3 3 H-5 a3 3 0 0 1 -3 -3 V2 C-8 -2 -7 -5 -3 -7 Z"/><rect fill="{c}" x="-8" y="0" width="16" height="5"/>',
    "rocket": lambda c: f'<path {F} d="M0 -12 C6 -7 7 0 4 7 H-4 C-7 0 -6 -7 0 -12 Z"/><circle fill="{c}" cx="0" cy="-3" r="2.4"/><path {F} d="M-4 2 L-9 7 L-4 7 Z M4 2 L9 7 L4 7 Z M-2 8 H2 L0 12 Z"/>',
    "grassblock": lambda c: f'<path {F} d="M0 -11 L10 -6 V6 L0 11 L-10 6 V-6 Z"/><path fill="{c}" opacity="0.55" d="M-10 -6 L0 -1 L10 -6 L0 -11 Z"/><path fill="none" stroke="{c}" stroke-width="1.8" d="M0 -1 V11"/>',
    "joystick": lambda c: f'<circle {F} cx="0" cy="-7" r="4.5"/><path {_l(3)} d="M0 -3 V5"/><rect {F} x="-11" y="4" width="22" height="7" rx="3"/>',
    "tablet": lambda c: f'<rect {F} x="-12" y="-9" width="20" height="16" rx="3"/><rect fill="{c}" x="-9" y="-6" width="14" height="10" rx="1.5"/><path {F} d="M6 10 L11 -6 L13 -5 L8 11 L6 12 Z"/>',
    "keys": lambda c: f'<g {F}><rect x="-11" y="-11" width="6" height="6" rx="1.8"/><rect x="-3" y="-11" width="6" height="6" rx="1.8"/><rect x="5" y="-11" width="6" height="6" rx="1.8"/><rect x="-11" y="-3" width="6" height="6" rx="1.8"/><rect x="-3" y="-3" width="6" height="6" rx="1.8"/><rect x="5" y="-3" width="6" height="6" rx="1.8"/><rect x="-11" y="5" width="6" height="6" rx="1.8"/><rect x="-3" y="5" width="6" height="6" rx="1.8"/><rect x="5" y="5" width="6" height="6" rx="1.8"/></g>',
    "mouse": lambda c: f'<rect {F} x="-7" y="-11" width="14" height="22" rx="7"/><path stroke="{c}" stroke-width="2" d="M-7 -2 H7 M0 -11 V-2"/>',
    "fan": lambda c: f'<circle {_l(2.4)} r="11"/><path {F} d="M0 0 C-2 -4 -2 -9 2 -9 C5 -9 4 -4 0 0 Z M0 0 C4 -2 9 -2 9 2 C9 5 4 4 0 0 Z M0 0 C2 4 2 9 -2 9 C-5 9 -4 4 0 0 Z M0 0 C-4 2 -9 2 -9 -2 C-9 -5 -4 -4 0 0 Z"/>',
    "chip": lambda c: f'<rect {F} x="-8" y="-8" width="16" height="16" rx="3"/><rect fill="{c}" x="-3.5" y="-3.5" width="7" height="7" rx="1"/><path {_l(2.2)} d="M-4 -12 V-8 M4 -12 V-8 M-4 8 V12 M4 8 V12 M-12 -4 H-8 M-12 4 H-8 M8 -4 H12 M8 4 H12"/>',
    "remote": lambda c: f'<rect {_l(2.4)} x="-11" y="-10" width="16" height="12" rx="2.5"/><rect {F} x="-3" y="-2" width="14" height="12" rx="2.5"/><path fill="none" stroke="{c}" stroke-width="2" stroke-linecap="round" d="M1 4 H7"/>',
    "grid": lambda c: f'<g {F}><rect x="-11" y="-11" width="9" height="9" rx="2.5"/><rect x="2" y="-11" width="9" height="9" rx="2.5"/><rect x="-11" y="2" width="9" height="9" rx="2.5"/><rect x="2" y="2" width="9" height="9" rx="2.5"/></g>',
    "eye": lambda c: f'<path {F} d="M-12 0 C-7 -8 7 -8 12 0 C7 8 -7 8 -12 0 Z"/><circle fill="{c}" r="4"/>',
    "search": lambda c: f'<circle {_l(3)} cx="-2" cy="-2" r="7.5"/><path {_l(3.4)} d="M3.5 3.5 L10 10"/>',
    "lock": lambda c: f'<rect {F} x="-9" y="-3" width="18" height="14" rx="3"/><path {_l(2.8)} d="M-5 -3 V-6 a5 5 0 0 1 10 0 V-3"/><circle fill="{c}" cx="0" cy="4" r="2"/>',
    "wrench": lambda c: f'<path {F} d="M5 -12 a7 7 0 0 0 -7 9 L-11 6 a2.8 2.8 0 0 0 4 4 L2 1 a7 7 0 0 0 9 -7 L7 -2 L3 -3 L2 -7 Z"/>',
    "accessory": lambda c: f'<circle {_l(2.6)} cx="0" cy="-8" r="2.5"/><path {_l(2.6)} d="M-9 -3 H9 M0 -3 V3 L-5 11 M0 3 L5 11"/>',
    "people": lambda c: f'<circle {F} cx="-5" cy="-5" r="4"/><circle {F} cx="6" cy="-4" r="3.4"/><path {F} d="M-12 9 C-12 3 -9 0 -5 0 C-1 0 2 3 2 9 Z M3 9 C3 5 4 2 6 2 C9 2 12 4 12 9 Z"/>',
    "help": lambda c: f'<circle {F} r="11"/><path fill="none" stroke="{c}" stroke-width="2.8" stroke-linecap="round" d="M-3.5 -3.5 C-3.5 -7 3.5 -7 3.5 -3.5 C3.5 -0.5 0 -0.5 0 3"/><circle fill="{c}" cx="0" cy="7" r="1.7"/>',
    "lightning": lambda c: f'<path {F} d="M2 -12 L-8 2 H-1 L-3 12 L8 -2 H1 Z"/>',
}


def app(top, bottom, glyph, *names):
    return (tile(top, bottom, G[glyph]), list(names))


# icon file name: (top colour, bottom colour, symbol, other names...)
APPS = {
    # -- web browsers
    "firefox": app("#FFB33A", "#E8462C", "fox", "org.mozilla.firefox", "firefox-esr", "firefox-developer-edition", "firefox-nightly"),
    "chromium": app("#7FB4FF", "#2B6FE0", "orbit", "chromium-browser", "org.chromium.Chromium", "ungoogled-chromium", "io.github.ungoogled_software.ungoogled_chromium"),
    "google-chrome": app("#5FD07A", "#1E8E3E", "orbit", "com.google.Chrome", "google-chrome-stable", "google-chrome-unstable"),
    "brave-browser": app("#FF8A50", "#E0371F", "lion", "com.brave.Browser", "brave", "brave-desktop"),
    "vivaldi": app("#FF6B70", "#C8202E", "orbit", "com.vivaldi.Vivaldi", "vivaldi-stable"),
    "librewolf": app("#5FB4FF", "#1F63D6", "wolf", "io.gitlab.librewolf-community"),
    "zen-browser": app("#F3E7D3", "#C9B591", "zen", "app.zen_browser.zen"),
    "microsoft-edge": app("#43D3B4", "#1171D6", "edge", "com.microsoft.Edge", "microsoft-edge-stable"),
    "epiphany": app("#8FB8FF", "#3A6FD8", "globe", "org.gnome.Epiphany"),
    "falkon": app("#6FC3FF", "#2A86D9", "globe", "org.kde.falkon"),
    "qutebrowser": app("#A0C6FF", "#4A7BD3", "globe", "org.qutebrowser.qutebrowser"),
    "web-browser": app("#8FB8FF", "#4C6FE0", "globe", "internet-web-browser", "preferences-web-browser-shortcuts"),
    "tor-browser": app("#B48CF0", "#6A3DB8", "globe", "torbrowser", "org.torproject.torbrowser-launcher", "torbrowser-launcher"),
    # -- talking to people
    "discord": app("#8C96FF", "#5865F2", "gamechat", "com.discordapp.Discord", "discord-canary", "discord-ptb", "webcord", "io.github.spacingbat3.webcord"),
    "vesktop": app("#A78BFF", "#6A50E0", "gamechat", "dev.vencord.Vesktop", "armcord", "xyz.armcord.ArmCord"),
    "telegram": app("#5FC8F5", "#1F95D6", "send", "org.telegram.desktop", "telegram-desktop", "telegramdesktop"),
    "signal-desktop": app("#6C9BFF", "#3A6AE0", "safe_chat", "org.signal.Signal", "signal"),
    "thunderbird": app("#6FB0FF", "#2F5ED8", "bird_mail", "org.mozilla.Thunderbird", "net.thunderbird.Thunderbird", "thunderbird-beta"),
    "evolution": app("#7FB6E8", "#3B78B8", "mail", "org.gnome.Evolution"),
    "geary": app("#7FB6E8", "#3B78B8", "mail", "org.gnome.Geary"),
    "mail-client": app("#7FB6E8", "#3B78B8", "mail", "internet-mail", "kmail", "org.kde.kmail2", "mailspring", "com.getmailspring.Mailspring"),
    "slack": app("#E06CA0", "#611F69", "hash", "com.slack.Slack"),
    "element-desktop": app("#3FD6A6", "#0DBD8B", "matrix", "im.riot.Riot", "element", "io.element.Element"),
    "zoom": app("#5FA8FF", "#1A6CF0", "camcall", "us.zoom.Zoom", "Zoom"),
    "teams-for-linux": app("#8C8FF0", "#4B53BC", "people", "com.github.IsmaelMartinez.teams_for_linux", "teams", "microsoft-teams"),
    "skype": app("#4FC3F7", "#0A84D6", "camcall", "com.skype.Client", "skypeforlinux"),
    "whatsapp": app("#5EE08A", "#1DA851", "chat", "whatsapp-for-linux", "com.github.eneshecan.WhatsAppForLinux", "io.github.mimbrero.WhatsAppDesktop", "zapzap", "com.rtosta.zapzap"),
    "rustdesk": app("#4FA8FF", "#1A5FD0", "remote", "com.rustdesk.RustDesk"),
    "anydesk": app("#FF6B5A", "#D8331F", "remote", "com.anydesk.Anydesk"),
    "remmina": app("#6FB6FF", "#2C6ACC", "remote", "org.remmina.Remmina"),
    # -- watching and listening
    "vlc": app("#FFB04A", "#F07800", "cone", "org.videolan.VLC", "vlc-qt"),
    "mpv": app("#C08CFF", "#6E3AB8", "mpv", "io.mpv.Mpv"),
    "celluloid": app("#7FA8FF", "#3D62C8", "play", "io.github.celluloid_player.Celluloid"),
    "totem": app("#6F9BFF", "#2F55C8", "play", "org.gnome.Totem", "video-player", "multimedia-video-player"),
    "haruna": app("#7FA0FF", "#4560C8", "play", "org.kde.haruna"),
    "smplayer": app("#7FB6FF", "#2E70C8", "play"),
    "kodi": app("#5FD0F5", "#127FB8", "play", "tv.kodi.Kodi"),
    "stremio": app("#9A7CFF", "#5B3FC0", "play", "com.stremio.Stremio"),
    "spotify": app("#4FE08A", "#1DB954", "waves", "com.spotify.Client", "spotify-client", "spotify-launcher", "spotify-qt"),
    "rhythmbox": app("#FFB45A", "#E07A1F", "note", "org.gnome.Rhythmbox3", "org.gnome.Rhythmbox"),
    "elisa": app("#FF9A6A", "#E04F2A", "note", "org.kde.elisa"),
    "lollypop": app("#FF8FB0", "#D8436F", "note", "org.gnome.Lollypop"),
    "strawberry": app("#FF7A8C", "#D63A52", "note", "org.strawberrymusicplayer.strawberry"),
    "amberol": app("#FFC46A", "#E08A2A", "note", "io.bassi.Amberol"),
    "audio-player": app("#FF9A6A", "#E04F2A", "note", "multimedia-audio-player"),
    "obs": app("#6A6A7A", "#2A2A36", "record", "com.obsproject.Studio", "obs-studio"),
    "audacity": app("#FF9A5A", "#D8471F", "wave", "org.audacityteam.Audacity"),
    "ardour": app("#E06C6C", "#8A2A2A", "wave", "ardour8", "ardour7"),
    "kdenlive": app("#6FB8FF", "#2D6DC8", "film", "org.kde.kdenlive"),
    "shotcut": app("#5FC9E8", "#1C7FA8", "cut", "org.shotcut.Shotcut"),
    "openshot-qt": app("#6FA8FF", "#2E5CC8", "film", "org.openshot.OpenShot", "openshot"),
    "davinci-resolve": app("#6C7A8C", "#2C3442", "film", "resolve", "DaVinci Resolve"),
    "handbrake": app("#FFC24A", "#D87A1F", "pineapple", "fr.handbrake.ghb", "ghb"),
    "easyeffects": app("#6FD0B0", "#1F8F72", "eq", "com.github.wwmm.easyeffects"),
    "pavucontrol": app("#7FB0E8", "#3A6AB0", "speaker", "org.pulseaudio.pavucontrol", "multimedia-volume-control", "pwvucontrol", "com.saivert.pwvucontrol"),
    "helvum": app("#9F8CF0", "#5A46C0", "plug", "org.pipewire.Helvum", "qpwgraph", "org.rncbc.qpwgraph"),
    "qv4l2": app("#7FA8D8", "#3A5F98", "camera", "qvidcap"),
    "cheese": app("#FFB45A", "#E06A1F", "camera", "org.gnome.Cheese", "org.gnome.Snapshot", "kamoso", "org.kde.kamoso", "camera-app", "accessories-camera"),
    # -- pictures and drawing
    "gimp": app("#A89A86", "#5C4F3D", "brush", "org.gimp.GIMP", "gimp-2.10", "gimp-3.0"),
    "inkscape": app("#6A6A7A", "#202028", "nib", "org.inkscape.Inkscape"),
    "krita": app("#FF7AA8", "#B8306A", "brush", "org.kde.krita"),
    "blender": app("#FFA84A", "#E06A00", "blender", "org.blender.Blender"),
    "darktable": app("#7A7A8A", "#30303C", "aperture", "org.darktable.Darktable"),
    "rawtherapee": app("#E06A4A", "#902A1F", "aperture", "com.rawtherapee.RawTherapee"),
    "digikam": app("#6FA8E8", "#2A5FA8", "image", "org.kde.digikam"),
    "kolourpaint": app("#FFB060", "#D8642A", "palette", "org.kde.kolourpaint"),
    "pinta": app("#9F8CF0", "#5A46C0", "palette", "com.github.PintaProject.Pinta"),
    "drawing": app("#FF9A6A", "#D8542A", "pencil", "com.github.maoschanz.drawing"),
    "mypaint": app("#7FC8A0", "#2F8A5C", "brush", "org.mypaint.MyPaint"),
    "aseprite": app("#7A8CA8", "#38445C", "grid"),
    "eog": app("#7FB6FF", "#2E6FD0", "image", "org.gnome.eog", "org.gnome.Loupe", "loupe", "image-viewer", "multimedia-photo-viewer", "imv", "feh", "ristretto", "org.xfce.ristretto", "nomacs", "org.nomacs.ImageLounge", "qimgv"),
    "gwenview": app("#5FA8E8", "#1F62B0", "image", "org.kde.gwenview"),
    "shotwell": app("#6FB0D8", "#2A6A98", "image", "org.gnome.Shotwell"),
    "color-picker": app("#FF8AB0", "#C83A72", "palette", "nl.hjdskes.gcolor3", "gcolor3", "com.github.finefindus.eyedropper", "eyedropper", "hyprpicker"),
    # -- documents
    "libreoffice-startcenter": app("#5FD0A0", "#18A303", "office", "libreoffice", "org.libreoffice.LibreOffice", "libreoffice-main", "libreoffice-fresh", "libreoffice-still"),
    "libreoffice-writer": app("#6FA8FF", "#1A5FD0", "doc", "org.libreoffice.LibreOffice.writer", "libreoffice-oasis-text", "x-office-document-app"),
    "libreoffice-calc": app("#5FD07A", "#13863A", "sheet", "org.libreoffice.LibreOffice.calc", "libreoffice-oasis-spreadsheet"),
    "libreoffice-impress": app("#FFA35A", "#D8541F", "slides", "org.libreoffice.LibreOffice.impress", "libreoffice-oasis-presentation"),
    "libreoffice-draw": app("#FFD25A", "#D89A1F", "shapes", "org.libreoffice.LibreOffice.draw", "libreoffice-oasis-drawing"),
    "libreoffice-base": app("#C88CFF", "#7A3AC8", "database", "org.libreoffice.LibreOffice.base", "libreoffice-oasis-database"),
    "libreoffice-math": app("#8C9AB0", "#4A5468", "sigma", "org.libreoffice.LibreOffice.math", "libreoffice-oasis-formula"),
    "onlyoffice-desktopeditors": app("#FF8A5A", "#D8431F", "office", "org.onlyoffice.desktopeditors", "onlyoffice"),
    "wps-office2019-kprometheus": app("#FF6A6A", "#C8262E", "office", "wps-office", "com.wps.Office"),
    "okular": app("#6FB0FF", "#2E6AC8", "pdf", "org.kde.okular"),
    "evince": app("#FF7A6A", "#C8352A", "pdf", "org.gnome.Evince", "org.gnome.Papers", "atril", "xreader", "document-viewer", "zathura", "org.pwmt.zathura", "qpdfview", "pdfarranger", "com.github.jeromerobert.pdfarranger"),
    "xournalpp": app("#5FB0A8", "#1F7068", "pencil", "com.github.xournalpp.xournalpp", "xournal"),
    "rnote": app("#6FB6FF", "#2A6ACC", "pencil", "com.github.flxzt.rnote"),
    "obsidian": app("#A88CFF", "#6A3FD8", "gem", "md.obsidian.Obsidian"),
    "joplin": app("#5FA8FF", "#1F5FC8", "notebook", "net.cozic.joplin_desktop", "joplin-desktop"),
    "logseq": app("#5F8FA8", "#1F4A60", "notebook", "com.logseq.Logseq"),
    "notion-app": app("#6A6A6A", "#1F1F1F", "notebook", "notion-app-enhanced", "notion"),
    "anki": app("#7FB8FF", "#2E6FC8", "notebook", "net.ankiweb.Anki"),
    "calibre-gui": app("#9A7F5F", "#5A4428", "book", "com.calibre_ebook.calibre", "calibre-ebook-viewer", "foliate", "com.github.johnfactotum.Foliate"),
    "simple-scan": app("#8CB0D8", "#466A98", "scanner", "org.gnome.SimpleScan", "skanlite", "org.kde.skanlite", "skanpage", "org.kde.skanpage", "xsane"),
    # -- writing code
    "code": app("#5FB8FF", "#0A6CC8", "codeboard", "visual-studio-code", "vscode", "com.visualstudio.code", "code-oss", "code-insiders", "visual-studio-code-insiders"),
    "vscodium": app("#5FD0E8", "#1A84B0", "codeboard", "com.vscodium.codium", "codium"),
    "cursor": app("#6A6A7A", "#1F1F28", "codeboard", "cursor-ai"),
    "zed": app("#8A8AF0", "#3F3FB0", "zed", "dev.zed.Zed", "zed-editor", "zed-preview"),
    "sublime-text": app("#FFA84A", "#E06A00", "texteditor", "sublime_text", "com.sublimetext.three", "sublime-text-4"),
    "nvim": app("#6FD08A", "#1F8A4A", "vim", "neovim", "io.neovim.nvim"),
    "gvim": app("#6FD07A", "#1F7A3A", "vim", "vim"),
    "emacs": app("#B08CF0", "#6A3FB0", "lambda", "org.gnu.emacs", "emacs-gtk", "emacs29", "emacs30"),
    "jetbrains-idea": app("#FF6AA8", "#8A3FE0", "code", "intellij-idea-community-edition", "com.jetbrains.IntelliJ-IDEA-Community", "com.jetbrains.IntelliJ-IDEA-Ultimate", "jetbrains-idea-ce"),
    "pycharm": app("#5FE0A0", "#1FA05F", "code", "com.jetbrains.PyCharm-Community", "pycharm-community", "jetbrains-pycharm-ce", "jetbrains-pycharm"),
    "jetbrains-toolbox": app("#FF8A5A", "#C82A6A", "code"),
    "android-studio": app("#7FE0A0", "#2E9A5A", "code", "com.google.AndroidStudio"),
    "github-desktop": app("#6A6A7A", "#24292F", "branch", "io.github.shiftey.Desktop"),
    "gitg": app("#FF8A6A", "#D8432A", "branch", "org.gnome.gitg", "gitkraken", "com.axosoft.GitKraken", "git-cola"),
    "meld": app("#8CC88A", "#3F8A3C", "diff", "org.gnome.Meld", "kompare", "org.kde.kompare"),
    "kate": app("#6FB6FF", "#2A6ACC", "texteditor", "org.kde.kate", "kwrite", "org.kde.kwrite"),
    "gedit": app("#8CB8FF", "#3A6FD0", "texteditor", "org.gnome.gedit", "org.gnome.TextEditor", "gnome-text-editor", "mousepad", "org.xfce.mousepad", "featherpad", "xed", "pluma", "accessories-text-editor", "text-editor"),
    "docker-desktop": app("#5FB8FF", "#1A72D6", "whale"),
    "virt-manager": app("#7A9AC8", "#33507E", "vm", "org.virt_manager.virt-manager", "virtualbox", "org.virtualbox.VirtualBox", "VirtualBox", "org.gnome.Boxes", "gnome-boxes", "vmware-workstation", "quickemu", "quickgui"),
    "dbeaver": app("#B08A6A", "#6A4A2E", "database", "io.dbeaver.DBeaverCommunity", "dbeaver-ce"),
    "postman": app("#FF8A5A", "#E0521F", "send", "com.getpostman.Postman"),
    "insomnia": app("#9A7CFF", "#5A3FC8", "send", "rest.insomnia.Insomnia"),
    "godot": app("#6FB8E8", "#2E70A8", "gamepad", "org.godotengine.Godot", "godot4"),
    "cmake-gui": app("#7FA0C8", "#3A5A8A", "box", "CMakeSetup"),
    # -- terminals
    "kitty": app("#5A5A6E", "#22222E", "cat"),
    "alacritty": app("#FF9A5A", "#C8501F", "prompt", "Alacritty", "org.alacritty.Alacritty"),
    "foot": app("#6A6A7A", "#26262E", "prompt", "org.codeberg.dnkl.foot"),
    "wezterm": app("#6A7AF0", "#3036A8", "prompt", "org.wezfurlong.wezterm"),
    "com.mitchellh.ghostty": app("#7A7AFF", "#2E2EB8", "ghost", "ghostty"),
    "konsole": app("#4A4A5A", "#1A1A24", "prompt", "org.kde.konsole", "yakuake", "org.kde.yakuake"),
    "org.gnome.Terminal": app("#4A4A5A", "#1A1A24", "prompt", "gnome-terminal", "org.gnome.Console", "org.gnome.Ptyxis", "ptyxis", "kgx", "terminator", "tilix", "com.gexperts.Tilix", "xfce4-terminal", "org.xfce.terminal", "xterm", "urxvt", "utilities-terminal", "blackbox", "com.raggesilver.BlackBox"),
    # -- files
    "org.gnome.Nautilus": app("#8CB8FF", "#3A6FD0", "folder", "nautilus", "system-file-manager", "file-manager", "folder-manager"),
    "org.kde.dolphin": app("#5FB0FF", "#1A62C8", "dolphin", "dolphin", "system-file-manager-dolphin"),
    "thunar": app("#7FA8E8", "#3460B0", "folder", "Thunar", "org.xfce.thunar"),
    "nemo": app("#7FB0E8", "#3A6AB0", "folder", "nemo-app"),
    "pcmanfm": app("#7FB0E8", "#3A6AB0", "folder", "pcmanfm-qt", "caja", "spacefm", "doublecmd", "krusader", "org.kde.krusader"),
    "org.gnome.FileRoller": app("#C8A06A", "#8A622A", "archive", "file-roller", "ark", "org.kde.ark", "engrampa", "xarchiver", "peazip", "io.github.peazip.PeaZip", "utilities-file-archiver"),
    "baobab": app("#FF8A8A", "#C83A4A", "pie", "org.gnome.baobab", "filelight", "org.kde.filelight", "qdirstat", "disk-usage-analyzer"),
    # -- the system
    "htop": app("#5FD07A", "#1F7A3A", "bars", "btop", "btop++", "nvtop", "glances"),
    "org.gnome.SystemMonitor": app("#6FD0A8", "#1F8A62", "pulse", "gnome-system-monitor", "utilities-system-monitor", "plasma-systemmonitor", "org.kde.plasma-systemmonitor", "ksysguard", "missioncenter", "io.missioncenter.MissionCenter", "net.nokyan.Resources", "xfce4-taskmanager", "lxtask", "qps"),
    "gparted": app("#FF8A6A", "#C83A2A", "disk", "org.gnome.DiskUtility", "gnome-disks", "partitionmanager", "org.kde.partitionmanager", "drive-harddisk-app"),
    "timeshift": app("#6FA8D8", "#2A5F98", "clockback", "timeshift-gtk", "org.gnome.DejaDup", "deja-dup", "pika-backup", "org.gnome.World.PikaBackup", "vorta", "com.borgbase.Vorta", "snapper-gui"),
    "org.gnome.Software": app("#8CB8FF", "#3A62D0", "bag", "gnome-software", "system-software-install", "system-software-update", "software-store", "plasmadiscover", "org.kde.discover", "pamac", "pamac-manager", "pamac-updater", "octopi", "bauh", "io.github.flattool.Warehouse", "warehouse", "softwarecenter", "get-hot-new-stuff"),
    "com.github.tchx84.Flatseal": app("#6FB6FF", "#2A5FC8", "shield", "flatseal"),
    "preferences-system": app("#9A8CC8", "#5A4A90", "gear", "applications-system", "systemsettings", "org.kde.systemsettings", "gnome-control-center", "org.gnome.Settings", "xfce4-settings-manager", "lxqt-config", "preferences-desktop", "gnome-tweaks", "org.gnome.tweaks", "dconf-editor", "ca.desrt.dconf-editor", "nwg-look", "qt5ct", "qt6ct", "kvantum", "kvantummanager", "lxappearance"),
    "preferences-system-network": app("#7FA8FF", "#3A5FD0", "wifi", "nm-connection-editor", "preferences-system-network-connection", "network-manager", "nm-applet", "networkmanager", "preferences-system-network-proxy"),
    "blueman": app("#6FA8FF", "#1F5FD0", "bluetooth", "blueman-manager", "preferences-system-bluetooth", "blueberry", "bluedevil", "overskride", "io.github.kaii_lb.Overskride"),
    "printer": app("#8CA0B8", "#4A5A70", "printer", "system-config-printer", "cups", "printer-network", "org.gnome.Settings-printers", "print-manager"),
    "nvidia-settings": app("#8AE04A", "#4A9A0A", "chip", "corectrl", "org.corectrl.CoreCtrl", "lact", "io.github.ilya_zlobintsev.LACT", "hwloc", "cpu-x", "io.github.thetumultuousunicornofdarkness.cpu-x", "hardinfo", "hardinfo2", "kinfocenter", "org.kde.kinfocenter", "hwinfo"),
    "openrgb": app("#FF6AA8", "#7A3AE0", "fan", "org.openrgb.OpenRGB", "coolercontrol", "org.coolercontrol.CoolerControl", "fancontrol"),
    "tuned": app("#FFC25A", "#D8841F", "lightning", "tuned-gui", "power-profiles", "power-statistics", "org.gnome.PowerStats", "gnome-power-statistics", "auto-cpufreq", "tlpui", "com.github.d4nj1.tlpui"),
    "seahorse": app("#E0B45A", "#9A6A1F", "key", "org.gnome.seahorse.Application", "kwalletmanager", "kwalletmanager5", "org.kde.kwalletmanager", "kleopatra", "org.kde.kleopatra", "dialog-password", "pinentry", "password-manager", "gcr-prompter"),
    "keepassxc": app("#7FD07A", "#2E8A3A", "vault", "org.keepassxc.KeePassXC", "keepass", "keepass2"),
    "bitwarden": app("#5F8FFF", "#1A4FD0", "shield", "com.bitwarden.desktop", "bitwarden-desktop"),
    "proton-pass": app("#A88CFF", "#6D4AFF", "shield", "me.proton.Pass", "proton-vpn", "protonvpn", "com.protonvpn.www", "protonvpn-app", "proton-mail", "me.proton.Mail"),
    "1password": app("#5FA0FF", "#1A5FD0", "key", "com.1password.1Password"),
    "nextcloud": app("#5FB8FF", "#0A7ACC", "cloud", "com.nextcloud.desktopclient.nextcloud", "Nextcloud"),
    "syncthing": app("#5FB8E8", "#1F7AB0", "sync", "syncthing-gtk", "syncthingtray", "me.kozec.syncthingtk", "io.github.martchus.syncthingtray"),
    "dropbox": app("#5FA8FF", "#0A61FE", "box", "com.dropbox.Client"),
    "megasync": app("#FF6A6A", "#D8272E", "cloud", "nz.mega.MEGAsync"),
    "insync": app("#6FB0FF", "#2A6AD0", "sync"),
    "kdeconnect": app("#6FB0FF", "#2A66C8", "phone", "org.kde.kdeconnect.app", "kdeconnect-app", "kdeconnect-indicator", "org.kde.kdeconnect", "gsconnect", "valent", "ca.andyholmes.Valent"),
    "localsend": app("#5FD0C8", "#139A92", "airdrop", "org.localsend.localsend_app", "localsend_app", "app.drey.Warp", "com.github.blackhole89.warpinator", "warpinator", "org.x.Warpinator"),
    "qbittorrent": app("#6FA8FF", "#2A5FC8", "torrent", "org.qbittorrent.qBittorrent", "transmission", "transmission-gtk", "transmission-qt", "com.transmissionbt.Transmission", "deluge", "org.deluge_torrent.deluge", "fragments", "de.haeckerfelix.Fragments", "ktorrent", "org.kde.ktorrent", "motrix", "persepolis"),
    "gnome-calculator": app("#8C8CA0", "#4A4A5E", "calc", "org.gnome.Calculator", "kcalc", "org.kde.kcalc", "qalculate-gtk", "qalculate", "io.github.Qalculate", "galculator", "accessories-calculator", "speedcrunch"),
    "org.gnome.Calendar": app("#FF8A6A", "#D84A3A", "calendar", "gnome-calendar", "korganizer", "org.kde.korganizer", "merkuro-calendar", "office-calendar", "evolution-calendar"),
    "org.gnome.clocks": app("#7F8AB0", "#3C4670", "clock", "gnome-clocks", "kclock", "org.kde.kclock", "alarm-clock", "preferences-system-time", "time-admin"),
    "org.gnome.Weather": app("#7FC8FF", "#2E86D8", "weather", "gnome-weather", "kweather", "org.kde.kweather", "com.gitlab.bitseater.meteo"),
    "org.gnome.Maps": app("#7FD08A", "#2E8A4A", "pin", "gnome-maps", "marble", "org.kde.marble", "map-globe"),
    "org.gnome.Contacts": app("#9A8CE0", "#5A48A8", "person", "gnome-contacts", "kaddressbook", "org.kde.kaddressbook", "x-office-address-book"),
    "font-manager": app("#B08CF0", "#6A42B8", "font", "org.gnome.font-viewer", "gnome-font-viewer", "org.gnome.FontManager", "fontmatrix", "kfontview", "org.gnome.Characters", "gnome-characters", "kcharselect", "org.kde.kcharselect", "gucharmap", "accessories-character-map"),
    "flameshot": app("#FF8A6A", "#C83A2A", "crop", "org.flameshot.Flameshot", "spectacle", "org.kde.spectacle", "gnome-screenshot", "org.gnome.Screenshot", "ksnip", "org.ksnip.ksnip", "swappy", "satty", "com.gabm.satty", "accessories-screenshot", "applets-screenshooter", "kooha", "io.github.seadve.Kooha", "com.uploadedlobster.peek", "gpu-screen-recorder", "com.dec05eba.gpu_screen_recorder", "simplescreenrecorder"),
    "orca": app("#7FA0E0", "#3A5AB0", "accessory", "preferences-desktop-accessibility", "onboard", "org.gnome.Orca"),
    "help-browser": app("#8CA0E0", "#4A5AB0", "help", "yelp", "org.gnome.Yelp", "khelpcenter", "org.kde.khelpcenter"),
    "org.gnome.Logs": app("#8C8CA0", "#4A4A5E", "search", "gnome-logs", "ksystemlog", "org.kde.ksystemlog", "catfish", "org.xfce.catfish", "fsearch", "io.github.cboxdoerfer.FSearch", "recoll"),
    "lock-screen": app("#8C8CA0", "#3C3C50", "lock", "system-lock-screen", "xscreensaver", "light-locker", "hyprlock", "swaylock"),
    "nwg-displays": app("#7FA8FF", "#3A5FD0", "vm", "wdisplays", "arandr", "kanshi", "preferences-desktop-display"),
    # -- games
    "steam": app("#4A6A9A", "#162A48", "steam", "com.valvesoftware.Steam", "steam-native", "steam-runtime", "steamlink", "com.valvesoftware.SteamLink"),
    "lutris": app("#FFB04A", "#D86A1F", "otter", "net.lutris.Lutris"),
    "heroic": app("#5FC8FF", "#1A72C8", "helmet", "com.heroicgameslauncher.hgl", "heroic-games-launcher"),
    "bottles": app("#FF8A8A", "#C8354A", "bottle", "com.usebottles.bottles"),
    "wine": app("#C84A5A", "#701A2A", "wine", "wine-winecfg", "winecfg", "winetricks", "protontricks", "com.github.Matoking.protontricks", "q4wine"),
    "net.davidotek.pupgui2": app("#FF6A8A", "#B82A5A", "rocket", "protonup-qt", "protonplus", "com.vysp3r.ProtonPlus"),
    "org.prismlauncher.PrismLauncher": app("#7FD07A", "#2E8A3A", "grassblock", "prismlauncher", "minecraft-launcher", "com.mojang.Minecraft", "multimc", "org.polymc.PolyMC", "atlauncher", "modrinth-app", "com.modrinth.ModrinthApp"),
    "retroarch": app("#6A6A7A", "#26262E", "joystick", "org.libretro.RetroArch"),
    "dolphin-emu": app("#6FB6FF", "#2A6AD0", "gamepad", "org.DolphinEmu.dolphin-emu"),
    "pcsx2": app("#6F8CFF", "#2F4AC8", "gamepad", "net.pcsx2.PCSX2", "PCSX2", "rpcs3", "net.rpcs3.RPCS3", "ppsspp", "org.ppsspp.PPSSPP", "duckstation", "org.duckstation.DuckStation"),
    "ryujinx": app("#FF6A6A", "#2F6AE0", "gamepad", "org.ryujinx.Ryujinx", "yuzu", "suyu", "citra", "melonDS", "net.kuribo64.melonDS", "cemu", "info.cemu.Cemu", "xemu", "app.xemu.xemu", "mgba", "io.mgba.mGBA", "dosbox", "dosbox-staging", "scummvm", "org.scummvm.ScummVM"),
    "itch": app("#FF6A6A", "#D8262E", "gamepad", "io.itch.itch"),
    "gamehub": app("#7F8CFF", "#3F48C8", "gamepad", "com.github.tkashkin.gamehub", "cartridges", "page.kramo.Cartridges", "playnite", "minigalaxy", "io.github.sharkwouter.Minigalaxy", "gamemode", "mangohud", "goverlay", "io.github.benjamimgois.goverlay", "gamescope"),
    "discover-overlay": app("#8C96FF", "#5865F2", "gamechat"),
    # -- drawing tablets, decks, mice
    "opentabletdriver": app("#8C9AFF", "#4A54C8", "tablet", "otd", "otd-gui", "net.opentabletdriver.OpenTabletDriver", "wacom", "kcm_wacomtablet", "xp-pen", "pentablet", "huion", "huiontablet"),
    "com.core447.StreamController": app("#5A5A6E", "#1E1E2A", "keys", "streamcontroller", "streamdeck", "com.elgato.StreamDeck", "streamdeck-ui", "boatswain", "com.feaneron.Boatswain"),
    "piper": app("#7FB0E8", "#3A6AB0", "mouse", "org.freedesktop.Piper", "solaar", "oversteer", "org.berarma.Oversteer"),
    "input-keyboard": app("#8C8CA0", "#4A4A5E", "keys", "preferences-desktop-keyboard", "keymapp", "input-remapper", "input-remapper-gtk"),
    # -- small helpers
    "chatgpt": app("#3A3D40", "#101214", "chat", "openai-chatgpt", "com.openai.chatgpt", "chatgpt-desktop", "io.github.lencx.ChatGPT"),
    "claude-desktop": app("#D97757", "#B5532F", "chat", "claude", "com.anthropic.Claude", "anthropic-claude"),
    "gay.pancake.lsfg-vk-ui": app("#6FB0FF", "#2A5FD0", "frames", "lsfg-vk", "lsfg-vk-ui", "lossless-scaling"),
    "heaptrack": app("#FF8A5A", "#C8452A", "heap", "org.kde.heaptrack", "heaptrack_gui", "massif-visualizer", "org.kde.massif-visualizer"),
    "yazi": app("#F2B84A", "#C27A12", "duck", "yazi-fm"),
    "org.quickshell": app("#9A80FF", "#5B3FD0", "grid"),
    "wireshark": app("#5FA8E8", "#1F5FA8", "eye", "org.wireshark.Wireshark"),
    "nmap": app("#6A8AA8", "#2E4A68", "search", "zenmap"),
    "veracrypt": app("#5F8FD8", "#1F4A98", "lock"),
    "ventoy": app("#7FA0C8", "#3A5A8A", "disk", "ventoygui", "balena-etcher", "balenaEtcher", "io.gitlab.adhami3310.Impression", "usb-creator-gtk", "fedora-media-writer", "org.fedoraproject.MediaWriter"),
    "gnome-tweaks-wrench": app("#9A8CC8", "#5A4A90", "wrench", "utilities-system-tools"),
}


# ---- brands: their own logo, in white --------------------------------------------
# A drawn symbol says what an app does; for apps people know by their logo
# (Steam, Discord, Firefox, ...) the logo itself says more. It goes on the
# same tile, in the same white as the symbols, so the set stays one set.
def _logo(d):
    return lambda c: f'<path fill="{INK}" transform="scale(1.12) translate(-12 -12)" d="{d}"/>'


def _brand():
    import re
    from brands import BRAND, LOGOS
    for name, slug in BRAND.items():
        if name not in APPS or slug not in LOGOS:
            continue
        svg, names = APPS[name]
        top, bottom = re.findall(r'stop-color="(#[0-9A-Fa-f]{6})"', svg)[:2]
        APPS[name] = (tile(top, bottom, _logo(LOGOS[slug])), names)


_brand()
