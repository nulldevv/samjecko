#!/usr/bin/env python3
"""Generates app icon and launch images for CloudWave on iOS 6."""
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

    # SoundCloud vibrant orange gradient background
    for y in range(512):
        t = y / 511.0
        r = int(255 - 20 * t)
        g = int(115 - 50 * t)
        b = int(10 + 15 * t)
        draw.line([(0, y), (511, y)], fill=(r, g, b, 255))

    cx, cy = 256, 250

    # Cloud Shape (Left side of cloud)
    # Cloud bubbles
    draw.ellipse([cx - 160, cy - 30, cx - 60, cy + 70], fill=(255, 255, 255, 255))
    draw.ellipse([cx - 110, cy - 90, cx + 10, cy + 30], fill=(255, 255, 255, 255))
    draw.ellipse([cx - 30, cy - 130, cx + 90, cy - 10], fill=(255, 255, 255, 255))
    draw.rectangle([cx - 110, cy, cx + 150, cy + 70], fill=(255, 255, 255, 255))

    # Sound Waveform Bars (Vertical equalizer bars cutting across / emerging from the cloud)
    bar_x_start = cx - 140
    num_bars = 18
    bar_w = 11
    bar_gap = 5
    for i in range(num_bars):
        bx = bar_x_start + i * (bar_w + bar_gap)
        # Symmetrical sound wave height profile
        norm = (i - num_bars / 2.0) / (num_bars / 2.0)
        bar_h = int(120 * math.exp(-norm * norm * 2.5) + 30 * math.sin(i * 0.8))
        if bar_h < 24: bar_h = 24
        by = cy + 65 - bar_h
        draw.rounded_rectangle([bx, by, bx + bar_w, cy + 65], radius=4, fill=(255, 255, 255, 255))

    # Headphones on the cloud!
    draw.arc([cx - 170, cy - 140, cx + 170, cy + 100], start=180, end=0, fill=(35, 40, 48, 255), width=18)
    # Headphone earcups
    draw.rounded_rectangle([cx - 195, cy - 30, cx - 155, cy + 60], radius=12, fill=(45, 50, 60, 255), outline=(200, 205, 215, 255), width=4)
    draw.rounded_rectangle([cx + 155, cy - 30, cx + 195, cy + 60], radius=12, fill=(45, 50, 60, 255), outline=(200, 205, 215, 255), width=4)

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
        bg = Image.new("RGB", (w, h), (240, 100, 10))
        draw = ImageDraw.Draw(bg)
        for y in range(h):
            t = y / float(h - 1)
            v = int(240 - 30 * t)
            draw.line([(0, y), (w, y)], fill=(v, int(100 - 30 * t), 15))
        logo_s = min(w, h) // 3
        logo = master.resize((logo_s, logo_s), LANCZOS)
        bg.paste(logo, ((w - logo_s) // 2, (h - logo_s) // 2 - 30), logo)
        bg.save(os.path.join(OUT, name), "PNG")

    make_launch((320, 480), "Default.png")
    make_launch((640, 960), "Default@2x.png")
    make_launch((640, 1136), "Default-568h@2x.png")
    make_launch((768, 1024), "Default-Portrait~ipad.png")
    make_launch((1536, 2048), "Default-Portrait@2x~ipad.png")
    print("Done generating CloudWave assets.")

if __name__ == "__main__":
    main()
