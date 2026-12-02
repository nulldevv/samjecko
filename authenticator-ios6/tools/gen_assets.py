#!/usr/bin/env python3
"""Generates the app icon and launch images for Authenticator on iOS 6 (matches the project suite style).

Usage: python3 tools/gen_assets.py Resources
"""
import math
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


def build_shield_points(cx, cy, half_w, top_y, mid_y, bot_y, y_offset=0):
    pts = []
    steps = 16
    # Top arch
    for i in range(steps + 1):
        t = i / float(steps)
        x = (cx - half_w) + (2 * half_w) * t
        arch = -16 * (1 - 4 * (t - 0.5) ** 2)
        pts.append((x, top_y + 14 + arch + y_offset))
    # Right side
    pts.append((cx + half_w, mid_y + y_offset))
    # Right curve to bottom tip
    for i in range(1, steps + 1):
        t = i / float(steps)
        x = (cx + half_w) + (cx - (cx + half_w)) * (t ** 1.25)
        y = mid_y + (bot_y - mid_y) * (t ** 0.85)
        pts.append((x, y + y_offset))
    # Left curve from bottom tip
    for i in range(1, steps + 1):
        t = i / float(steps)
        x = cx + ((cx - half_w) - cx) * (t ** 0.85)
        y = bot_y + (mid_y - bot_y) * (t ** 1.25)
        pts.append((x, y + y_offset))
    pts.append((cx - half_w, mid_y + y_offset))
    return pts


_BASE_ICON = None


def base_icon():
    """1024x1024 master icon with authentic iOS 6 gloss, security shield and padlock."""
    global _BASE_ICON
    if _BASE_ICON is not None:
        return _BASE_ICON

    base = 1024
    # Deep royal cobalt blue to rich midnight blue gradient
    img = vertical_gradient((base, base), (42, 114, 212), (18, 56, 126)).convert("RGBA")

    # Gloss overlay on top half
    gloss = Image.new("RGBA", (base, base), (0, 0, 0, 0))
    gd = ImageDraw.Draw(gloss)
    gd.rectangle((0, 0, base, int(base * 0.48)), fill=(255, 255, 255, 30))
    img = Image.alpha_composite(img, gloss)

    draw = ImageDraw.Draw(img)

    cx, cy = base // 2, int(base * 0.50)
    half_w = int(base * 0.28)
    top_y = cy - int(base * 0.28)
    mid_y = cy + int(base * 0.04)
    bot_y = cy + int(base * 0.30)

    # 1. Embossed drop shadow under shield
    s_off = int(base * 0.018)
    shadow_shield = build_shield_points(cx, cy, half_w, top_y, mid_y, bot_y, y_offset=s_off)
    draw.polygon(shadow_shield, fill=(0, 0, 0, 85))

    # 2. Crisp white shield body
    shield_pts = build_shield_points(cx, cy, half_w, top_y, mid_y, bot_y, y_offset=0)
    draw.polygon(shield_pts, fill=(255, 255, 255, 250))

    # 3. Inner Padlock (in deep royal blue to create a bold, crisp embossed emblem)
    lock_color = (28, 76, 156, 255)
    lock_cy = cy + int(base * 0.02)
    sh_rad = int(base * 0.08)
    sh_thick = int(base * 0.038)
    sh_top = lock_cy - int(base * 0.15)

    # Shackle arch (U loop)
    sh_box = [cx - sh_rad, sh_top, cx + sh_rad, sh_top + 2 * sh_rad]
    draw.arc(sh_box, 180, 0, fill=lock_color, width=sh_thick)
    # Shackle vertical legs
    draw.line([(cx - sh_rad + sh_thick // 2, sh_top + sh_rad), (cx - sh_rad + sh_thick // 2, lock_cy + 8)], fill=lock_color, width=sh_thick)
    draw.line([(cx + sh_rad - sh_thick // 2, sh_top + sh_rad), (cx + sh_rad - sh_thick // 2, lock_cy + 8)], fill=lock_color, width=sh_thick)

    # Padlock body
    body_w = int(base * 0.22)
    body_h = int(base * 0.17)
    body_box = [cx - body_w // 2, lock_cy, cx + body_w // 2, lock_cy + body_h]
    draw.rounded_rectangle(body_box, radius=int(base * 0.024), fill=lock_color)

    # Padlock Keyhole (crisp white)
    kh_y = lock_cy + int(body_h * 0.32)
    kh_rad = int(base * 0.024)
    draw.ellipse([cx - kh_rad, kh_y - kh_rad, cx + kh_rad, kh_y + kh_rad], fill=(255, 255, 255, 255))
    kh_slot = [
        (cx - int(base * 0.012), kh_y),
        (cx + int(base * 0.012), kh_y),
        (cx + int(base * 0.018), kh_y + int(base * 0.05)),
        (cx - int(base * 0.018), kh_y + int(base * 0.05)),
    ]
    draw.polygon(kh_slot, fill=(255, 255, 255, 255))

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
    # Deep royal blue background for launch image
    img = vertical_gradient((w, h), (40, 110, 206), (16, 52, 120))
    d = ImageDraw.Draw(img)
    s = int(min(w, h) * 0.22)
    icon = make_icon(s)
    mask = Image.new("L", (s, s), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, s - 1, s - 1), radius=int(s * 0.22), fill=255)
    cx, cy = w // 2, int(h * 0.42)
    img.paste(icon, (cx - s // 2, cy - s // 2), mask)
    fnt = font(int(min(w, h) * 0.065))
    tw, th, l, t = text_size(d, "authenticator", fnt)
    d.text((cx - tw // 2 - l, cy + s // 2 + int(s * 0.25) - t), "authenticator", font=fnt, fill=(240, 245, 255))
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

    # iTunesArtwork (square 512 & 1024 for App Store / ad-hoc install)
    base_icon().resize((512, 512), LANCZOS).save(os.path.join(OUT, "iTunesArtwork"), format="PNG")
    base_icon().resize((1024, 1024), LANCZOS).save(os.path.join(OUT, "iTunesArtwork@2x"), format="PNG")
    print("artwork iTunesArtwork, iTunesArtwork@2x")

    for name, (w, h) in LAUNCH.items():
        make_launch(w, h).save(os.path.join(OUT, name), "PNG")
        print("launch", name)

    for name, size in LOGOS.items():
        make_logo(size).save(os.path.join(OUT, name), "PNG")
        print("logo", name)
