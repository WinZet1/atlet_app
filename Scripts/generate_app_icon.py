#!/usr/bin/env python3
"""Generates a crisp 1024x1024 minimalist athletic PNG icon using Python stdlib."""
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


def generate_icon(out_path: str) -> None:
    size = 1024
    pixels = bytearray(size * size * 4)

    # Precompute vertical gradient background (#121318 -> #1E2029)
    # and draw a clean geometric barbell / "A" athletic emblem in #FF4F2B & #FFFFFF
    cx, cy = size / 2.0, size / 2.0

    for y in range(size):
        t = y / (size - 1)
        bg_r = int(18 + 10 * t)
        bg_g = int(19 + 11 * t)
        bg_b = int(24 + 14 * t)
        row_offset = y * size * 4

        for x in range(size):
            idx = row_offset + x * 4
            r, g, b = bg_r, bg_g, bg_b

            # Subtle radial glow behind center emblem
            dx = x - cx
            dy = y - cy
            dist = math.hypot(dx, dy)
            if dist < 440:
                glow = (1.0 - dist / 440.0) ** 2 * 0.22
                r = min(255, int(r + 255 * glow))
                g = min(255, int(g + 79 * glow))
                b = min(255, int(b + 43 * glow))

            # Minimalist rounded ring
            if 345 <= dist <= 372:
                r, g, b = 45, 48, 58

            # Stylised geometric barbell bar (horizontal)
            if 484 <= y <= 540 and 230 <= x <= 794:
                r, g, b = 245, 246, 250

            # Left & right outer plates (accent red-orange #FF4F2B)
            if 350 <= y <= 674 and ((258 <= x <= 316) or (708 <= x <= 766)):
                r, g, b = 255, 79, 43

            # Left & right inner plates (white)
            if 392 <= y <= 632 and ((332 <= x <= 378) or (646 <= x <= 692)):
                r, g, b = 245, 246, 250

            # Center athletic chevron / peak above bar
            if 285 <= y <= 465:
                rel_y = (y - 285) / 180.0
                half_w = rel_y * 125.0
                adx = abs(x - cx)
                if half_w - 34.0 <= adx <= half_w:
                    r, g, b = 255, 79, 43

            pixels[idx] = r
            pixels[idx + 1] = g
            pixels[idx + 2] = b
            pixels[idx + 3] = 255

    write_png(out_path, size, size, pixels)


if __name__ == "__main__":
    target = os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
        "Atlet",
        "Resources",
        "Assets.xcassets",
        "AppIcon.appiconset",
        "AppIcon-1024.png",
    )
    generate_icon(target)
    print(f"Generated AppIcon at {target}")
