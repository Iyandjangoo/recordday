#!/usr/bin/env python3
"""Generate launcher icon PNGs for RecordDay (pure stdlib, no PIL)."""
import os
import struct
import zlib

BLUE_LIGHT = (0x42, 0xA5, 0xF5)
BLUE_DARK = (0x15, 0x65, 0xC0)
WHITE = (255, 255, 255)
BLUE = (0x21, 0x96, 0xF3)
RED = (0xFF, 0x00, 0x00)

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
RES = os.path.join(ROOT, "android", "app", "src", "main", "res")
DENSITIES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
SS = 4


def inside_round_rect(x, y, x0, y0, x1, y1, r):
    if x < x0 or x > x1 or y < y0 or y > y1:
        return False
    cx = min(max(x, x0 + r), x1 - r)
    cy = min(max(y, y0 + r), y1 - r)
    return (x - cx) ** 2 + (y - cy) ** 2 <= r * r


def inside_circle(x, y, cx, cy, r):
    return (x - cx) ** 2 + (y - cy) ** 2 <= r * r


def shade(s, x, y, round_bg):
    u = x / s
    v = y / s
    inside_bg = inside_circle(x, y, s / 2, s / 2, s / 2) if round_bg else inside_round_rect(x, y, 0, 0, s, s, s * 0.22)
    if not inside_bg:
        return (0, 0, 0, 0)
    t = (u + v) / 2
    color = tuple(int(BLUE_LIGHT[i] + (BLUE_DARK[i] - BLUE_LIGHT[i]) * t) for i in range(3))
    if inside_round_rect(x, y, s * 0.21, s * 0.33, s * 0.79, s * 0.69, s * 0.07):
        color = WHITE
        if inside_circle(x, y, s * 0.50, s * 0.51, s * 0.105):
            color = BLUE
            if inside_circle(x, y, s * 0.50, s * 0.51, s * 0.048):
                color = WHITE
        if inside_circle(x, y, s * 0.69, s * 0.395, s * 0.032):
            color = RED
    if inside_round_rect(x, y, s * 0.375, s * 0.265, s * 0.625, s * 0.37, s * 0.03):
        color = WHITE
    return (color[0], color[1], color[2], 255)


def render(size, round_bg=False):
    big = size * SS
    rows = []
    for y in range(big):
        row = []
        for x in range(big):
            row.append(shade(big, x + 0.5, y + 0.5, round_bg))
        rows.append(row)
    out = bytearray()
    for y in range(size):
        for x in range(size):
            r = g = b = a = 0
            for dy in range(SS):
                for dx in range(SS):
                    p = rows[y * SS + dy][x * SS + dx]
                    r += p[0]
                    g += p[1]
                    b += p[2]
                    a += p[3]
            n = SS * SS
            out += bytes((r // n, g // n, b // n, a // n))
    return bytes(out)


def write_png(path, size, rgba):
    raw = bytearray()
    stride = size * 4
    for y in range(size):
        raw.append(0)
        raw += rgba[y * stride:(y + 1) * stride]

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as handle:
        handle.write(png)
    print("wrote", path)


def main():
    cache = {}
    for density, size in DENSITIES.items():
        folder = os.path.join(RES, "mipmap-" + density)
        os.makedirs(folder, exist_ok=True)
        for name, round_bg in (("ic_launcher", False), ("ic_launcher_round", True)):
            key = (size, round_bg)
            if key not in cache:
                cache[key] = render(size, round_bg)
            write_png(os.path.join(folder, name + ".png"), size, cache[key])


if __name__ == "__main__":
    main()
