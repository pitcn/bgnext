#!/usr/bin/env python3
"""Generate the original anti-aliased toggle textures (pure standard library).

  python tools/gen-toggle-textures.py          write Media/textures/toggle-*.tga
  python tools/gen-toggle-textures.py --check  validate the committed files

Output is deterministic: white RGB plus a supersampled coverage alpha, stored as
32-bit uncompressed TGA (type 2, bottom-left origin, 8 alpha bits). The shapes are
plain geometry (a stadium and a circle) computed here; no third-party art is used.
"""
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Media", "textures")
SAMPLES = 16  # SAMPLES x SAMPLES sub-samples per texel
MARGIN = 1.0  # fully transparent texels on every side


def pill_inside(x, y, w, h):
    """Stadium occupying [MARGIN, w-MARGIN] x [MARGIN, h-MARGIN]."""
    radius = (h - 2 * MARGIN) / 2.0
    cy = h / 2.0
    left, right = MARGIN + radius, w - MARGIN - radius
    if x < MARGIN or x > w - MARGIN:
        return False
    dx = left - x if x < left else (x - right if x > right else 0.0)
    dy = y - cy
    return dx * dx + dy * dy <= radius * radius


def coverage(inside, w, h):
    rows = []
    step = 1.0 / SAMPLES
    for py in range(h):
        row = []
        for px in range(w):
            hits = 0
            for sy in range(SAMPLES):
                for sx in range(SAMPLES):
                    if inside(px + (sx + 0.5) * step, py + (sy + 0.5) * step, w, h):
                        hits += 1
            row.append(int(round(255.0 * hits / (SAMPLES * SAMPLES))))
        rows.append(row)
    return rows


def encode_tga(rows):
    h, w = len(rows), len(rows[0])
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x08)
    body = bytearray()
    for row in reversed(rows):  # bottom-left origin: bottom row first
        for a in row:
            body += bytes((255, 255, 255, a))  # B, G, R, A
    return header + bytes(body)


def decode_tga(data):
    (idlen, cmap, kind, _, _, _, _, _, w, h, bpp, desc) = struct.unpack("<BBBHHBHHHHBB", data[:18])
    if (idlen, cmap, kind, bpp) != (0, 0, 2, 32) or desc & 0x0F != 8:
        raise ValueError("not an uncompressed 32-bit TGA with 8 alpha bits")
    pixels = data[18:]
    if len(pixels) != w * h * 4:
        raise ValueError("bad pixel data size")
    rows = [[tuple(pixels[(y * w + x) * 4:(y * w + x) * 4 + 4]) for x in range(w)] for y in range(h)]
    if not desc & 0x20:
        rows.reverse()
    return w, h, rows  # rows are top-first, pixels are (B, G, R, A)


SPECS = {
    "toggle-pill.tga": (128, 64, pill_inside),
    "toggle-knob.tga": (64, 64, pill_inside),  # width == height: the stadium is a circle
}


def generate():
    os.makedirs(OUT, exist_ok=True)
    for name, (w, h, inside) in SPECS.items():
        with open(os.path.join(OUT, name), "wb") as handle:
            handle.write(encode_tga(coverage(inside, w, h)))
        print("wrote", name)


def check():
    for name, (ew, eh, _) in SPECS.items():
        with open(os.path.join(OUT, name), "rb") as handle:
            w, h, rows = decode_tga(handle.read())
        assert (w, h) == (ew, eh), name + ": wrong size"
        assert w & (w - 1) == 0 and h & (h - 1) == 0, name + ": not power of two"
        assert all(p[:3] == (255, 255, 255) for r in rows for p in r), name + ": RGB is not white"
        alpha = [[p[3] for p in r] for r in rows]
        assert alpha[0][0] == alpha[0][-1] == alpha[-1][0] == alpha[-1][-1] == 0, name + ": corners"
        assert all(a == 0 for a in alpha[0] + alpha[-1]), name + ": top/bottom margin"
        assert all(r[0] == 0 and r[-1] == 0 for r in alpha), name + ": side margin"
        assert alpha[h // 2][w // 2] == 255, name + ": centre"
        levels = {a for r in alpha for a in r if 0 < a < 255}
        assert len(levels) >= 16, name + ": too few edge levels (" + str(len(levels)) + ")"
        print(name, "ok:", w, "x", h, "-", len(levels), "edge alpha levels")


if __name__ == "__main__":
    check() if "--check" in sys.argv[1:] else generate()
