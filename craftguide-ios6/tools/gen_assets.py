#!/usr/bin/env python3
"""Generates app icon and launch images for CraftGuide on iOS 6."""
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

    # Pixelated Minecraft Crafting Table Icon
    # Rich oak wood background
    for y in range(512):
        for x in range(512):
            # Procedural wood grain pattern
            grain = int(10 * math.sin(x * 0.08) + 8 * math.cos(y * 0.12))
            r = min(255, max(0, 162 + grain))
            g = min(255, max(0, 114 + grain))
            b = min(255, max(0, 68 + grain))
            draw.point((x, y), fill=(r, g, b, 255))

    # Dark oak wooden border
    border = 28
    draw.rectangle([0, 0, 511, border], fill=(108, 70, 38, 255))
    draw.rectangle([0, 512 - border, 511, 511], fill=(108, 70, 38, 255))
    draw.rectangle([0, 0, border, 511], fill=(108, 70, 38, 255))
    draw.rectangle([512 - border, 0, 511, 511], fill=(108, 70, 38, 255))

    # Corner metal brackets / rivets
    rivet_color = (65, 65, 70, 255)
    rivet_hi = (130, 130, 140, 255)
    for cx, cy in [(40, 40), (472, 40), (40, 472), (472, 472)]:
        draw.rectangle([cx - 14, cy - 14, cx + 14, cy + 14], fill=rivet_color, outline=rivet_hi, width=3)

    # 3x3 Crafting Grid on the Table
    gx, gy = 86, 86
    gw = 340
    step = gw // 3
    # Grid background plate
    draw.rectangle([gx - 6, gy - 6, gx + gw + 6, gy + gw + 6], fill=(50, 45, 40, 255))
    for r in range(3):
        for c in range(3):
            sx = gx + c * step
            sy = gy + r * step
            # Beveled inset slot
            draw.rectangle([sx + 4, sy + 4, sx + step - 4, sy + step - 4], fill=(130, 120, 105, 255), outline=(40, 35, 30, 255), width=4)
            # Inner lighter highlight
            draw.line([(sx + 6, sy + step - 6), (sx + step - 6, sy + step - 6)], fill=(160, 150, 135, 255), width=2)
            draw.line([(sx + step - 6, sy + 6), (sx + step - 6, sy + step - 6)], fill=(160, 150, 135, 255), width=2)

    # Diamond Pickaxe in the center slot!
    # Pickaxe head (cyan diamond)
    pcx, pcy = gx + step + step // 2, gy + step + step // 2
    # Stick
    for i in range(-25, 25, 4):
        draw.rectangle([pcx + i - 3, pcy + i - 3, pcx + i + 3, pcy + i + 3], fill=(100, 65, 35, 255))
    # Diamond blade arch
    for i in range(-32, 33, 4):
        arch_y = int(14 * math.sin((i + 32) / 64.0 * math.pi))
        draw.rectangle([pcx - 20 + i - 4, pcy - 20 - arch_y - 4, pcx - 20 + i + 4, pcy - 20 - arch_y + 4], fill=(45, 215, 220, 255), outline=(20, 130, 140, 255), width=1)

    # iOS 6 Gloss Reflection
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

    # iTunesArtwork
    mask512 = rounded_mask((512, 512), 90)
    ia = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    ia.paste(master, (0, 0), mask512)
    ia.save(os.path.join(OUT, "iTunesArtwork"), "PNG")
    master.save(os.path.join(OUT, "iTunesArtwork@2x"), "PNG")

    # Launch Images
    def make_launch(size, name):
        w, h = size
        bg = Image.new("RGB", (w, h), (40, 36, 32))
        draw = ImageDraw.Draw(bg)
        for y in range(h):
            t = y / float(h - 1)
            v = int(32 + 16 * t)
            draw.line([(0, y), (w, y)], fill=(v + 4, v + 2, v))
        logo_s = min(w, h) // 3
        logo = master.resize((logo_s, logo_s), LANCZOS)
        bg.paste(logo, ((w - logo_s) // 2, (h - logo_s) // 2 - 30), logo)
        bg.save(os.path.join(OUT, name), "PNG")

    make_launch((320, 480), "Default.png")
    make_launch((640, 960), "Default@2x.png")
    make_launch((640, 1136), "Default-568h@2x.png")
    make_launch((768, 1024), "Default-Portrait~ipad.png")
    make_launch((1536, 2048), "Default-Portrait@2x~ipad.png")
    print("Done generating CraftGuide assets.")

if __name__ == "__main__":
    main()
