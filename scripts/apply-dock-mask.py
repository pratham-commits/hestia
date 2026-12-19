#!/usr/bin/env python3
"""Turn full-bleed shrine art into a macOS Dock glyph and an in-app mark.

Dock shows `applicationIconImage` without the system squircle, so a square
PNG reads as a hard tile next to Chrome. We clip to a padded superellipse
with transparent corners (never white — that was the halo).

The in-app mark is the same orange shrine, white-on-transparent, so Swift
can tint it with ember.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

SIZE = 1024
# ~6% pad so the squircle sits with other Dock icons instead of crowding them.
INSET = 64
SQUIRCLE_N = 5.0
MARK_SIZE = 512


def squircle_mask(size: int, inset: int, n: float) -> Image.Image:
    """Anti-aliased superellipse, transparent outside. n=5 is close to Apple's."""
    hi = size * 2
    hi_inset = inset * 2
    a = (hi - 2 * hi_inset) / 2.0
    cx = cy = (hi - 1) / 2.0
    y, x = np.ogrid[0:hi, 0:hi]
    dx = np.abs(x - cx) / a
    dy = np.abs(y - cy) / a
    inside = (dx**n + dy**n) <= 1.0
    hard = (inside.astype(np.uint8) * 255)
    img = Image.fromarray(hard, mode="L")
    return img.resize((size, size), Image.Resampling.LANCZOS)


def apply_dock_shape(src: Image.Image, mask: Image.Image) -> Image.Image:
    """Scale art into the padded squircle; corners stay transparent."""
    size = mask.size[0]
    content = size - 2 * INSET
    art = src.convert("RGBA").resize((content, content), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(art, (INSET, INSET))
    # Soften the clip by a hair so the edge isn't a 1px razor.
    soft = mask.filter(ImageFilter.GaussianBlur(radius=0.6))
    r, g, b, a = canvas.split()
    a = Image.fromarray(
        (np.array(a, dtype=np.uint16) * np.array(soft, dtype=np.uint16) // 255).astype(
            np.uint8
        ),
        mode="L",
    )
    canvas = Image.merge("RGBA", (r, g, b, a))
    return canvas


def make_mark_template(src: Image.Image) -> Image.Image:
    """White shrine on transparent, cropped from the dark Dock art."""
    arr = np.array(src.convert("RGBA"))
    r = arr[:, :, 0].astype(np.int32)
    g = arr[:, :, 1].astype(np.int32)
    b = arr[:, :, 2].astype(np.int32)
    fill_r = 34
    # Stroke is peach; charcoal is the field. Keep pixels that lean ember.
    toward_ember = (r > fill_r + 6) & (r > g + 4) & (r > b + 4)
    # Alpha from how far red has left charcoal, so antialias stays.
    alpha = np.clip((r - fill_r) * 255 // 140, 0, 255).astype(np.uint8)
    alpha = np.where(toward_ember, alpha, 0)
    template = np.zeros((*r.shape, 4), dtype=np.uint8)
    template[:, :, 0:3] = 255
    template[:, :, 3] = alpha
    ys, xs = np.where(alpha > 10)
    if len(xs) == 0:
        return Image.fromarray(template, "RGBA").resize(
            (MARK_SIZE, MARK_SIZE), Image.Resampling.LANCZOS
        )
    x0, x1 = int(xs.min()), int(xs.max())
    y0, y1 = int(ys.min()), int(ys.max())
    pad = int(max(x1 - x0, y1 - y0) * 0.10)
    x0 = max(0, x0 - pad)
    y0 = max(0, y0 - pad)
    x1 = min(src.size[0] - 1, x1 + pad)
    y1 = min(src.size[1] - 1, y1 + pad)
    cropped = Image.fromarray(template, "RGBA").crop((x0, y0, x1 + 1, y1 + 1))
    side = max(cropped.size)
    square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    ox = (side - cropped.size[0]) // 2
    oy = (side - cropped.size[1]) // 2
    square.paste(cropped, (ox, oy), cropped)
    return square.resize((MARK_SIZE, MARK_SIZE), Image.Resampling.LANCZOS)


def main() -> int:
    if len(sys.argv) != 4:
        print(
            "usage: apply-dock-mask.py <dark.png> <light.png> <outdir>",
            file=sys.stderr,
        )
        return 2
    dark_path = Path(sys.argv[1])
    light_path = Path(sys.argv[2])
    outdir = Path(sys.argv[3])
    outdir.mkdir(parents=True, exist_ok=True)
    mask = squircle_mask(SIZE, INSET, SQUIRCLE_N)
    dark = Image.open(dark_path)
    light = Image.open(light_path)
    apply_dock_shape(dark, mask).save(outdir / "hestia-app-icon-dark.png")
    apply_dock_shape(light, mask).save(outdir / "hestia-app-icon-light.png")
    make_mark_template(dark).save(outdir / "hestia-mark.png")
    print(f"wrote dock glyphs in {outdir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
