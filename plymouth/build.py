#!/usr/bin/env python3
"""Draws the pictures of the Voidline boot splash (Plymouth).

The splash is one shape in the middle that keeps changing: a cookie
becomes a flower, a clover, a soft square and a five-lobed cookie, and back,
changing colour and turning once while it goes. Plymouth cannot draw shapes,
so every step is drawn here as a picture (morph-000.png ...) and the script
only shows them one after another.

The pictures are drawn twice as large as they appear on a 1080p screen and
scaled down at boot, so they stay sharp on HiDPI. splash.bmp is the first
step on black, for the firmware's moment before Plymouth (systemd-stub
--splash), so the two meet without a jump.

Needs PySide6 (only to rebuild them; the pictures are in the repository):

    python3 build.py            writes into ./voidline
"""
import math
import os
import sys

from PySide6.QtCore import QPointF, QRectF, Qt
from PySide6.QtGui import (QBrush, QColor, QFont, QGuiApplication, QImage, QLinearGradient, QPainter,
                           QPainterPath, QPen, QRadialGradient)

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "voidline")
INK = QColor("#F2EEF9")
LILAC = QColor("#8E6BFF")
LILAC_TOP = QColor("#B29DFF")

# The shapes, as a radius for each angle (1 = the circle), and their colours.
def cookie(lobes, depth):
    return lambda a: 1 - depth + depth * math.cos(lobes * a)


def squircle(a, p=4.0):
    # A soft square with its corners on the diagonals, scaled to the same size.
    c, s = abs(math.cos(a)), abs(math.sin(a))
    return 0.93 / (c ** p + s ** p) ** (1 / p)


SHAPES = [
    (cookie(9, 0.06), ("#B29DFF", "#6A4FD8")),   # cookie
    (cookie(8, 0.14), ("#F6A8D0", "#C9558F")),   # flower
    (cookie(4, 0.22), ("#7FE3EB", "#2FA6A0")),   # clover
    (squircle, ("#F0CE86", "#C98F2E")),          # soft square
    (cookie(5, 0.12), ("#C6B6FF", "#7A5CF0")),   # five lobes
]
HOLD = 14           # frames a shape stays (still turning)
MORPH = 22          # frames to become the next one
CANVAS = 400        # px, at twice the 1080p size
RADIUS = 150


def ease(x):
    return 0.5 - 0.5 * math.cos(math.pi * x)


def mix(c1, c2, k):
    a, b = QColor(c1), QColor(c2)
    return QColor(round(a.red() + (b.red() - a.red()) * k), round(a.green() + (b.green() - a.green()) * k),
                  round(a.blue() + (b.blue() - a.blue()) * k))


def shape_path(f, turn, size, cx, cy):
    path = QPainterPath()
    n = 360
    for i in range(n + 1):
        a = 2 * math.pi * i / n
        r = size * f(a - turn)
        pt = QPointF(cx + r * math.cos(a), cy + r * math.sin(a))
        path.moveTo(pt) if i == 0 else path.lineTo(pt)
    path.closeSubpath()
    return path


def draw_shape(p, f, colours, turn, cx, cy, size):
    top, bottom = colours
    g = QLinearGradient(cx, cy - size, cx, cy + size)
    g.setColorAt(0, QColor(top))
    g.setColorAt(1, QColor(bottom))
    p.setPen(Qt.NoPen)
    p.setBrush(QBrush(g))
    p.drawPath(shape_path(f, turn, size, cx, cy))
    # The void in the middle.
    p.setBrush(QColor("#07060B"))
    p.drawEllipse(QPointF(cx, cy), size * 0.30, size * 0.30)


def frames():
    """(radius function, colours, turn) for every step of one round."""
    total = len(SHAPES) * (HOLD + MORPH)
    out = []
    for i, (f, col) in enumerate(SHAPES):
        g, gcol = SHAPES[(i + 1) % len(SHAPES)]
        for k in range(HOLD + MORPH):
            step = i * (HOLD + MORPH) + k
            turn = 2 * math.pi * step / total
            if k < HOLD:
                out.append((f, col, turn))
            else:
                m = ease((k - HOLD + 1) / (MORPH + 1))
                out.append((lambda a, f=f, g=g, m=m: f(a) * (1 - m) + g(a) * m,
                            (mix(col[0], gcol[0], m).name(), mix(col[1], gcol[1], m).name()), turn))
    return out


def canvas(w, h):
    im = QImage(w, h, QImage.Format_ARGB32_Premultiplied)
    im.fill(Qt.transparent)
    p = QPainter(im)
    p.setRenderHint(QPainter.Antialiasing)
    p.setRenderHint(QPainter.TextAntialiasing)
    return im, p


def save(im, p, name):
    p.end()
    im.save(os.path.join(OUT, name))


def glow(p, cx, cy, r):
    rg = QRadialGradient(cx, cy, r)
    rg.setColorAt(0.0, QColor(142, 107, 255, 120))
    rg.setColorAt(0.4, QColor(142, 107, 255, 45))
    rg.setColorAt(1.0, QColor(142, 107, 255, 0))
    p.setPen(Qt.NoPen)
    p.setBrush(QBrush(rg))
    p.drawEllipse(QPointF(cx, cy), r, r)


def main():
    QGuiApplication(sys.argv)
    os.makedirs(OUT, exist_ok=True)
    steps = frames()
    for i, (f, col, turn) in enumerate(steps):
        im, p = canvas(CANVAS, CANVAS)
        draw_shape(p, f, col, turn, CANVAS / 2, CANVAS / 2, RADIUS)
        save(im, p, f"morph-{i:03d}.png")

    # The glow behind the shape; it breathes in the script.
    im, p = canvas(900, 900)
    glow(p, 450, 450, 450)
    save(im, p, "glow.png")

    # The word.
    im, p = canvas(420, 60)
    font = QFont("Sans Serif")
    font.setPixelSize(30)
    font.setWeight(QFont.Bold)
    font.setLetterSpacing(QFont.AbsoluteSpacing, 14)
    p.setFont(font)
    p.setPen(INK)
    p.drawText(QRectF(0, 0, 420, 60), Qt.AlignCenter, "VOIDLINE")
    save(im, p, "word.png")

    # Three small dots that light up in turn while booting.
    for name, alpha in (("dot", 60), ("dot-on", 255)):
        im, p = canvas(24, 24)
        p.setPen(Qt.NoPen)
        p.setBrush(QColor(242, 238, 249, alpha))
        p.drawEllipse(QRectF(2, 2, 20, 20))
        save(im, p, name + ".png")

    # The password field, a cookie per character, and a lock.
    im, p = canvas(840, 120)
    p.setBrush(QColor(28, 25, 36, 235))
    p.setPen(QPen(LILAC, 4))
    p.drawRoundedRect(QRectF(2, 2, 836, 116), 58, 58)
    save(im, p, "field.png")
    im, p = canvas(40, 40)
    p.setPen(Qt.NoPen)
    p.setBrush(LILAC_TOP)
    p.drawPath(shape_path(cookie(6, 0.14), 0, 18, 20, 20))
    save(im, p, "bullet.png")
    im, p = canvas(64, 64)
    p.setPen(QPen(LILAC_TOP, 5, Qt.SolidLine, Qt.RoundCap))
    p.setBrush(Qt.NoBrush)
    p.drawArc(QRectF(18, 8, 28, 30), 0, 180 * 16)
    p.drawLine(18, 23, 18, 30)
    p.drawLine(46, 23, 46, 30)
    p.setPen(Qt.NoPen)
    p.setBrush(LILAC_TOP)
    p.drawRoundedRect(QRectF(12, 28, 40, 30), 8, 8)
    save(im, p, "lock.png")

    # The firmware splash: the first step with its glow, on black, at the
    # size it has on a 1600 px tall screen (systemd-stub does not scale).
    k = 1600 / 2160
    size = 720
    bmp = QImage(size, size, QImage.Format_RGB32)
    bmp.fill(QColor(0, 0, 0))
    p = QPainter(bmp)
    p.setRenderHint(QPainter.Antialiasing)
    glow(p, size / 2, size / 2, 450 * k)
    f, col, turn = steps[0]
    draw_shape(p, f, col, turn, size / 2, size / 2, RADIUS * k)
    p.end()
    bmp.convertToFormat(QImage.Format_RGB888).save(os.path.join(OUT, "splash.bmp"), "BMP")
    print(len(steps), "steps drawn into", OUT)


if __name__ == "__main__":
    main()
