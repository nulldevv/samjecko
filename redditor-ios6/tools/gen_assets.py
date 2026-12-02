#!/usr/bin/env python3
"""Generates app icon and launch images for Redditor on iOS 6."""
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

    # Reddit Orangered gradient background
    for y in range(512):
        t = y / 511.0
        r = int(255 - 15 * t)
        g = int(85 + 25 * t)
        b = int(20 + 10 * t)
        draw.line([(0, y), (511, y)], fill=(r, g, b, 255))

    cx, cy = 256, 265

    # White Snoo Alien Head and Ears
    # Left Ear
    draw.ellipse([cx - 165, cy - 65, cx - 105, cy - 5], fill=(255, 255, 255, 255), outline=(220, 220, 225, 255), width=4)
    # Right Ear
    draw.ellipse([cx + 105, cy - 65, cx + 165, cy - 5], fill=(255, 255, 255, 255), outline=(220, 220, 225, 255), width=4)

    # Antenna
    draw.line([(cx, cy - 100), (cx + 50, cy - 170)], fill=(255, 255, 255, 255), width=16)
    draw.line([(cx + 50, cy - 170), (cx + 100, cy - 150)], fill=(255, 255, 255, 255), width=16)
    # Antenna tip bulb
    draw.ellipse([cx + 80, cy - 170, cx + 120, cy - 130], fill=(255, 255, 255, 255))

    # Main Oval Head
    draw.ellipse([cx - 135, cy - 90, cx + 135, cy + 90], fill=(255, 255, 255, 255), outline=(230, 230, 235, 255), width=5)

    # Red Orangered Glowing Eyes
    eye_y = cy - 12
    draw.ellipse([cx - 75, eye_y - 25, cx - 25, eye_y + 25], fill=(255, 69, 0, 255))
    draw.ellipse([cx + 25, eye_y - 25, cx + 75, eye_y + 25], fill=(255, 69, 0, 255))

    # Eye glint highlights
    draw.ellipse([cx - 55, eye_y - 15, cx - 45, eye_y - 5], fill=(255, 255, 255, 255))
    draw.ellipse([cx + 45, eye_y - 15, cx + 55, eye_y - 5], fill=(255, 255, 255, 255))

    # Friendly Smile Arc
    draw.arc([cx - 70, cy - 10, cx + 70, cy + 50], start=20, end=160, fill=(30, 30, 35, 255), width=10)

    # iOS 6 Gloss Reflection Overlay
    gloss = Image.new("RGBA", size, (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(gloss)
    gdraw.ellipse([-100, -250, 612, 280], fill=(255, 255, 255, 50))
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
        bg = Image.new("RGB", (w, h), (255, 75, 10))
        draw = ImageDraw.Draw(bg)
        for y in range(h):
            t = y / float(h - 1)
            v = int(255 - 20 * t)
            draw.line([(0, y), (w, y)], fill=(v, int(70 + 20 * t), 15))
        logo_s = min(w, h) // 3
        logo = master.resize((logo_s, logo_s), LANCZOS)
        bg.paste(logo, ((w - logo_s) // 2, (h - logo_s) // 2 - 30), logo)
        bg.save(os.path.join(OUT, name), "PNG")

    make_launch((320, 480), "Default.png")
    make_launch((640, 960), "Default@2x.png")
    make_launch((640, 1136), "Default-568h@2x.png")
    make_launch((768, 1024), "Default-Portrait~ipad.png")
    make_launch((1536, 2048), "Default-Portrait@2x~ipad.png")
    print("Done generating Redditor assets.")

if __name__ == "__main__":
    main()
