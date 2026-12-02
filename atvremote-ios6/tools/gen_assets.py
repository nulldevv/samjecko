#!/usr/bin/env python3
"""Generates app icon and launch images for ATVRemote on iOS 6."""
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

    # Brushed dark titanium / remote controller body background
    for y in range(512):
        t = y / 511.0
        v = int(24 + 18 * math.cos(t * math.pi * 0.5))
        draw.line([(0, y), (511, y)], fill=(v, v + 2, v + 6, 255))

    # Outer rounded bezel
    draw.rounded_rectangle([16, 16, 495, 495], radius=70, fill=(30, 32, 38, 255), outline=(70, 75, 88, 255), width=8)

    # Top IR blaster / glossy strip
    draw.rounded_rectangle([180, 26, 332, 46], radius=8, fill=(15, 15, 18, 255), outline=(90, 20, 20, 255), width=2)
    draw.ellipse([246, 31, 266, 41], fill=(220, 30, 30, 255))

    # Power button (Top Right)
    draw.ellipse([390, 60, 450, 120], fill=(180, 30, 30, 255), outline=(240, 70, 70, 255), width=4)
    # Power symbol
    draw.arc([405, 75, 435, 105], start=45, end=315, fill=(255, 255, 255, 255), width=4)
    draw.line([(420, 70), (420, 90)], fill=(255, 255, 255, 255), width=4)

    # TV Screen symbol (Top Left)
    draw.rounded_rectangle([60, 65, 140, 115], radius=6, fill=(20, 22, 28, 255), outline=(0, 190, 240, 255), width=3)
    draw.polygon([(100, 115), (90, 125), (110, 125)], fill=(0, 190, 240, 255))

    # Circular D-Pad in the center
    cx, cy = 256, 280
    r_outer = 135
    draw.ellipse([cx - r_outer, cy - r_outer, cx + r_outer, cy + r_outer], fill=(42, 45, 54, 255), outline=(90, 95, 110, 255), width=6)

    # Direction arrows on the ring
    arrow_color = (0, 200, 255, 255)
    # Up
    draw.polygon([(cx, cy - r_outer + 20), (cx - 16, cy - r_outer + 45), (cx + 16, cy - r_outer + 45)], fill=arrow_color)
    # Down
    draw.polygon([(cx, cy + r_outer - 20), (cx - 16, cy + r_outer - 45), (cx + 16, cy + r_outer - 45)], fill=arrow_color)
    # Left
    draw.polygon([(cx - r_outer + 20, cy), (cx - r_outer + 45, cy - 16), (cx - r_outer + 45, cy + 16)], fill=arrow_color)
    # Right
    draw.polygon([(cx + r_outer - 20, cy), (cx + r_outer - 45, cy - 16), (cx + r_outer - 45, cy + 16)], fill=arrow_color)

    # Center OK Button
    r_inner = 55
    draw.ellipse([cx - r_inner, cy - r_inner, cx + r_inner, cy + r_inner], fill=(22, 24, 30, 255), outline=(0, 200, 255, 255), width=4)
    # OK text
    draw.ellipse([cx - 18, cy - 18, cx + 18, cy + 18], fill=(0, 190, 240, 255))

    # Bottom Buttons (Home, Back, Volume)
    draw.rounded_rectangle([70, 440, 170, 475], radius=8, fill=(45, 48, 58, 255), outline=(90, 95, 110, 255), width=2)
    draw.rounded_rectangle([190, 440, 320, 475], radius=8, fill=(45, 48, 58, 255), outline=(90, 95, 110, 255), width=2)
    draw.rounded_rectangle([340, 440, 440, 475], radius=8, fill=(45, 48, 58, 255), outline=(90, 95, 110, 255), width=2)

    # iOS 6 Gloss Reflection Overlay
    gloss = Image.new("RGBA", size, (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(gloss)
    gdraw.ellipse([-100, -250, 612, 280], fill=(255, 255, 255, 40))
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
        bg = Image.new("RGB", (w, h), (24, 26, 32))
        draw = ImageDraw.Draw(bg)
        for y in range(h):
            t = y / float(h - 1)
            v = int(20 + 16 * t)
            draw.line([(0, y), (w, y)], fill=(v, v + 2, v + 6))
        logo_s = min(w, h) // 3
        logo = master.resize((logo_s, logo_s), LANCZOS)
        bg.paste(logo, ((w - logo_s) // 2, (h - logo_s) // 2 - 30), logo)
        bg.save(os.path.join(OUT, name), "PNG")

    make_launch((320, 480), "Default.png")
    make_launch((640, 960), "Default@2x.png")
    make_launch((640, 1136), "Default-568h@2x.png")
    make_launch((768, 1024), "Default-Portrait~ipad.png")
    make_launch((1536, 2048), "Default-Portrait@2x~ipad.png")
    print("Done generating ATVRemote assets.")

if __name__ == "__main__":
    main()
