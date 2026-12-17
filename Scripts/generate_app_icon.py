#!/usr/bin/env python3
"""Generates crisp minimalist athletic PNG icons at 1024x1024 and PWA sizes (180, 192, 512) using Python stdlib."""
import math
import os
import struct
import zlib


def write_png(path: str, width: int, height: int, pixels: bytearray) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack("!I", len(data))
            + tag
            + data
            + struct.pack("!I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)
        raw.extend(pixels[y * stride : (y + 1) * stride])

    ihdr = struct.pack("!IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), level=6)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", ihdr))
        f.write(chunk(b"IDAT", idat))
        f.write(chunk(b"IEND", b""))


def render_icon_pixels(size: int) -> bytearray:
    pixels = bytearray(size * size * 4)
    cx = size / 2.0
    cy = size / 2.0
    scale = size / 1024.0

    for y in range(size):
        t = y / max(1, size - 1)
        bg_r = int(18 + 10 * t)
        bg_g = int(19 + 11 * t)
        bg_b = int(24 + 14 * t)
        row_offset = y * size * 4
        sy = y / scale

        for x in range(size):
            idx = row_offset + x * 4
            sx = x / scale
            r, g, b = bg_r, bg_g, bg_b

            dx = sx - 512.0
            dy = sy - 512.0
            dist = math.hypot(dx, dy)
            if dist < 440.0:
                glow = (1.0 - dist / 440.0) ** 2 * 0.22
                r = min(255, int(r + 255 * glow))
                g = min(255, int(g + 79 * glow))
                b = min(255, int(b + 43 * glow))

            if 345.0 <= dist <= 372.0:
                r, g, b = 45, 48, 58

            if 484.0 <= sy <= 540.0 and 230.0 <= sx <= 794.0:
                r, g, b = 245, 246, 250

            if 350.0 <= sy <= 674.0 and ((258.0 <= sx <= 316.0) or (708.0 <= sx <= 766.0)):
                r, g, b = 255, 79, 43

            if 392.0 <= sy <= 632.0 and ((332.0 <= sx <= 378.0) or (646.0 <= sx <= 692.0)):
                r, g, b = 245, 246, 250

            if 285.0 <= sy <= 465.0:
                rel_y = (sy - 285.0) / 180.0
                half_w = rel_y * 125.0
                adx = abs(sx - 512.0)
                if half_w - 34.0 <= adx <= half_w:
                    r, g, b = 255, 79, 43

            pixels[idx] = r
            pixels[idx + 1] = g
            pixels[idx + 2] = b
            pixels[idx + 3] = 255

    return pixels


def generate_icon(out_path: str, size: int = 1024) -> None:
    pixels = render_icon_pixels(size)
    write_png(out_path, size, size, pixels)


if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    targets = [
        (os.path.join(root, "Atlet", "Resources", "Assets.xcassets", "AppIcon.appiconset", "AppIcon-1024.png"), 1024),
        (os.path.join(root, "docs", "icons", "apple-touch-icon.png"), 180),
        (os.path.join(root, "docs", "icons", "icon-192.png"), 192),
        (os.path.join(root, "docs", "icons", "icon-512.png"), 512),
    ]
    for path, sz in targets:
        generate_icon(path, sz)
        print(f"Generated {sz}x{sz} icon at {path}")
