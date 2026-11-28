#!/usr/bin/env python3
"""Turn Resources/AppIcon-source.png into a macOS app icon.

The source is a square 1024x1024 artwork with its own background. This script
places it on Apple's icon grid (an 824x824 rounded square inside a 1024 canvas),
cuts it to the squircle shape, adds a subtle top highlight and edge, and the
standard soft drop shadow. It writes:

  Resources/AppIcon.png    1024x1024 master
  Resources/AppIcon.icns   all sizes, for the app bundle

Requires Pillow and macOS `iconutil`.
"""
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "Resources" / "AppIcon-source.png"
MASTER = ROOT / "Resources" / "AppIcon.png"
ICNS = ROOT / "Resources" / "AppIcon.icns"

CANVAS = 1024
BODY = 824                      # Apple's icon grid: 824 px body, 100 px margin
MARGIN = (CANVAS - BODY) // 2
SUPERSAMPLE = 4                 # draw the mask big, then shrink, for smooth edges
EXPONENT = 5.0                  # superellipse exponent, close to Apple's squircle


def squircle_mask(size: int) -> Image.Image:
    big = size * SUPERSAMPLE
    mask = Image.new("L", (big, big), 0)
    half = big / 2
    points = []
    steps = 2000
    import math
    for i in range(steps):
        t = 2 * math.pi * i / steps
        c, s = math.cos(t), math.sin(t)
        x = half + half * math.copysign(abs(c) ** (2 / EXPONENT), c)
        y = half + half * math.copysign(abs(s) ** (2 / EXPONENT), s)
        points.append((x, y))
    ImageDraw.Draw(mask).polygon(points, fill=255)
    return mask.resize((size, size), Image.LANCZOS)


def vertical_gradient(size: int, top_alpha: int, bottom_alpha: int) -> Image.Image:
    grad = Image.new("L", (1, size))
    for y in range(size):
        grad.putpixel((0, y), round(top_alpha + (bottom_alpha - top_alpha) * y / (size - 1)))
    return grad.resize((size, size))


def build_master() -> Image.Image:
    art = Image.open(SOURCE).convert("RGBA").resize((BODY, BODY), Image.LANCZOS)
    mask = squircle_mask(BODY)

    # Soft light from the top: white, fading out by the middle.
    highlight = Image.new("RGBA", (BODY, BODY), (255, 255, 255, 0))
    highlight.putalpha(ImageChops.multiply(vertical_gradient(BODY, 40, 0), mask))
    art = Image.alpha_composite(art, highlight)

    # Thin light edge so the icon separates from dark backgrounds.
    edge = ImageChops.subtract(mask, mask.filter(ImageFilter.MinFilter(5)))
    rim = Image.new("RGBA", (BODY, BODY), (255, 255, 255, 0))
    rim.putalpha(edge.point(lambda v: v * 50 // 255))
    art = Image.alpha_composite(art, rim)

    art.putalpha(mask)

    # Standard macOS icon shadow: soft, slightly below.
    canvas = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    shadow_mask = Image.new("L", (CANVAS, CANVAS), 0)
    shadow_mask.paste(mask, (MARGIN, MARGIN + 12))
    shadow_mask = shadow_mask.filter(ImageFilter.GaussianBlur(14)).point(lambda v: v * 90 // 255)
    shadow = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 255))
    shadow.putalpha(shadow_mask)
    canvas = Image.alpha_composite(canvas, shadow)

    canvas.alpha_composite(art, (MARGIN, MARGIN))
    return canvas


def build_icns(master: Image.Image) -> None:
    if not shutil.which("iconutil"):
        sys.exit("iconutil not found; it ships with macOS")
    with tempfile.TemporaryDirectory() as tmp:
        iconset = Path(tmp) / "AppIcon.iconset"
        iconset.mkdir()
        for base in (16, 32, 128, 256, 512):
            for scale in (1, 2):
                px = base * scale
                name = f"icon_{base}x{base}{'@2x' if scale == 2 else ''}.png"
                master.resize((px, px), Image.LANCZOS).save(iconset / name)
        subprocess.run(["iconutil", "-c", "icns", str(iconset), "-o", str(ICNS)], check=True)


def main() -> None:
    master = build_master()
    master.save(MASTER)
    build_icns(master)
    print(f"Wrote {MASTER.relative_to(ROOT)} and {ICNS.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
