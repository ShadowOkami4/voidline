#!/usr/bin/env python3
"""Draws the pictures of the Voidline boot splash (Plymouth).

The splash script (voidline/voidline.script) moves and turns these; it
cannot draw shapes itself. They are drawn twice as large as they appear on
a 1080p screen and scaled down at boot, so they stay sharp on HiDPI.

Needs PySide6 (only to rebuild them; the PNGs are in the repository):

    python3 build.py            writes into ./voidline
"""
import math
import os
import sys

from PySide6.QtCore import QPointF, QRectF, Qt
from PySide6.QtGui import (QBrush, QColor, QFont, QGuiApplication, QImage, QLinearGradient, QPainter,
                           QPainterPath, QPen, QRadialGradient)

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "voidline")
LILAC_TOP = QColor("#B29DFF")
LILAC = QColor("#8E6BFF")
DEEP = QColor("#5B43C9")
VOID = QColor("#07060B")
CYAN = QColor("#4FD1DC")
INK = QColor("#F2EEF9")


def canvas(w, h):
    im = QImage(w, h, QImage.Format_ARGB32_Premultiplied)
    im.fill(Qt.transparent)
    p = QPainter(im)
    p.setRenderHint(QPainter.Antialiasing)
    p.setRenderHint(QPainter.TextAntialiasing)
    return im, p


def cookie_path(cx, cy, r, lobes, depth):
    path = QPainterPath()
    n = 360
    for i in range(n + 1):
        a = 2 * math.pi * i / n
        k = r * (1 - depth + depth * math.cos(lobes * a))
        pt = QPointF(cx + k * math.cos(a), cy + k * math.sin(a))
        path.moveTo(pt) if i == 0 else path.lineTo(pt)
    path.closeSubpath()
    return path


def save(im, p, name):
    p.end()
    im.save(os.path.join(OUT, name))


def main():
    QGuiApplication(sys.argv)
    os.makedirs(OUT, exist_ok=True)

    # The turning cookie: lilac with a soft shine, a faint outer shell.
    im, p = canvas(560, 560)
    p.setPen(Qt.NoPen)
    p.setBrush(QColor(142, 107, 255, 46))
    p.drawPath(cookie_path(280, 280, 276, 9, 0.045))
    g = QLinearGradient(0, 40, 0, 520)
    g.setColorAt(0, LILAC_TOP)
    g.setColorAt(1, DEEP)
    p.setBrush(QBrush(g))
    p.drawPath(cookie_path(280, 280, 236, 9, 0.06))
    save(im, p, "cookie.png")

    # The void in the middle, ringed in cyan.
    im, p = canvas(260, 260)
    p.setPen(Qt.NoPen)
    p.setBrush(VOID)
    p.drawEllipse(QPointF(130, 130), 92, 92)
    p.setBrush(Qt.NoBrush)
    p.setPen(QPen(CYAN, 5))
    p.drawEllipse(QPointF(130, 130), 92, 92)
    save(im, p, "void.png")

    # A cyan glow that breathes behind the ring.
    im, p = canvas(360, 360)
    rg = QRadialGradient(180, 180, 180)
    rg.setColorAt(0.45, QColor(79, 209, 220, 150))
    rg.setColorAt(0.62, QColor(79, 209, 220, 40))
    rg.setColorAt(1.0, QColor(79, 209, 220, 0))
    p.setPen(Qt.NoPen)
    p.setBrush(QBrush(rg))
    p.drawEllipse(QRectF(0, 0, 360, 360))
    save(im, p, "glow.png")

    # Small shapes on their orbits, in the wallpaper's colours.
    for name, colour, lobes, depth in (("dot-pink", "#F08CC0", 5, 0.16), ("dot-cyan", "#4FD1DC", 8, 0.08),
                                       ("dot-lilac", "#B29DFF", 4, 0.14), ("dot-amber", "#E0B45A", 6, 0.12)):
        im, p = canvas(72, 72)
        p.setPen(Qt.NoPen)
        p.setBrush(QColor(colour))
        p.drawPath(cookie_path(36, 36, 33, lobes, depth))
        save(im, p, name + ".png")

    # One orbit line, a thin ring.
    im, p = canvas(1000, 1000)
    p.setBrush(Qt.NoBrush)
    p.setPen(QPen(QColor(242, 238, 249, 22), 2))
    p.drawEllipse(QPointF(500, 500), 497, 497)
    save(im, p, "orbit.png")

    # The word.
    im, p = canvas(420, 60)
    f = QFont("Sans Serif")
    f.setPixelSize(34)
    f.setWeight(QFont.Bold)
    f.setLetterSpacing(QFont.AbsoluteSpacing, 14)
    p.setFont(f)
    p.setPen(INK)
    p.drawText(QRectF(0, 0, 420, 60), Qt.AlignCenter, "VOIDLINE")
    save(im, p, "word.png")

    # Progress: a track and its fill, both pills.
    for name, colour in (("track", QColor(242, 238, 249, 36)), ("fill", LILAC_TOP)):
        im, p = canvas(400, 12)
        p.setPen(Qt.NoPen)
        p.setBrush(colour)
        p.drawRoundedRect(QRectF(0, 0, 400, 12), 6, 6)
        save(im, p, name + ".png")

    # The password field: a glassy pill with a lilac edge, and a cookie per character.
    im, p = canvas(840, 120)
    p.setBrush(QColor(28, 25, 36, 235))
    p.setPen(QPen(LILAC, 4))
    p.drawRoundedRect(QRectF(2, 2, 836, 116), 58, 58)
    save(im, p, "field.png")
    im, p = canvas(40, 40)
    p.setPen(Qt.NoPen)
    p.setBrush(LILAC_TOP)
    p.drawPath(cookie_path(20, 20, 18, 6, 0.14))
    save(im, p, "bullet.png")
    # A lock glyph for the field.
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
    print("drawn into", OUT)


if __name__ == "__main__":
    main()
