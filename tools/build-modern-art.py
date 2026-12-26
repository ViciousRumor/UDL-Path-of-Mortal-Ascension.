#!/usr/bin/env python3
"""Draws the art of the Modern skin for the Black Ledger addon, from the approved design in design/final-look.

The game draws no rounded corners, fades or soft washes from code, so each is a small picture. White shapes are
tinted by the addon. Washes and the gold ramp carry their own colors. The emblem is the approved artwork, only
made smaller. Icons are drawn by tools/build-modern-icons.cjs. Run from the repository root:

    python3 tools/build-modern-art.py
"""
import math
import os
import struct

import numpy as np
from PIL import Image

OUT = os.path.join("addon", "UDLBlackLedger", "Media", "Modern")
W = 736                      # the window's width in the design
GROUND, PANEL, CRIMSON, SOFT = (0x0D, 0x0C, 0x0B), (0x1C, 0x19, 0x16), (0x6B, 0x03, 0x01), (0x34, 0x12, 0x10)
CONTROL = (0x25, 0x21, 0x1C)
GOLD, BORDER, DIVIDER = (0xD8, 0xC5, 0xA7), (0x82, 0x60, 0x3C), (0x41, 0x33, 0x26)


def save(name, rgba):
    """rgba: height x width x 4 floats from 0 to 1, top row first. The file starts at the bottom row."""
    a = np.clip(np.asarray(rgba, dtype=float), 0, 1)
    h, w = a.shape[:2]
    out = (a[::-1, :, [2, 1, 0, 3]] * 255 + .5).astype(np.uint8)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8)
    with open(os.path.join(OUT, name), "wb") as f:
        f.write(header + out.tobytes())


def grid(w, h, x0, y0, x1, y1):
    """Pixel centers of a w by h picture laid over the design box x0..x1, y0..y1."""
    xs = x0 + (np.arange(w) + .5) / w * (x1 - x0)
    ys = y0 + (np.arange(h) + .5) / h * (y1 - y0)
    return np.meshgrid(xs, ys)


def over(top, under):
    """Straight-alpha 'over' of two pictures."""
    ta, ua = top[..., 3:4], under[..., 3:4]
    a = ta + ua * (1 - ta)
    c = (top[..., :3] * ta + under[..., :3] * ua * (1 - ta)) / np.maximum(a, 1e-6)
    return np.concatenate([c, a], axis=-1)


def flat(color, alpha):
    c = np.empty(alpha.shape + (4,))
    for i in range(3):
        c[..., i] = color[i] / 255
    c[..., 3] = alpha
    return c


def top_back(x, y):
    """The top of the window: panel fading to ground over 260, with the crimson wash behind the emblem."""
    base = flat(PANEL, np.clip(1 - y / 260, 0, 1))
    d = np.hypot((x - .18 * W) / (.70 * W), y / 260)
    wash = flat(CRIMSON, .42 * np.clip(1 - d / .7, 0, 1))
    return over(wash, base)


def bottom_wash(x, y):
    """The muted wash in the bottom right corner. x, y: distance left of and above that corner."""
    d = np.hypot(x / (.60 * W), y / 240)
    return flat(SOFT, .85 * np.clip(1 - d / .7, 0, 1))


def rounded(x, y, w, h, r):
    """Coverage of a rounded box w by h at the origin. x, y in the same units."""
    qx = np.abs(x - w / 2) - (w / 2 - r)
    qy = np.abs(y - h / 2) - (h / 2 - r)
    d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
    return d


def cov(d, px):
    """Signed distance to coverage. px: one texel in design units."""
    return np.clip(.5 - d / px, 0, 1)


def white(alpha):
    return flat((255, 255, 255), alpha)


def ramp(t):
    """The window edge: gold, bronze, dark, bronze, gold along the diagonal."""
    stops = [(0, GOLD), (.16, BORDER), (.5, DIVIDER), (.84, BORDER), (1, GOLD)]
    out = np.zeros(t.shape + (4,))
    for i in range(3):
        out[..., i] = np.interp(t, [s[0] for s in stops], [s[1][i] / 255 for s in stops])
    out[..., 3] = 1
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    # The window back. Smooth, so small pictures stretched over the window do. The corners are cut at full size.
    x, y = grid(256, 128, 0, 0, W, 260)
    save("Top.tga", top_back(x, y))
    for name, left in (("CornerTL.tga", True), ("CornerTR.tga", False)):
        cx, cy = grid(32, 32, 0, 0, 16, 16)
        gx = cx if left else W - 16 + cx
        pic = top_back(gx, cy)
        # A quarter circle, a little inside the window's own corner so nothing shows past the edge.
        d = np.hypot((16 - cx) if left else cx, 16 - cy) - 15.25
        pic[..., 3] *= cov(d, .5)
        save(name, pic)
    x, y = grid(128, 64, 320, 176, 0, 0)
    save("Bottom.tga", bottom_wash(x, y))
    cx, cy = grid(32, 32, 0, 0, 16, 16)
    pic = bottom_wash(16 - cx, 16 - cy)
    pic[..., 3] *= cov(np.hypot(cx, cy) - 15.25, .5)
    save("CornerBR.tga", pic)
    # The gold ramp of the edge, across and down.
    t = np.tile((np.arange(256) + .5) / 256, (4, 1))
    save("RampH.tga", ramp(t))
    save("RampV.tga", ramp(t.T))
    # The corners of the edge: a circle line, 16 in radius and 1 wide, cut into four.
    x, y = grid(64, 64, 0, 0, 32, 32)
    r = np.hypot(x - 16, y - 16)
    save("EdgeRing.tga", white(cov(r - 16, .5) * cov(15 - r, .5)))
    # The rule under the title bar: full in the middle, fading at both ends.
    u = (np.arange(256) + .5) / 256
    save("Rule.tga", white(np.tile(np.clip(np.minimum(u, 1 - u) / .2, 0, 1), (4, 1))))
    # Tabs, 24 tall with corners of 7. Drawn as left half, a stretched middle column and right half.
    s = 24 / 64
    x, y = grid(64, 64, 0, 0, 24, 24)
    d = rounded(x, y, 24, 24, 7)
    save("Tab.tga", white(cov(d, s)))
    save("TabEdge.tga", white(cov(d, s) * cov(-d - 1, s)))
    on = np.empty(x.shape + (4,))
    for i in range(3):
        on[..., i] = (CRIMSON[i] + (SOFT[i] - CRIMSON[i]) * y / 24) / 255
    on[..., 3] = cov(d, s)
    save("TabOn.tga", on)
    # The faint glow around a crimson button and the open tab: 5 out, corners of 7, drawn white and tinted.
    s = 12 / 32
    x, y = grid(64, 64, -5, -5, 19, 19)
    d = np.maximum(rounded(x, y, 14, 14, 7), 0)
    save("Glow.tga", white(np.exp(-d * d / 12.5) * np.clip(5 - d, 0, 1)))
    # Round buttons and the search pill, 28 tall.
    s = 28 / 64
    x, y = grid(64, 64, 0, 0, 28, 28)
    d = np.hypot(x - 14, y - 14) - 14
    save("Round.tga", white(cov(d, s)))
    save("RoundEdge.tga", white(cov(d, s) * cov(-d - 1, s)))
    # The open row in the list of screens, 150 by 21: crimson fading to the right, a gold bar on the left.
    x, y = grid(256, 32, 0, 0, 150, 21)
    d = rounded(x, y, 150, 21, 6)
    row = flat(CRIMSON, .9 * np.clip(1 - x / 150, 0, 1))
    bar = flat(GOLD, (x < 2).astype(float))
    row = over(bar, row)
    row[..., 3] *= cov(d, 150 / 256)
    save("RowOn.tga", row)
    # The emblem's ring, 64 by 64 with the ring 48 across: a dark plate, a gold line, a dark gap and a bronze line.
    x, y = grid(128, 128, 0, 0, 64, 64)
    r = np.hypot(x - 32, y - 32)
    px = .5
    k = np.clip(r / 24 / .72, 0, 1)
    plate = np.empty(x.shape + (4,))
    for i in range(3):
        plate[..., i] = (SOFT[i] + (GROUND[i] - SOFT[i]) * k) / 255
    plate[..., 3] = cov(r - 24, px)
    ring = flat(GOLD, cov(r - 24, px) * cov(23 - r, px))
    gap = flat(GROUND, cov(r - 26, px) * cov(24 - r, px))
    outer = flat(BORDER, cov(r - 27, px) * cov(26 - r, px))
    shadow = flat((0, 0, 0), .7 * np.clip(1 - (np.hypot(x - 32, y - 34) - 24) / 8, 0, 1) ** 2 * (r >= 26))
    pic = shadow
    for layer in (plate, gap, outer, ring):
        pic = over(layer, pic)
    save("Ring.tga", pic)
    # 0.243.0: the back of a floating piece, 48 by 48 with corners of 9: control color fading down to the ground.
    x, y = grid(64, 64, 0, 0, 48, 48)
    pic = np.empty(x.shape + (4,))
    for i in range(3):
        pic[..., i] = (CONTROL[i] + (GROUND[i] - CONTROL[i]) * y / 48) / 255
    pic[..., 3] = cov(rounded(x, y, 48, 48, 9), 48 / 64)
    save("Float.tga", pic)
    # The Favor ring in sixteen steps, four to a row, 36 across with a line of 4. Step n of 16 is filled clockwise from the top.
    sheet = np.zeros((256, 256, 4))
    x, y = grid(64, 64, 0, 0, 36, 36)
    r, turn = np.hypot(x - 18, y - 18), (np.degrees(np.arctan2(x - 18, 18 - y)) % 360) / 360
    band = cov(r - 16, 36 / 64) * cov(12 - r, 36 / 64)
    for n in range(16):
        part = band * np.clip((((n + 1) / 16 - turn) * 2 * np.pi * 14) / (36 / 64) + .5, 0, 1)
        sheet[(n // 4) * 64:(n // 4) * 64 + 64, (n % 4) * 64:(n % 4) * 64 + 64] = white(part)
    save("Arc.tga", sheet)
    # The approved emblem, made smaller and centered on a clear square. The artwork is not changed.
    art = Image.open(os.path.join("design", "final-look", "emblem", "UDL emblem master.png")).convert("RGBA")
    for size in (128, 256):
        scale = size / max(art.size)
        small = art.resize((round(art.width * scale), round(art.height * scale)), Image.LANCZOS)
        sq = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        sq.paste(small, ((size - small.width) // 2, (size - small.height) // 2))
        save("Emblem%d.tga" % size, np.asarray(sq, dtype=float) / 255)


if __name__ == "__main__":
    import sys
    if len(sys.argv) == 3 and sys.argv[1] == "--icons":
        # White line icons on clear, from tools/build-modern-icons.cjs.
        save("Icons.tga", np.asarray(Image.open(sys.argv[2]).convert("RGBA"), dtype=float) / 255)
    else:
        main()
