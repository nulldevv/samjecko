#!/usr/bin/env python3
"""Generates app icon and launch images for iMic Remote on iOS 6."""
import math
import os
import sys
from PIL import Image, ImageDraw, ImageFont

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

    # Background metallic dark gradient
    for y in range(512):
        t = y / 511.0
        r = int(25 + 15 * math.sin(t * math.pi))
        g = int(28 + 15 * math.sin(t * math.pi))
        b = int(35 + 20 * math.sin(t * math.pi))
        draw.line([(0, y), (511, y)], fill=(r, g, b, 255))

    # Outer decorative glow / circular dial
    cx, cy = 256, 256
    draw.ellipse([cx - 200, cy - 200, cx + 200, cy + 200], fill=(40, 42, 50, 255), outline=(70, 75, 90, 255), width=6)
    draw.ellipse([cx - 180, cy - 180, cx + 180, cy + 180], fill=(20, 22, 28, 255), outline=(100, 110, 130, 255), width=2)

    # Classic Studio Microphone Capsule (Capsule Body)
    # Microphone head with metallic mesh
    mic_w = 120
    mic_top = 110
    mic_bot = 270
    draw.rounded_rectangle([cx - mic_w // 2, mic_top, cx + mic_w // 2, mic_bot], radius=40, fill=(180, 185, 195, 255), outline=(220, 225, 235, 255), width=5)

    # Mesh grid horizontal lines
    for ly in range(mic_top + 20, mic_bot - 10, 16):
        draw.line([(cx - mic_w // 2 + 8, ly), (cx + mic_w // 2 - 8, ly)], fill=(70, 75, 85, 255), width=3)
    # Mesh grid vertical lines
    for lx in range(cx - mic_w // 2 + 18, cx + mic_w // 2 - 10, 18):
        draw.line([(lx, mic_top + 12), (lx, mic_bot - 8)], fill=(70, 75, 85, 255), width=2)

    # Mesh highlight band
    draw.line([(cx - mic_w // 2 + 4, (mic_top + mic_bot) // 2), (cx + mic_w // 2 - 4, (mic_top + mic_bot) // 2)], fill=(240, 245, 255, 255), width=6)

    # Microphone U-shaped cradle
    cradle_top = 210
    cradle_bot = 320
    cradle_w = 170
    draw.arc([cx - cradle_w // 2, cradle_top, cx + cradle_w // 2, cradle_bot + 20], start=0, end=180, fill=(210, 215, 225, 255), width=12)

    # Microphone Stand Stem
    draw.rectangle([cx - 10, cradle_bot + 10, cx + 10, 390], fill=(160, 165, 175, 255), outline=(200, 205, 215, 255), width=2)
    # Microphone Base
    draw.ellipse([cx - 90, 380, cx + 90, 420], fill=(130, 135, 145, 255), outline=(190, 195, 205, 255), width=4)

    # Soundwaves radiating (cyan/blue neon)
    for radius, alpha in [(120, 200), (150, 150), (180, 100)]:
        wave_color = (0, 210, 255, alpha)
        # Left wave arc
        draw.arc([cx - radius - 50, cy - radius, cx - 50 + radius, cy + radius], start=120, end=240, fill=wave_color, width=6)
        # Right wave arc
        draw.arc([cx + 50 - radius, cy - radius, cx + 50 + radius, cy + radius], start=300, end=60, fill=wave_color, width=6)

    # iOS 6 Gloss Arc Overlay (top half reflection)
    gloss = Image.new("RGBA", size, (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(gloss)
    gdraw.ellipse([-100, -250, 612, 280], fill=(255, 255, 255, 55))
    img = Image.alpha_composite(img, gloss)

    return img

def main():
    master = generate_master_icon()
    
    # Standard iOS icon sizes:
    # (filename, size, corner_radius)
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

    # iTunesArtwork (512x512 with square or rounded)
    itunes = master.copy()
    mask512 = rounded_mask((512, 512), 90)
    ia = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    ia.paste(itunes, (0, 0), mask512)
    ia.save(os.path.join(OUT, "iTunesArtwork"), "PNG")
    master.save(os.path.join(OUT, "iTunesArtwork@2x"), "PNG")

    # Launch Images
    def make_launch(size, name):
        w, h = size
        bg = Image.new("RGB", (w, h), (30, 32, 38))
        draw = ImageDraw.Draw(bg)
        # Gradient
        for y in range(h):
            t = y / float(h - 1)
            v = int(22 + 18 * t)
            draw.line([(0, y), (w, y)], fill=(v, v + 2, v + 6))
        # Center small logo
        logo_s = min(w, h) // 3
        logo = master.resize((logo_s, logo_s), LANCZOS)
        bg.paste(logo, ((w - logo_s) // 2, (h - logo_s) // 2 - 30), logo)
        bg.save(os.path.join(OUT, name), "PNG")

    make_launch((320, 480), "Default.png")
    make_launch((640, 960), "Default@2x.png")
    make_launch((640, 1136), "Default-568h@2x.png")
    make_launch((768, 1024), "Default-Portrait~ipad.png")
    make_launch((1536, 2048), "Default-Portrait@2x~ipad.png")
    print("Done generating iMic assets.")

if __name__ == "__main__":
    main()
