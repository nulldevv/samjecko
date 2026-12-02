#!/usr/bin/env python3
"""Generates app icons and launch images for Lynxie on iOS 5-10."""
import math
import os
import sys
from PIL import Image, ImageDraw

OUT = sys.argv[1] if len(sys.argv) > 1 else "Resources"
os.makedirs(OUT, exist_ok=True)

_R = getattr(Image, "Resampling", Image)
LANCZOS = getattr(_R, "LANCZOS", getattr(Image, "ANTIALIAS", Image.BICUBIC))

def rounded_mask(size, radius):
    w, h = size
    scale = 4
    sw, sh = w * scale, h * scale
    sr = radius * scale
    mask = Image.new("L", (sw, sh), 0)
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle([0, 0, sw - 1, sh - 1], radius=sr, fill=255)
    return mask.resize((w, h), LANCZOS)

def generate_master_icon():
    size = (512, 512)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # 1. Slate / Dark Titanium Brushed Metal Gradient
    for y in range(512):
        t = y / 511.0
        # Brushed horizontal noise
        for x in range(0, 512, 4):
            grain = int(4 * math.sin(x * 0.4) + 3 * math.cos(y * 0.2))
            r = int(32 + 20 * t + grain)
            g = int(38 + 22 * t + grain)
            b = int(48 + 26 * t + grain)
            draw.rectangle([x, y, x + 3, y], fill=(r, g, b, 255))

    # 2. Outer Bezel / Border (iOS 6 metallic chamfer)
    border = 18
    draw.rectangle([0, 0, 511, border], fill=(70, 78, 92, 255))
    draw.rectangle([0, 512 - border, 511, 511], fill=(20, 24, 30, 255))
    draw.rectangle([0, 0, border, 511], fill=(55, 62, 74, 255))
    draw.rectangle([512 - border, 0, 511, 511], fill=(30, 35, 44, 255))

    # Inner hairline
    draw.rectangle([border, border, 511 - border, 511 - border], outline=(20, 22, 26, 255), width=3)

    # 3. Inner CRT Terminal Screen (Deep Obsidian Green)
    screen_rect = [64, 64, 512 - 64, 512 - 64]
    draw.rounded_rectangle(screen_rect, radius=28, fill=(10, 20, 12, 255), outline=(40, 70, 45, 255), width=6)

    # Scanlines inside CRT
    for y in range(70, 512 - 70, 4):
        draw.line([(70, y), (512 - 70, y)], fill=(16, 32, 18, 160), width=1)

    # 4. Globe Latitude/Longitude Wireframe Lines (Lynx Web / Net)
    cx, cy = 256, 256
    gw = 120
    # Outer circle
    draw.ellipse([cx - gw, cy - gw, cx + gw, cy + gw], outline=(50, 180, 80, 255), width=5)
    # Equator & Meridians
    draw.line([(cx - gw, cy), (cx + gw, cy)], fill=(50, 180, 80, 255), width=3)
    draw.line([(cx, cy - gw), (cx, cy + gw)], fill=(50, 180, 80, 255), width=3)
    draw.ellipse([cx - gw // 2, cy - gw, cx + gw // 2, cy + gw], outline=(40, 140, 65, 220), width=3)
    draw.arc([cx - gw, cy - gw // 2, cx + gw, cy + gw // 2], start=0, end=360, fill=(40, 140, 65, 220), width=3)

    # 5. Golden / Bright Amber Lightning Bolt (Ultra Fast GSM / Turbo)
    bolt = [
        (256 + 15, 140),
        (256 - 45, 270),
        (256 - 5, 270),
        (256 - 25, 370),
        (256 + 55, 235),
        (256 + 10, 235),
    ]
    draw.polygon(bolt, fill=(255, 200, 30, 255), outline=(255, 240, 140, 255))

    # 6. Terminal Prompt `>_` in Neon Green at bottom of screen
    # Draw `>`
    draw.line([(100, 380), (125, 400)], fill=(76, 255, 110, 255), width=6)
    draw.line([(125, 400), (100, 420)], fill=(76, 255, 110, 255), width=6)
    # Draw cursor `_`
    draw.line([(140, 420), (175, 420)], fill=(76, 255, 110, 255), width=6)

    # 7. Authentic iOS 6 Specular Curved Glass Gloss
    gloss = Image.new("RGBA", size, (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(gloss)
    gdraw.ellipse([-80, -220, 592, 270], fill=(255, 255, 255, 55))
    img = Image.alpha_composite(img, gloss)

    return img

def main():
    master = generate_master_icon()
    sizes = [
        ("Icon.png", (57, 57), 10),
        ("Icon@2x.png", (114, 114), 20),
        ("Icon-72.png", (72, 72), 12),
        ("Icon-72@2x.png", (144, 144), 24),
        ("Icon-Small.png", (29, 29), 5),
        ("Icon-Small@2x.png", (58, 58), 10),
        ("Icon-Small-50.png", (50, 50), 9),
        ("Icon-Small-50@2x.png", (100, 100), 18),
        ("Icon-60@2x.png", (120, 120), 22),
        ("Icon-76.png", (76, 76), 14),
        ("Icon-76@2x.png", (152, 152), 26),
    ]

    for filename, (w, h), r in sizes:
        resized = master.resize((w, h), LANCZOS)
        mask = rounded_mask((w, h), r)
        final_icon = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        final_icon.paste(resized, (0, 0), mask)
        final_icon.save(os.path.join(OUT, filename), "PNG")
        print(f"Generated {filename}")

    # iTunesArtwork
    mask512 = rounded_mask((512, 512), 90)
    ia = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    ia.paste(master, (0, 0), mask512)
    ia.save(os.path.join(OUT, "iTunesArtwork"), "PNG")
    master.save(os.path.join(OUT, "iTunesArtwork@2x"), "PNG")

    # Launch Images
    def make_launch(size, name):
        w, h = size
        bg = Image.new("RGB", (w, h), (36, 42, 52))
        draw = ImageDraw.Draw(bg)
        for y in range(h):
            t = y / float(h - 1)
            v = int(28 + 20 * t)
            draw.line([(0, y), (w, y)], fill=(v, v + 5, v + 12))
        logo_s = min(w, h) // 3
        logo = master.resize((logo_s, logo_s), LANCZOS)
        bg.paste(logo, ((w - logo_s) // 2, (h - logo_s) // 2 - 30), logo)
        bg.save(os.path.join(OUT, name), "PNG")

    make_launch((320, 480), "Default.png")
    make_launch((640, 960), "Default@2x.png")
    make_launch((640, 1136), "Default-568h@2x.png")
    make_launch((768, 1024), "Default-Portrait~ipad.png")
    make_launch((1536, 2048), "Default-Portrait@2x~ipad.png")
    print("Done generating Lynxie assets.")

if __name__ == "__main__":
    main()
