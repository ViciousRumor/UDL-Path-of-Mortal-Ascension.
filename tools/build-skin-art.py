#!/usr/bin/env python3
"""Draws the skin art for the Black Ledger addon: white shapes with soft edges, tinted by the addon.

Each file is a square, uncompressed 32-bit TGA that the addon cuts into nine pieces, so one small
picture draws a panel of any size with round corners. Run from the repository root:

    python3 tools/build-skin-art.py
"""
import math
import os
import struct

OUT = os.path.join("addon", "UDLBlackLedger", "Media", "Skin")


def distance(x, y, size, inset, radius):
    """Signed distance from a point to a rounded square: below zero inside it."""
    half = size / 2 - inset
    qx = abs(x - size / 2) - (half - radius)
    qy = abs(y - size / 2) - (half - radius)
    outside = math.hypot(max(qx, 0), max(qy, 0))
    return outside + min(max(qx, qy), 0) - radius


def cover(d):
    return max(0.0, min(1.0, 0.5 - d))


def write(name, size, pixel):
    rows = bytearray()
    for row in range(size - 1, -1, -1):  # the file starts at the bottom row
        for col in range(size):
            shade, alpha = pixel(col + 0.5, row + 0.5)
            red, green, blue = shade if isinstance(shade, tuple) else (shade, shade, shade)
            rows += bytes(int(round(255 * v)) for v in (blue, green, red, alpha))
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 8)
    with open(os.path.join(OUT, name), "wb") as handle:
        handle.write(header + bytes(rows))


def fill(size, radius):
    return lambda x, y: (1, cover(distance(x, y, size, 0, radius)))


def ring(size, radius, line):
    return lambda x, y: (1, cover(distance(x, y, size, 0, radius)) - cover(distance(x, y, size, 0, radius) + line))


def button(size, radius, line, inner):
    """A bright ring around a darker fill, so one tint draws the edge and the face."""
    def pixel(x, y):
        d = distance(x, y, size, 0, radius)
        edge = cover(d) - cover(d + line)
        return (inner + (1 - inner) * edge, cover(d))
    return pixel


def red_button(size, radius, line):
    """The button in the guild's own colors: the emblem's red (6B0301) with a bronze edge."""
    face, rim = (0x6B / 255, 0x03 / 255, 0x01 / 255), (0xA0 / 255, 0x76 / 255, 0x49 / 255)

    def pixel(x, y):
        d = distance(x, y, size, 0, radius)
        edge = cover(d) - cover(d + line)
        return (tuple(a + (b - a) * edge for a, b in zip(face, rim)), cover(d))
    return pixel


def shadow(size, inset, radius, reach):
    def pixel(x, y):
        d = distance(x, y, size, inset, radius)
        if d <= 0:
            return (1, 1)
        return (1, max(0.0, 1 - d / reach) ** 2)
    return pixel


def segment(x, y, a, b):
    """Distance from a point to the line from a to b."""
    ax, ay, bx, by = a[0], a[1], b[0], b[1]
    dx, dy = bx - ax, by - ay
    span = dx * dx + dy * dy
    t = 0 if span == 0 else max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / span))
    return math.hypot(x - ax - t * dx, y - ay - t * dy)


def arc(cx, cy, radius, start, end, steps=24):
    """Points along a circle, in degrees, with 0 at the right and 90 at the top."""
    points = []
    for i in range(steps + 1):
        angle = math.radians(start + (end - start) * i / steps)
        points.append((cx + radius * math.cos(angle), cy - radius * math.sin(angle)))
    return points


# One icon set, drawn at one weight: lines in a 32 px cell, 4 cells a row. Skin.lua names the cells.
WEIGHT = 2.8
ICONS = [
    ("close", [[(9, 9), (23, 23)], [(23, 9), (9, 23)]], []),
    ("minimize", [[(9, 22), (23, 22)]], []),
    ("gear", [arc(16, 16, 6.5, 0, 360)] + [[(16 + 8.5 * math.cos(math.radians(a)), 16 + 8.5 * math.sin(math.radians(a))),
                                            (16 + 11 * math.cos(math.radians(a)), 16 + 11 * math.sin(math.radians(a)))]
                                           for a in range(0, 360, 45)], [(16, 16, 1.6)]),
    ("help", [arc(16, 12.5, 5, 180, -60) + [(16, 19.5)]], [(16, 24.5, 1.7)]),
    ("sliders", [[(8, 10), (24, 10)], [(8, 16), (24, 16)], [(8, 22), (24, 22)]], [(20, 10, 2.8), (12, 16, 2.8), (18, 22, 2.8)]),
    ("list", [[(13, 10), (24, 10)], [(13, 16), (24, 16)], [(13, 22), (24, 22)]], [(8.5, 10, 1.6), (8.5, 16, 1.6), (8.5, 22, 1.6)]),
    ("left", [[(19, 8), (11, 16), (19, 24)]], []),
    ("right", [[(13, 8), (21, 16), (13, 24)]], []),
    ("search", [arc(14, 14, 6, 0, 360), [(18.6, 18.6), (24, 24)]], []),
    ("lock", [[(10, 15), (22, 15), (22, 24), (10, 24), (10, 15)], arc(16, 15, 4.2, 0, 180)], []),
]


def icons(size, cell):
    def pixel(x, y):
        index = int(y // cell) * (size // cell) + int(x // cell)
        if index >= len(ICONS):
            return (1, 0)
        _, lines, dots = ICONS[index]
        lx, ly = x % cell, y % cell
        best = 99.0
        for line in lines:
            for i in range(len(line) - 1):
                best = min(best, segment(lx, ly, line[i], line[i + 1]) - WEIGHT / 2)
        for dx, dy, radius in dots:
            best = min(best, math.hypot(lx - dx, ly - dy) - radius)
        return (1, cover(best))
    return pixel


def main():
    os.makedirs(OUT, exist_ok=True)
    write("Fill.tga", 64, fill(64, 16))
    write("Edge.tga", 64, ring(64, 16, 1.5))
    write("EdgeSmall.tga", 32, ring(32, 8, 1.0))
    write("Button.tga", 32, button(32, 8, 1.0, 0.55))
    write("ButtonRed.tga", 32, red_button(32, 8, 1.0))
    write("Dot.tga", 32, fill(32, 16))
    write("Shadow.tga", 128, shadow(128, 32, 16, 32))
    write("Icons.tga", 128, icons(128, 32))
    print("Skin art written to " + OUT)


if __name__ == "__main__":
    main()
