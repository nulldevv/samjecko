#!/usr/bin/env python3
"""Generates app icon and launch images for Subtrains on iOS 6."""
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

    # Deep blue railway gradient
    for y in range(512):
        t = y / 511.0
        r = int(18 + 15 * t)
        g = int(60 + 40 * t)
        b = int(120 + 60 * t)
        draw.line([(0, y), (511, y)], fill=(r, g, b, 255))

    cx, cy = 256, 256

    # Railway tracks perspective at bottom
    draw.polygon([(80, 511), (180, 360), (332, 360), (432, 511)], fill=(40, 44, 52, 255))
    # Sleepers (rail ties)
    for ty in [380, 415, 455, 500]:
        t = (ty - 360) / 151.0
        x1 = int(180 - t * 100)
        x2 = int(332 + t * 100)
        draw.line([(x1, ty), (x2, ty)], fill=(90, 75, 60, 255), width=int(5 + 6 * t))
    # Rails
    draw.line([(180, 360), (80, 511)], fill=(190, 200, 215, 255), width=7)
    draw.line([(332, 360), (432, 511)], fill=(190, 200, 215, 255), width=7)

    # Electric Commuter Train Front
    # Main train cabin body (rounded rectangular)
    tw, th = 240, 260
    tx, ty = cx - tw // 2, 130
    draw.rounded_rectangle([tx, ty, tx + tw, ty + th], radius=36, fill=(240, 245, 250, 255), outline=(40, 60, 90, 255), width=6)

    # Electric Blue Stripe across front
    draw.rectangle([tx + 4, ty + 120, tx + tw - 4, ty + 175], fill=(0, 102, 204, 255))

    # Upper Windshield / Cabin Glass
    draw.rounded_rectangle([tx + 22, ty + 25, tx + tw - 22, ty + 110], radius=16, fill=(35, 45, 60, 255), outline=(20, 25, 35, 255), width=4)
    # Windshield divider
    draw.line([(cx, ty + 25), (cx, ty + 110)], fill=(240, 245, 250, 255), width=5)

    # Digital Destination Board above windshield
    draw.rounded_rectangle([tx + 50, ty + 10, tx + tw - 50, ty + 25], radius=4, fill=(10, 15, 20, 255))
    draw.rectangle([tx + 60, ty + 13, tx + tw - 60, ty + 22], fill=(255, 170, 0, 255))

    # Dual Headlights (glowing yellow/white)
    hl_y = ty + 195
    draw.ellipse([tx + 30, hl_y, tx + 70, hl_y + 40], fill=(255, 255, 200, 255), outline=(255, 200, 0, 255), width=4)
    draw.ellipse([tx + tw - 70, hl_y, tx + tw - 30, hl_y + 40], fill=(255, 255, 200, 255), outline=(255, 200, 0, 255), width=4)

    # Red Taillights below
    draw.ellipse([tx + 40, hl_y + 48, tx + 60, hl_y + 58], fill=(220, 30, 30, 255))
    draw.ellipse([tx + tw - 60, hl_y + 48, tx + tw - 40, hl_y + 58], fill=(220, 30, 30, 255))

    # Train Coupler / Bumper at bottom
    draw.rounded_rectangle([cx - 45, ty + th - 10, cx + 45, ty + th + 18], radius=6, fill=(50, 55, 65, 255), outline=(100, 105, 115, 255), width=3)

    # Overhead Pantograph
    draw.polygon([(cx - 30, ty), (cx, ty - 35), (cx + 30, ty)], fill=(70, 75, 85, 255))
    draw.line([(cx - 45, ty - 35), (cx + 45, ty - 35)], fill=(200, 205, 215, 255), width=5)

    # iOS 6 Gloss Reflection Overlay
    gloss = Image.new("RGBA", size, (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(gloss)
    gdraw.ellipse([-100, -250, 612, 280], fill=(255, 255, 255, 45))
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

    mask512 = rounded_mask((512, 512), 90)
    ia = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    ia.paste(master, (0, 0), mask512)
    ia.save(os.path.join(OUT, "iTunesArtwork"), "PNG")
    master.save(os.path.join(OUT, "iTunesArtwork@2x"), "PNG")

    def make_launch(size, name):
        w, h = size
        bg = Image.new("RGB", (w, h), (20, 45, 90))
        draw = ImageDraw.Draw(bg)
        for y in range(h):
            t = y / float(h - 1)
            v = int(18 + 25 * t)
            draw.line([(0, y), (w, y)], fill=(v, v + 25, v + 65))
        logo_s = min(w, h) // 3
        logo = master.resize((logo_s, logo_s), LANCZOS)
        bg.paste(logo, ((w - logo_s) // 2, (h - logo_s) // 2 - 30), logo)
        bg.save(os.path.join(OUT, name), "PNG")

    make_launch((320, 480), "Default.png")
    make_launch((640, 960), "Default@2x.png")
    make_launch((640, 1136), "Default-568h@2x.png")
    make_launch((768, 1024), "Default-Portrait~ipad.png")
    make_launch((1536, 2048), "Default-Portrait@2x~ipad.png")
    print("Done generating Subtrains assets.")

if __name__ == "__main__":
    main()
