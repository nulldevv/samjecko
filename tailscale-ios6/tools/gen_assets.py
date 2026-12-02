#!/usr/bin/env python3
"""Generates the app icon and launch images for Tailscale on iOS 6 (run in CI, needs Pillow).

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
    """1024x1024 master icon with skeuomorphic iOS 6 gloss and Tailscale node cluster."""
    global _BASE_ICON
    if _BASE_ICON is not None:
        return _BASE_ICON

    base = 1024
    # Deep slate-graphite to rich midnight gradient
    img = vertical_gradient((base, base), (48, 54, 68), (18, 22, 30)).convert("RGBA")

    # Gloss overlay on top half
    gloss = Image.new("RGBA", (base, base), (0, 0, 0, 0))
    gd = ImageDraw.Draw(gloss)
    gd.rectangle((0, 0, base, int(base * 0.48)), fill=(255, 255, 255, 24))
    img = Image.alpha_composite(img, gloss)

    draw = ImageDraw.Draw(img)

    # Center 3x3 mesh constellation
    cx, cy = base // 2, base // 2
    spacing = int(base * 0.20)
    radius = int(base * 0.060)
    small_radius = int(base * 0.028)

    # Active mesh nodes in 3x3 grid:
    # (0, 1), (1, 0), (1, 1), (1, 2), (2, 1) -> the classic mesh cross
    # Fainter inactive nodes at the corners: (0,0), (0,2), (2,0), (2,2)
    active_grid = {
        (0, 1),
        (1, 0), (1, 1), (1, 2),
        (2, 1)
    }

    # Connection lines between active nodes
    line_w = int(base * 0.024)
    # horizontal: (1,0) to (1,2)
    x_left = cx - spacing
    x_right = cx + spacing
    y_mid = cy
    draw.line([(x_left, y_mid), (x_right, y_mid)], fill=(255, 255, 255, 210), width=line_w)

    # vertical: (0,1) to (2,1)
    y_top = cy - spacing
    y_bot = cy + spacing
    x_mid = cx
    draw.line([(x_mid, y_top), (x_mid, y_bot)], fill=(255, 255, 255, 210), width=line_w)

    for r in range(3):
        for c in range(3):
            px = cx + (c - 1) * spacing
            py = cy + (r - 1) * spacing
            if (r, c) in active_grid:
                # White glowing node with subtle shadow and specular dot
                draw.ellipse((px - radius - 3, py - radius + 2, px + radius + 3, py + radius + 6), fill=(0, 0, 0, 90))
                draw.ellipse((px - radius, py - radius, px + radius, py + radius), fill=(255, 255, 255, 255))
                in_r = int(radius * 0.4)
                draw.ellipse((px - in_r, py - in_r - 2, px + in_r, py + in_r - 2), fill=(240, 245, 255, 255))
            else:
                # Dim placeholder node
                draw.ellipse((px - small_radius, py - small_radius, px + small_radius, py + small_radius), fill=(255, 255, 255, 45))

    _BASE_ICON = img.convert("RGB")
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
    img = vertical_gradient((w, h), (42, 46, 56), (22, 26, 34))
    d = ImageDraw.Draw(img)
    s = int(min(w, h) * 0.22)
    icon = make_icon(s)
    mask = Image.new("L", (s, s), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, s - 1, s - 1), radius=int(s * 0.22), fill=255)
    cx, cy = w // 2, int(h * 0.42)
    img.paste(icon, (cx - s // 2, cy - s // 2), mask)
    fnt = font(int(min(w, h) * 0.065))
    tw, th, l, t = text_size(d, "MeshNet", fnt)
    d.text((cx - tw // 2 - l, cy + s // 2 + int(s * 0.25) - t), "MeshNet", font=fnt, fill=(210, 215, 225))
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
