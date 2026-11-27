"""Draws Resources/AppIcon.png (1024x1024): a white "D" on an indigo-to-teal gradient,
with a small amber dot. Pure Python, no dependencies. Run: python3 Tools/make-icon.py"""
import math, struct, zlib, pathlib

N = 1024
TOP, BOTTOM = (79, 70, 229), (20, 184, 166)   # indigo -> teal
WHITE, AMBER = (255, 255, 255), (251, 191, 36)

def box(px, py, x0, y0, x1, y1):
    """Signed distance to an axis-aligned rectangle."""
    dx = max(x0 - px, 0, px - x1); dy = max(y0 - py, 0, py - y1)
    outside = math.hypot(dx, dy)
    inside = min(px - x0, x1 - px, py - y0, y1 - py)
    return outside if outside > 0 else -inside

def d_shape(px, py, half_h, cx, left):
    """Filled D: a rectangle from `left` to `cx` plus a half disc to the right of cx."""
    rect = box(px, py, left, 512 - half_h, cx, 512 + half_h)
    disc = max(math.hypot(px - cx, py - 512) - half_h, cx - px)
    return min(rect, disc)

def letter(px, py):
    outer = d_shape(px, py, 270, 500, 290)
    inner = d_shape(px, py, 160, 500, 400)
    return max(outer, -inner)

def dot(px, py):
    return math.hypot(px - 790, py - 760) - 52

def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))

rows = bytearray()
for y in range(N):
    rows.append(0)
    for x in range(N):
        t = (x + y) / (2 * N)
        c = mix(TOP, BOTTOM, t)
        c = mix(c, WHITE, min(1, max(0, 0.5 - letter(x + .5, y + .5))))
        c = mix(c, AMBER, min(1, max(0, 0.5 - dot(x + .5, y + .5))))
        rows += bytes(int(round(v)) for v in c)

def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

png = (b"\x89PNG\r\n\x1a\n"
       + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 2, 0, 0, 0))
       + chunk(b"IDAT", zlib.compress(bytes(rows), 9))
       + chunk(b"IEND", b""))
out = pathlib.Path(__file__).resolve().parent.parent / "Resources" / "AppIcon.png"
out.write_bytes(png)
print(f"wrote {out} ({len(png)} bytes)")
