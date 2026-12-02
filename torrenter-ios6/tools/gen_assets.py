#!/usr/bin/env python3
"""Generates the app icon and launch images for Torrenter on iOS 6 (run in CI, needs Pillow).

Usage: python3 tools/gen_assets.py Resources
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

OUT = sys.argv[1] if len(sys.argv) > 1 else "Resources"
os.makedirs(OUT, exist_ok=True)

FONT_CANDIDATES = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/dejavu/DejaVuSans-Bold.ttf",
    "/Library/Fonts/Arial Bold.ttf",
    "C:/Windows/Fonts/arialbd.ttf",
]

_R = getattr(Image, "Resampling", Image)
LANCZOS, NEAREST = _R.LANCZOS, _R.NEAREST


def font(size):
    for path in FONT_CANDIDATES:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    try:
        return ImageFont.load_default(size)
    except TypeError:
        sys.exit("gen_assets: no TrueType font found (install fonts-dejavu-core)")


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def vertical_gradient(size, top, bottom):
    w, h = size
    col = Image.new("RGB", (1, h))
    col.putdata([lerp(top, bottom, y / max(1, h - 1)) for y in range(h)])
    return col.resize((w, h), NEAREST)


def text_size(draw, text, fnt):
    if hasattr(draw, "textbbox"):
        l, t, r, b = draw.textbbox((0, 0), text, font=fnt)
        return r - l, b - t, l, t
    w, h = draw.textsize(text, font=fnt)
    return w, h, 0, 0


_BASE_ICON = None


def base_icon():
    """1024x1024 master icon with skeuomorphic iOS 6 gloss and torrent swarm arrow."""
    global _BASE_ICON
    if _BASE_ICON is not None:
        return _BASE_ICON

    base = 1024
    # Iconic Charli XCX Brat lime green gradient (#8ACE00)
    img = vertical_gradient((base, base), (152, 226, 0), (114, 178, 0)).convert("RGBA")

    # Gloss overlay on top half
    gloss = Image.new("RGBA", (base, base), (0, 0, 0, 0))
    gd = ImageDraw.Draw(gloss)
    gd.rectangle((0, 0, base, int(base * 0.48)), fill=(255, 255, 255, 35))
    img = Image.alpha_composite(img, gloss)

    draw = ImageDraw.Draw(img)

    cx, cy = base // 2, int(base * 0.49)

    # Concentric peer swarm rings (subtle peer circles)
    for ring_r in [int(base * 0.32), int(base * 0.24)]:
        draw.ellipse((cx - ring_r, cy - ring_r, cx + ring_r, cy + ring_r), outline=(255, 255, 255, 60), width=int(base * 0.012))

    # Swarm dots around the circle
    import math
    for i in range(8):
        angle = i * (math.pi / 4)
        px = cx + int(base * 0.32 * math.cos(angle))
        py = cy + int(base * 0.32 * math.sin(angle))
        dot_r = int(base * 0.02)
        draw.ellipse((px - dot_r, py - dot_r, px + dot_r, py + dot_r), fill=(230, 255, 160, 220))

    # Large prominent downward download arrow with embossed shadow
    arrow_w = int(base * 0.16)
    arrow_head_w = int(base * 0.34)
    stem_top = cy - int(base * 0.22)
    stem_bot = cy + int(base * 0.04)
    arrow_tip = cy + int(base * 0.24)

    # Shadow
    s_off = int(base * 0.018)
    shadow_poly = [
        (cx - arrow_w // 2, stem_top + s_off),
        (cx + arrow_w // 2, stem_top + s_off),
        (cx + arrow_w // 2, stem_bot + s_off),
        (cx + arrow_head_w // 2, stem_bot + s_off),
        (cx, arrow_tip + s_off),
        (cx - arrow_head_w // 2, stem_bot + s_off),
        (cx - arrow_w // 2, stem_bot + s_off),
    ]
    draw.polygon(shadow_poly, fill=(0, 0, 0, 90))

    # Crisp white arrow body
    arrow_poly = [
        (cx - arrow_w // 2, stem_top),
        (cx + arrow_w // 2, stem_top),
        (cx + arrow_w // 2, stem_bot),
        (cx + arrow_head_w // 2, stem_bot),
        (cx, arrow_tip),
        (cx - arrow_head_w // 2, stem_bot),
        (cx - arrow_w // 2, stem_bot),
    ]
    draw.polygon(arrow_poly, fill=(255, 255, 255, 250))

    # Specular highlight inside arrow stem
    draw.line([(cx - arrow_w // 4, stem_top + 10), (cx - arrow_w // 4, stem_bot - 10)], fill=(255, 255, 255, 255), width=int(base * 0.02))

    # Horizontal base bracket / tray under arrow
    tray_y = arrow_tip + int(base * 0.06)
    tray_w = int(base * 0.38)
    tray_h = int(base * 0.035)
    tray_lip = int(base * 0.06)
    draw.line([(cx - tray_w // 2, tray_y - tray_lip), (cx - tray_w // 2, tray_y), (cx + tray_w // 2, tray_y), (cx + tray_w // 2, tray_y - tray_lip)], fill=(255, 255, 255, 240), width=tray_h)

    _BASE_ICON = img
    return _BASE_ICON


def make_icon(size):
    return base_icon().resize((size, size), LANCZOS)


def make_home_icon(size):
    icon = make_icon(size).convert("RGBA")
    big = size * 4
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), radius=int(big * 0.1757), fill=255)
    icon.putalpha(mask.resize((size, size), LANCZOS))
    return icon


def make_launch(w, h):
    # Brat lime green background for launch image
    img = vertical_gradient((w, h), (148, 220, 0), (110, 172, 0))
    d = ImageDraw.Draw(img)
    s = int(min(w, h) * 0.22)
    icon = make_icon(s)
    mask = Image.new("L", (s, s), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, s - 1, s - 1), radius=int(s * 0.22), fill=255)
    cx, cy = w // 2, int(h * 0.42)
    img.paste(icon, (cx - s // 2, cy - s // 2), mask)
    fnt = font(int(min(w, h) * 0.065))
    tw, th, l, t = text_size(d, "torrenter", fnt)
    d.text((cx - tw // 2 - l, cy + s // 2 + int(s * 0.25) - t), "torrenter", font=fnt, fill=(20, 35, 5))
    return img


def make_logo(size):
    icon = make_icon(size).convert("RGBA")
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), radius=int(size * 0.2237), fill=255)
    icon.putalpha(mask)
    return icon


ICONS = {
    # iOS 6
    "Icon.png": 57,
    "Icon@2x.png": 114,
    "Icon-72.png": 72,
    "Icon-72@2x.png": 144,
    "Icon-Small.png": 29,
    "Icon-Small@2x.png": 58,
    "Icon-Small-50.png": 50,
    "Icon-Small-50@2x.png": 100,
    # iOS 7 and newer (arm64 build)
    "Icon-60@2x.png": 120,
    "Icon-60@3x.png": 180,
    "Icon-76.png": 76,
    "Icon-76@2x.png": 152,
    "Icon-83.5@2x.png": 167,
}

LOGOS = {
    "LaunchLogo.png": 100,
    "LaunchLogo@2x.png": 200,
    "LaunchLogo@3x.png": 300,
}

LAUNCH = {
    "Default.png": (320, 480),
    "Default@2x.png": (640, 960),
    "Default-568h@2x.png": (640, 1136),
    "Default-Portrait~ipad.png": (768, 1004),
    "Default-Portrait@2x~ipad.png": (1536, 2008),
    "Default-Landscape~ipad.png": (1024, 748),
    "Default-Landscape@2x~ipad.png": (2048, 1496),
}

if __name__ == "__main__":
    for name, size in ICONS.items():
        make_home_icon(size).save(os.path.join(OUT, name), "PNG")
        print("icon", name)

    for name, (w, h) in LAUNCH.items():
        make_launch(w, h).save(os.path.join(OUT, name), "PNG")
        print("launch", name)

    for name, size in LOGOS.items():
        make_logo(size).save(os.path.join(OUT, name), "PNG")
        print("logo", name)
