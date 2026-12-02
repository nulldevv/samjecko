#!/usr/bin/env python3
"""Generates app icon and launch images for LingoLearn on iOS 6."""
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

    # Rich vibrant green gradient background
    for y in range(512):
        t = y / 511.0
        r = int(88 - 30 * t)
        g = int(204 - 45 * t)
        b = int(18 - 8 * t)
        draw.line([(0, y), (511, y)], fill=(r, g, b, 255))

    cx, cy = 256, 275

    # Owl Ear Tufts
    draw.polygon([(cx - 125, cy - 95), (cx - 165, cy - 165), (cx - 75, cy - 135)], fill=(120, 225, 40, 255))
    draw.polygon([(cx + 125, cy - 95), (cx + 165, cy - 165), (cx + 75, cy - 135)], fill=(120, 225, 40, 255))

    # Owl Body / Head
    draw.ellipse([cx - 155, cy - 145, cx + 155, cy + 145], fill=(125, 228, 42, 255), outline=(65, 155, 15, 255), width=6)

    # Belly patch
    draw.ellipse([cx - 95, cy + 15, cx + 95, cy + 135], fill=(168, 242, 95, 255))

    # Big White Eyes
    draw.ellipse([cx - 125, cy - 85, cx - 10, cy + 30], fill=(255, 255, 255, 255), outline=(65, 155, 15, 255), width=5)
    draw.ellipse([cx + 10, cy - 85, cx + 125, cy + 30], fill=(255, 255, 255, 255), outline=(65, 155, 15, 255), width=5)

    # Pupils
    draw.ellipse([cx - 88, cy - 52, cx - 38, cy - 2], fill=(35, 42, 48, 255))
    draw.ellipse([cx + 38, cy - 52, cx + 88, cy - 2], fill=(35, 42, 48, 255))

    # Eye Glints
    draw.ellipse([cx - 60, cy - 46, cx - 44, cy - 30], fill=(255, 255, 255, 255))
    draw.ellipse([cx + 66, cy - 46, cx + 82, cy - 30], fill=(255, 255, 255, 255))

    # Golden Beak
    draw.polygon([(cx, cy + 28), (cx - 26, cy - 6), (cx + 26, cy - 6)], fill=(255, 185, 0, 255), outline=(215, 135, 0, 255))

    # iOS 6 Gloss Reflection Overlay
    gloss = Image.new("RGBA", size, (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(gloss)
    gdraw.ellipse([-100, -250, 612, 260], fill=(255, 255, 255, 50))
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
        bg = Image.new("RGB", (w, h), (75, 185, 18))
        draw = ImageDraw.Draw(bg)
        for y in range(h):
            t = y / float(h - 1)
            draw.line([(0, y), (w, y)], fill=(int(88 - 25 * t), int(204 - 40 * t), int(18 - 6 * t)))
        logo_s = min(w, h) // 3
        logo = master.resize((logo_s, logo_s), LANCZOS)
        bg.paste(logo, ((w - logo_s) // 2, (h - logo_s) // 2 - 30), logo)
        bg.save(os.path.join(OUT, name), "PNG")

    make_launch((320, 480), "Default.png")
    make_launch((640, 960), "Default@2x.png")
    make_launch((640, 1136), "Default-568h@2x.png")
    make_launch((768, 1024), "Default-Portrait~ipad.png")
    make_launch((1536, 2048), "Default-Portrait@2x~ipad.png")
    print("Done generating LingoLearn assets.")

if __name__ == "__main__":
    main()
