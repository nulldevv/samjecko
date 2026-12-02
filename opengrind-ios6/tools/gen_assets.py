#!/usr/bin/env python3
"""
Generates original, trademark-free OGrind app icons and launch images
with classic iOS 6 skeuomorphic gloss and dark obsidian + amber gold colors.
"""
import os
import sys
import math
from PIL import Image, ImageDraw


def lerp(a, b, t):
    return int(round(a + (b - a) * t))


def draw_icon(size):
    # Pre-masked rounded RGBA icon with transparent outer corners to satisfy check_icon_corners.py
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas = Image.new("RGBA", (size, size), (18, 18, 22, 255))
    px = canvas.load()

    # Brushed dark obsidian vertical gradient
    top_rgb = (40, 42, 52)
    bot_rgb = (14, 14, 18)
    for y in range(size):
        t = y / max(1, size - 1)
        r = lerp(top_rgb[0], bot_rgb[0], t)
        g = lerp(top_rgb[1], bot_rgb[1], t)
        b = lerp(top_rgb[2], bot_rgb[2], t)
        # Subtle iOS 6 convex upper gloss band
        if t < 0.48:
            gloss = (1.0 - t / 0.48) * 14.0
            r = min(255, int(r + gloss))
            g = min(255, int(g + gloss))
            b = min(255, int(b + gloss))
        for x in range(size):
            px[x, y] = (r, g, b, 255)

    draw = ImageDraw.Draw(canvas, "RGBA")

    # Subtle outer warm gold hairline vignette ring
    ring_m = max(1, int(round(size * 0.09)))
    draw.ellipse(
        [ring_m, ring_m, size - ring_m, size - ring_m],
        outline=(255, 179, 0, 55),
        width=max(1, size // 48),
    )

    # Original geometric 3x3 radar/grid motif (no third-party logos)
    margin = size * 0.21
    gap = size * 0.055
    usable = size - 2.0 * margin - 2.0 * gap
    cell = usable / 3.0
    rad = max(2, int(round(cell * 0.26)))

    gold_bright = (255, 204, 64, 255)
    gold_mid = (255, 179, 0, 255)
    slate_tile = (64, 67, 82, 255)

    for row in range(3):
        for col in range(3):
            x0 = margin + col * (cell + gap)
            y0 = margin + row * (cell + gap)
            x1 = x0 + cell
            y1 = y0 + cell
            is_diag = (row == 1 and col == 1) or (row == 0 and col == 2) or (row == 2 and col == 0)
            fill = gold_bright if (row == 1 and col == 1) else (gold_mid if is_diag else slate_tile)
            draw.rounded_rectangle([x0, y0, x1, y1], radius=rad, fill=fill)
            # Top 1px specular sheen per beveled tile
            if cell >= 10:
                draw.line(
                    [(x0 + rad * 0.5, y0 + 1), (x1 - rad * 0.5, y0 + 1)],
                    fill=(255, 255, 255, 85 if is_diag else 35),
                    width=max(1, size // 96),
                )

    corner_r = max(4, int(round(size * 10.0 / 57.0)))
    mask = Image.new("L", (size, size), 0)
    mask_draw = ImageDraw.Draw(mask)
    mask_draw.rounded_rectangle([0, 0, size - 1, size - 1], radius=corner_r, fill=255)
    img.paste(canvas, (0, 0), mask)

    # Subtle outer metallic bezel inside rounded border
    bezel = ImageDraw.Draw(img, "RGBA")
    bezel.rounded_rectangle([0, 0, size - 1, size - 1], radius=corner_r, outline=(255, 179, 0, 75), width=max(1, size // 64))
    return img


def draw_launch(w, h):
    img = Image.new("RGB", (w, h), (18, 18, 21))
    draw = ImageDraw.Draw(img)
    cx, cy = w // 2, h // 2
    emblem = min(w, h) // 5
    icon = draw_icon(emblem)
    # Rounded display preview on launch screen only
    mask = Image.new("L", (emblem, emblem), 0)
    md = ImageDraw.Draw(mask)
    md.rounded_rectangle([0, 0, emblem, emblem], radius=max(8, emblem // 5), fill=255)
    img.paste(icon, (cx - emblem // 2, cy - emblem // 2 - h // 18), mask)
    draw.rectangle([cx - emblem // 4, cy + emblem // 2, cx + emblem // 4, cy + emblem // 2 + max(2, h // 320)], fill=(255, 179, 0))
    return img


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else "Resources"
    os.makedirs(out_dir, exist_ok=True)

    icon_specs = {
        "Icon.png": 57,
        "Icon@2x.png": 114,
        "Icon-60@2x.png": 120,
        "Icon-60@3x.png": 180,
        "Icon-72.png": 72,
        "Icon-72@2x.png": 144,
        "Icon-76.png": 76,
        "Icon-76@2x.png": 152,
        "Icon-Small.png": 29,
        "Icon-Small@2x.png": 58,
        "Icon-Small-40.png": 40,
        "Icon-Small-40@2x.png": 80,
        "Icon-Small-50.png": 50,
        "Icon-Small-50@2x.png": 100,
    }
    for name, sz in icon_specs.items():
        draw_icon(sz).save(os.path.join(out_dir, name), "PNG")

    launch_specs = {
        "Default.png": (320, 480),
        "Default@2x.png": (640, 960),
        "Default-568h@2x.png": (640, 1136),
        "Default-667h@2x.png": (750, 1334),
        "Default-Portrait~ipad.png": (768, 1024),
        "Default-Portrait@2x~ipad.png": (1536, 2048),
        "Default-Landscape~ipad.png": (1024, 768),
        "Default-Landscape@2x~ipad.png": (2048, 1536),
    }
    for name, (lw, lh) in launch_specs.items():
        draw_launch(lw, lh).save(os.path.join(out_dir, name), "PNG")

    print(f"Generated {len(icon_specs)} icons and {len(launch_specs)} launch images in {out_dir}")


if __name__ == "__main__":
    main()
