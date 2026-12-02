#!/usr/bin/env python3
"""Generates app icon and launch images for MangaBox on iOS 6."""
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

    # Dark crimson/indigo anime gradient background
    for y in range(512):
        t = y / 511.0
        r = int(35 + 20 * t)
        g = int(20 + 15 * t)
        b = int(45 + 30 * t)
        draw.line([(0, y), (511, y)], fill=(r, g, b, 255))

    cx, cy = 256, 260

    # Manga Comic Book (Open Book Perspective)
    # Left page
    draw.polygon([(cx - 15, cy - 130), (cx - 180, cy - 90), (cx - 175, cy + 120), (cx - 15, cy + 90)], fill=(245, 245, 242, 255), outline=(30, 30, 35, 255))
    # Right page
    draw.polygon([(cx + 15, cy - 130), (cx + 180, cy - 90), (cx + 175, cy + 120), (cx + 15, cy + 90)], fill=(245, 245, 242, 255), outline=(30, 30, 35, 255))
    # Book spine shadow
    draw.polygon([(cx - 15, cy - 130), (cx + 15, cy - 130), (cx + 15, cy + 90), (cx - 15, cy + 90)], fill=(190, 190, 195, 255))

    # Comic Panels drawn on pages
    # Left page panels
    draw.polygon([(cx - 25, cy - 110), (cx - 165, cy - 75), (cx - 162, cy - 5), (cx - 25, cy - 25)], outline=(20, 20, 25, 255), width=3)
    draw.polygon([(cx - 25, cy - 15), (cx - 162, cy + 5), (cx - 160, cy + 100), (cx - 25, cy + 75)], outline=(20, 20, 25, 255), width=3)

    # Right page panels
    draw.polygon([(cx + 25, cy - 110), (cx + 165, cy - 75), (cx + 162, cy - 5), (cx + 25, cy - 25)], outline=(20, 20, 25, 255), width=3)
    draw.polygon([(cx + 25, cy - 15), (cx + 162, cy + 5), (cx + 160, cy + 100), (cx + 25, cy + 75)], outline=(20, 20, 25, 255), width=3)

    # Japanese red manga seal / ribbon bookmark
    draw.polygon([(cx - 8, cy - 145), (cx + 8, cy - 145), (cx + 8, cy + 125), (cx, cy + 110), (cx - 8, cy + 125)], fill=(225, 30, 40, 255))

    # Dynamic action speedlines burst in background
    for i in range(24):
        ang = i * (math.pi * 2 / 24.0)
        x1 = cx + int(190 * math.cos(ang))
        y1 = cy + int(190 * math.sin(ang))
        x2 = cx + int(240 * math.cos(ang))
        y2 = cy + int(240 * math.sin(ang))
        draw.line([(x1, y1), (x2, y2)], fill=(255, 60, 80, 100), width=3)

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
        bg = Image.new("RGB", (w, h), (35, 25, 45))
        draw = ImageDraw.Draw(bg)
        for y in range(h):
            t = y / float(h - 1)
            v = int(35 + 25 * t)
            draw.line([(0, y), (w, y)], fill=(v, int(25 + 15 * t), int(45 + 30 * t)))
        logo_s = min(w, h) // 3
        logo = master.resize((logo_s, logo_s), LANCZOS)
        bg.paste(logo, ((w - logo_s) // 2, (h - logo_s) // 2 - 30), logo)
        bg.save(os.path.join(OUT, name), "PNG")

    make_launch((320, 480), "Default.png")
    make_launch((640, 960), "Default@2x.png")
    make_launch((640, 1136), "Default-568h@2x.png")
    make_launch((768, 1024), "Default-Portrait~ipad.png")
    make_launch((1536, 2048), "Default-Portrait@2x~ipad.png")
    print("Done generating MangaBox assets.")

if __name__ == "__main__":
    main()
