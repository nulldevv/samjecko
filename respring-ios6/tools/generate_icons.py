#!/usr/bin/env python3
import os
import math
from PIL import Image, ImageDraw, ImageFilter

_R = getattr(Image, "Resampling", Image)
LANCZOS = getattr(_R, "LANCZOS", getattr(Image, "ANTIALIAS", Image.NEAREST))

def create_master_icon():
    """
    Renders an ultra-high-resolution 2048x2048 master icon.
    Skeuomorphic iOS 6 aesthetic with iconic Charli XCX Brat lime green (#8ACE00).
    """
    size = 2048
    center = size / 2.0

    # 1. Base dark brushed slate-obsidian gradient background
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    for y in range(size):
        t = y / float(size)
        # Deep slate top (28, 33, 40) down to obsidian black (12, 14, 16)
        r = int(28 * (1.0 - t * 0.60))
        g = int(34 * (1.0 - t * 0.60))
        b = int(42 * (1.0 - t * 0.60))
        draw.line([(0, y), (size, y)], fill=(r, g, b, 255))

    # Outer metallic border / chamfer
    border_w = int(size * 0.018)
    draw.rectangle([0, 0, size - 1, size - 1], outline=(55, 65, 75, 255), width=border_w)

    # 2. Concentric reload track (embossed groove)
    radius = size * 0.33
    track_w = int(size * 0.075)

    # Groove outer drop shadow
    groove_bg = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(groove_bg)
    bbox_shadow = [center - radius - track_w // 2 - 4, center - radius - track_w // 2 + 8,
                   center + radius + track_w // 2 + 4, center + radius + track_w // 2 + 16]
    gdraw.arc(bbox_shadow, start=0, end=360, fill=(0, 0, 0, 160), width=track_w + 12)
    groove_bg = groove_bg.filter(ImageFilter.GaussianBlur(16))
    img = Image.alpha_composite(img, groove_bg)

    # Groove base track (dark metallic recessed slot)
    draw = ImageDraw.Draw(img)
    bbox_track = [center - radius - track_w // 2, center - radius - track_w // 2,
                  center + radius + track_w // 2, center + radius + track_w // 2]
    draw.arc(bbox_track, start=0, end=360, fill=(18, 22, 26, 255), width=track_w)

    # Subtle inner groove rim highlight
    draw.arc([center - radius - track_w // 2 + 2, center - radius - track_w // 2 + 2,
              center + radius + track_w // 2 - 2, center + radius + track_w // 2 - 2],
             start=0, end=360, fill=(45, 55, 65, 140), width=int(size * 0.004))

    # 3. Soft Neon Brat Lime Green Glow layer
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow)
    # Brat green: #8ACE00 -> (138, 206, 0)
    glow_color = (138, 206, 0, 180)
    glow_draw.arc(bbox_track, start=25, end=175, fill=glow_color, width=track_w + 30)
    glow_draw.arc(bbox_track, start=205, end=355, fill=glow_color, width=track_w + 30)
    glow = glow.filter(ImageFilter.GaussianBlur(32))
    img = Image.alpha_composite(img, glow)

    # 4. Crisp Glowing Reload Arcs
    arrows_layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    adraw = ImageDraw.Draw(arrows_layer)

    # Primary brat green arc body
    primary_brat = (138, 206, 0, 255)
    bright_brat = (185, 245, 45, 255)

    adraw.arc(bbox_track, start=28, end=170, fill=primary_brat, width=track_w)
    adraw.arc(bbox_track, start=208, end=350, fill=primary_brat, width=track_w)

    # Inner bright core line for 3D neon specular highlight
    core_w = int(track_w * 0.35)
    bbox_core = [center - radius - core_w // 2, center - radius - core_w // 2,
                 center + radius + core_w // 2, center + radius + core_w // 2]
    adraw.arc(bbox_core, start=35, end=165, fill=bright_brat, width=core_w)
    adraw.arc(bbox_core, start=215, end=345, fill=bright_brat, width=core_w)

    # Arrow heads at ~170 deg and ~350 deg
    head_size = track_w * 1.75
    for angle_deg in [170, 350]:
        rad = math.radians(angle_deg)
        # Tangent angle points in clockwise circular direction
        tangent = rad + math.pi / 2.0
        
        # Tip of the arrow head
        tip_x = center + radius * math.cos(rad) + head_size * 0.35 * math.cos(tangent)
        tip_y = center + radius * math.sin(rad) + head_size * 0.35 * math.sin(tangent)
        
        # Base of the arrow head
        base_cx = center + radius * math.cos(rad) - head_size * 0.45 * math.cos(tangent)
        base_cy = center + radius * math.sin(rad) - head_size * 0.45 * math.sin(tangent)
        
        normal = rad # perpendicular to tangent
        p1 = (tip_x, tip_y)
        p2 = (base_cx + head_size * 0.65 * math.cos(normal),
              base_cy + head_size * 0.65 * math.sin(normal))
        p3 = (base_cx - head_size * 0.65 * math.cos(normal),
              base_cy - head_size * 0.65 * math.sin(normal))
        
        # Arrow drop shadow
        s_off = int(size * 0.008)
        adraw.polygon([(p1[0], p1[1] + s_off), (p2[0], p2[1] + s_off), (p3[0], p3[1] + s_off)], fill=(0, 0, 0, 140))
        # Arrow body
        adraw.polygon([p1, p2, p3], fill=primary_brat)
        # Highlighted inner triangle
        p1_h = (tip_x - head_size * 0.1 * math.cos(tangent), tip_y - head_size * 0.1 * math.sin(tangent))
        p2_h = (base_cx + head_size * 0.35 * math.cos(normal), base_cy + head_size * 0.35 * math.sin(normal))
        p3_h = (base_cx - head_size * 0.35 * math.cos(normal), base_cy - head_size * 0.35 * math.sin(normal))
        adraw.polygon([p1_h, p2_h, p3_h], fill=bright_brat)

    img = Image.alpha_composite(img, arrows_layer)

    # 5. Center status jewel / glowing orb
    jewel = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    jdraw = ImageDraw.Draw(jewel)
    jr = int(size * 0.075)

    # Jewel shadow
    jdraw.ellipse([center - jr, center - jr + 6, center + jr, center + jr + 6], fill=(0, 0, 0, 160))
    # Jewel dark bezel
    jdraw.ellipse([center - jr, center - jr, center + jr, center + jr], fill=(25, 30, 35, 255))
    # Glowing green core
    in_jr = int(jr * 0.75)
    jdraw.ellipse([center - in_jr, center - in_jr, center + in_jr, center + in_jr], fill=(138, 206, 0, 255))
    # Specular white gloss dot
    dot_r = int(in_jr * 0.35)
    dot_cx = center - int(in_jr * 0.25)
    dot_cy = center - int(in_jr * 0.35)
    jdraw.ellipse([dot_cx - dot_r, dot_cy - dot_r, dot_cx + dot_r, dot_cy + dot_r], fill=(255, 255, 255, 230))
    img = Image.alpha_composite(img, jewel)

    # 6. Classic Skeuomorphic Apple iOS 6 curved gloss glass reflection
    gloss = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(gloss)
    gloss_h = int(size * 0.52)
    for y in range(gloss_h):
        ratio = y / float(gloss_h)
        # Smooth glass light falloff
        alpha = int(75 * math.cos(ratio * (math.pi / 2.0)))
        gdraw.line([(0, y), (size, y)], fill=(255, 255, 255, alpha))

    # Mask gloss with an elliptical curve
    gloss_mask = Image.new("L", (size, size), 0)
    gmdraw = ImageDraw.Draw(gloss_mask)
    gmdraw.ellipse([-int(size * 0.25), -int(size * 0.20), int(size * 1.25), int(size * 0.62)], fill=255)
    gloss.putalpha(Image.composite(gloss.split()[3], Image.new("L", (size, size), 0), gloss_mask))
    img = Image.alpha_composite(img, gloss)

    return img

_MASTER = None

def get_master():
    global _MASTER
    if _MASTER is None:
        _MASTER = create_master_icon()
    return _MASTER

def make_icon(size):
    master = get_master()
    # Downscale smoothly from 2048x2048 to target size * 4 for supersampled corner rounding
    big = size * 4
    high_res = master.resize((big, big), LANCZOS)

    # Anti-aliased rounded rectangle mask (iOS 6 standard radius: 0.1757)
    mask = Image.new("L", (big, big), 0)
    radius = int(big * 0.1757)
    draw_mask = ImageDraw.Draw(mask)
    draw_mask.rounded_rectangle([0, 0, big - 1, big - 1], radius=radius, fill=255)

    # Skeuomorphic inner edge highlight and shadow bevel
    bevel = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    bdraw = ImageDraw.Draw(bevel)
    bdraw.rounded_rectangle([0, 0, big - 1, big - 1], radius=radius, outline=(140, 160, 180, 180), width=max(1, int(big * 0.012)))
    high_res = Image.alpha_composite(high_res, bevel)

    # Apply alpha mask
    high_res.putalpha(mask)

    # Downscale cleanly to final target size with LANCZOS
    return high_res.resize((size, size), LANCZOS)

def create_black_launch(width, height):
    return Image.new("RGB", (width, height), (0, 0, 0))

def main():
    os.makedirs("Resources", exist_ok=True)

    icons = [
        ("Icon.png", 57),
        ("Icon@2x.png", 114),
        ("Icon-72.png", 72),
        ("Icon-72@2x.png", 144),
        ("Icon-Small.png", 29),
        ("Icon-Small@2x.png", 58),
        ("Icon-Small-50.png", 50),
        ("Icon-Small-50@2x.png", 100),
        ("Icon-60@2x.png", 120),
        ("Icon-60@3x.png", 180),
        ("Icon-76.png", 76),
        ("Icon-76@2x.png", 152),
        ("Icon-83.5@2x.png", 167),
    ]

    print("Generating master icon (2048x2048)...")
    get_master()

    for name, s in icons:
        ic = make_icon(s)
        path = os.path.join("Resources", name)
        ic.save(path, "PNG")
        print(f"Generated {name} ({s}x{s})")

    launches = [
        ("Default.png", 320, 480),
        ("Default@2x.png", 640, 960),
        ("Default-568h@2x.png", 640, 1136),
        ("Default-Portrait~ipad.png", 768, 1024),
        ("Default-Portrait@2x~ipad.png", 1536, 2048),
        ("Default-Landscape~ipad.png", 1024, 768),
        ("Default-Landscape@2x~ipad.png", 2048, 1536),
    ]

    for name, w, h in launches:
        ln = create_black_launch(w, h)
        ln.save(os.path.join("Resources", name), "PNG")
        print(f"Generated {name} ({w}x{h})")

if __name__ == "__main__":
    main()
