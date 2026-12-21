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
            v = int(round(255 * shade))
            rows += bytes((v, v, v, int(round(255 * alpha))))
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


def shadow(size, inset, radius, reach):
    def pixel(x, y):
        d = distance(x, y, size, inset, radius)
        if d <= 0:
            return (1, 1)
        return (1, max(0.0, 1 - d / reach) ** 2)
    return pixel


def main():
    os.makedirs(OUT, exist_ok=True)
    write("Fill.tga", 64, fill(64, 16))
    write("Edge.tga", 64, ring(64, 16, 1.5))
    write("EdgeSmall.tga", 32, ring(32, 8, 1.0))
    write("Button.tga", 32, button(32, 8, 1.0, 0.55))
    write("Shadow.tga", 128, shadow(128, 32, 16, 32))
    print("Skin art written to " + OUT)


if __name__ == "__main__":
    main()
