#!/usr/bin/env python3
"""
Generate icons and UI assets for DuoLearn iOS 6 application.
"""
import os
import math
from PIL import Image, ImageDraw, ImageFilter

Resampling = getattr(Image, "Resampling", Image)

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
RES_DIR = os.path.join(SCRIPT_DIR, "Resources")
os.makedirs(RES_DIR, exist_ok=True)

ICON_SPECS = [
    ("Icon.png", 57),
    ("Icon@2x.png", 114),
    ("Icon-72.png", 72),
    ("Icon-72@2x.png", 144),
    ("Icon-Small.png", 29),
    ("Icon-Small@2x.png", 58),
    ("Icon-Small-50.png", 50),
    ("Icon-Small-50@2x.png", 100),
    ("Icon-60@2x.png", 120),
    ("Icon-76.png", 76),
    ("Icon-76@2x.png", 152),
]

def draw_duo_icon(size):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Corner radius ~ 17.5%
    radius = int(round(size * 0.175))
    mask = Image.new("L", (size, size), 0)
    mask_draw = ImageDraw.Draw(mask)
    mask_draw.rounded_rectangle([0, 0, size - 1, size - 1], radius=radius, fill=255)

    base = Image.new("RGBA", (size, size), (88, 204, 2, 255)) # Duolingo green
    base_draw = ImageDraw.Draw(base)

    # Subtle gradient top to bottom
    for y in range(size):
        alpha = int(40 * (1.0 - y / float(size)))
        base_draw.line([(0, y), (size, y)], fill=(120, 230, 20, alpha))

    # Duo owl face features
    cx, cy = size / 2.0, size / 2.0
    scale = size / 100.0

    # Big outer eye circles (white)
    eye_offset = 18 * scale
    eye_radius = 16 * scale
    eye_y = cy - 4 * scale

    base_draw.ellipse([cx - eye_offset - eye_radius, eye_y - eye_radius,
                       cx - eye_offset + eye_radius, eye_y + eye_radius], fill=(255, 255, 255, 255))
    base_draw.ellipse([cx + eye_offset - eye_radius, eye_y - eye_radius,
                       cx + eye_offset + eye_radius, eye_y + eye_radius], fill=(255, 255, 255, 255))

    # Inner pupils (dark brown/black)
    pupil_r = 8 * scale
    base_draw.ellipse([cx - eye_offset - pupil_r + 2*scale, eye_y - pupil_r,
                       cx - eye_offset + pupil_r + 2*scale, eye_y + pupil_r], fill=(35, 45, 55, 255))
    base_draw.ellipse([cx + eye_offset - pupil_r - 2*scale, eye_y - pupil_r,
                       cx + eye_offset + pupil_r - 2*scale, eye_y + pupil_r], fill=(35, 45, 55, 255))

    # Eye glints (white highlights)
    glint_r = 3 * scale
    base_draw.ellipse([cx - eye_offset + 1*scale, eye_y - 4*scale,
                       cx - eye_offset + 1*scale + glint_r*2, eye_y - 4*scale + glint_r*2], fill=(255, 255, 255, 255))
    base_draw.ellipse([cx + eye_offset - 3*scale, eye_y - 4*scale,
                       cx + eye_offset - 3*scale + glint_r*2, eye_y - 4*scale + glint_r*2], fill=(255, 255, 255, 255))

    # Orange beak
    beak_w = 12 * scale
    beak_h = 14 * scale
    beak_y = eye_y + 10 * scale
    beak_pts = [
        (cx - beak_w, beak_y),
        (cx + beak_w, beak_y),
        (cx, beak_y + beak_h)
    ]
    base_draw.polygon(beak_pts, fill=(255, 150, 0, 255))

    # iOS 6 glass gloss shine on top half
    gloss = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gloss_draw = ImageDraw.Draw(gloss)
    gloss_draw.ellipse([-size * 0.2, -size * 0.6, size * 1.2, size * 0.55], fill=(255, 255, 255, 60))

    base = Image.alpha_composite(base, gloss)
    img.paste(base, (0, 0), mask=mask)
    return img

for name, sz in ICON_SPECS:
    icon = draw_duo_icon(sz)
    out_path = os.path.join(RES_DIR, name)
    icon.save(out_path, "PNG")
    print(f"Generated {name} ({sz}x{sz})")

print("DuoLearn icon generation complete.")
