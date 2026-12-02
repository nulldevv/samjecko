#!/usr/bin/env python3
"""Generates authentic iOS 6 skeuomorphic App Icon with a Metallic Shield and Golden Padlock.
"""
import os
import sys
import math
from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else "Resources"
os.makedirs(OUT, exist_ok=True)

_R = getattr(Image, "Resampling", Image)
LANCZOS, NEAREST = _R.LANCZOS, _R.NEAREST

def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))

def lerp_f(a, b, t):
    return a + (b - a) * t

def vertical_gradient(size, top, bottom):
    w, h = size
    col = Image.new("RGBA", (1, h))
    col.putdata([(*lerp(top, bottom, y / max(1, h - 1)), 255) for y in range(h)])
    return col.resize((w, h), NEAREST)

def build_shield_path(scale=1.0, offset_y=0):
    # Returns polygon points for shield centered at (512, 512 + offset_y)
    cx = 512
    top_y = 190 + offset_y
    mid_y = 520 + offset_y
    bot_y = 850 + offset_y
    half_w = 260 * scale
    
    pts = []
    # Top arch: from (cx - half_w, top_y + 15) curving up to (cx, top_y) then to (cx + half_w, top_y + 15)
    steps = 20
    for i in range(steps + 1):
        t = i / float(steps)
        x = (cx - half_w) + (2 * half_w) * t
        # arch offset: 0 at ends, -18 at center
        arch = -18 * (1 - 4 * (t - 0.5) ** 2) * scale
        pts.append((x, top_y + 15 * scale + arch))
    
    # Right side down to mid_y
    pts.append((cx + half_w, mid_y))
    
    # Right bottom curve to bot_y (cx, bot_y)
    for i in range(1, steps + 1):
        t = i / float(steps)
        x = lerp_f(cx + half_w, cx, (t ** 1.3))
        y = lerp_f(mid_y, bot_y, (t ** 0.8))
        pts.append((x, y))
        
    # Left bottom curve back from (cx, bot_y) to (cx - half_w, mid_y)
    for i in range(1, steps + 1):
        t = i / float(steps)
        x = lerp_f(cx, cx - half_w, (t ** 0.8))
        y = lerp_f(bot_y, mid_y, (t ** 1.3))
        pts.append((x, y))
        
    pts.append((cx - half_w, mid_y))
    return pts

def create_shield_lock_icon():
    W, H = 1024, 1024
    # Background: dark brushed navy/slate gradient
    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    bg = vertical_gradient((W, H), (28, 42, 64), (12, 16, 26))
    img.paste(bg, (0, 0))
    
    # Subtle radial illumination in center
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow)
    for r in range(480, 0, -8):
        frac = (480 - r) / 480.0
        alpha = int(70 * (frac ** 1.5))
        glow_draw.ellipse([512 - r, 512 - r, 512 + r, 512 + r], fill=(45, 110, 185, alpha))
    img = Image.alpha_composite(img, glow)
    
    # Fine horizontal texture stripes (skeuomorphic depth)
    tex = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    tex_draw = ImageDraw.Draw(tex)
    for y in range(0, H, 4):
        tex_draw.line([(0, y), (W, y)], fill=(255, 255, 255, 4))
    img = Image.alpha_composite(img, tex)

    # 1. SHIELD SHADOW
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow)
    sh_pts = build_shield_path(scale=1.03, offset_y=16)
    sdraw.polygon(sh_pts, fill=(0, 0, 0, 150))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    img = Image.alpha_composite(img, shadow)

    # 2. SHIELD METALLIC BEVEL (Outer rim)
    outer_pts = build_shield_path(scale=1.02, offset_y=0)
    rim_mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(rim_mask).polygon(outer_pts, fill=255)
    
    rim_grad = vertical_gradient((W, H), (230, 238, 250), (95, 110, 130))
    rim_img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rim_img.paste(rim_grad, (0, 0), rim_mask)
    img = Image.alpha_composite(img, rim_img)

    # 3. INNER SHIELD BODY (Deep royal sapphire enamel)
    inner_pts = build_shield_path(scale=0.92, offset_y=0)
    inner_mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(inner_mask).polygon(inner_pts, fill=255)
    
    shield_body = vertical_gradient((W, H), (26, 75, 148), (10, 28, 62))
    shield_img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    shield_img.paste(shield_body, (0, 0), inner_mask)
    
    # Add inner border gold line to shield
    inner_draw = ImageDraw.Draw(shield_img)
    gold_pts = build_shield_path(scale=0.90, offset_y=0)
    inner_draw.line(gold_pts + [gold_pts[0]], fill=(240, 195, 75, 220), width=6)
    img = Image.alpha_composite(img, shield_img)

    # 4. GOLDEN PADLOCK (Zámek)
    # Shackle (chrome metallic loop)
    shackle = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sh_draw = ImageDraw.Draw(shackle)
    
    # Shackle drop shadow
    sh_draw.arc([400, 310, 624, 534], 180, 0, fill=(0, 0, 0, 120), width=44)
    sh_draw.line([(422, 420), (422, 490)], fill=(0, 0, 0, 120), width=44)
    sh_draw.line([(602, 420), (602, 490)], fill=(0, 0, 0, 120), width=44)
    shackle = shackle.filter(ImageFilter.GaussianBlur(8))
    img = Image.alpha_composite(img, shackle)
    
    # Shackle metallic body
    sh_body = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sh_body_draw = ImageDraw.Draw(sh_body)
    sh_body_draw.arc([402, 302, 622, 522], 180, 0, fill=(225, 232, 242, 255), width=38)
    sh_body_draw.line([(421, 412), (421, 480)], fill=(200, 208, 220, 255), width=38)
    sh_body_draw.line([(603, 412), (603, 480)], fill=(200, 208, 220, 255), width=38)
    # Highlight on arch
    sh_body_draw.arc([406, 306, 618, 518], 210, 330, fill=(255, 255, 255, 230), width=12)
    img = Image.alpha_composite(img, sh_body)

    # Lock Body (Rich Polished Brass / Gold)
    # Shadow under lock body
    lock_shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ls_draw = ImageDraw.Draw(lock_shadow)
    ls_draw.rounded_rectangle([356, 456, 668, 706], radius=28, fill=(0, 0, 0, 160))
    lock_shadow = lock_shadow.filter(ImageFilter.GaussianBlur(12))
    img = Image.alpha_composite(img, lock_shadow)

    # Lock Body Outer Bevel
    lock_outer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    lo_draw = ImageDraw.Draw(lock_outer)
    lo_draw.rounded_rectangle([360, 450, 664, 694], radius=24, fill=(150, 105, 30, 255))
    img = Image.alpha_composite(img, lock_outer)

    # Lock Body Gold Gradient
    lock_mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(lock_mask).rounded_rectangle([366, 456, 658, 688], radius=20, fill=255)
    lock_grad = vertical_gradient((W, H), (255, 225, 110), (195, 140, 35))
    lock_img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    lock_img.paste(lock_grad, (0, 0), lock_mask)
    
    # Specular band across gold lock body
    spec = ImageDraw.Draw(lock_img)
    spec.line([(376, 464), (648, 464)], fill=(255, 255, 220, 180), width=4)
    img = Image.alpha_composite(img, lock_img)

    # Keyhole (Zámková dírka)
    kh_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    kh_draw = ImageDraw.Draw(kh_layer)
    # Outer glow / rim
    kh_draw.ellipse([494, 524, 530, 560], fill=(255, 235, 160, 140))
    kh_draw.polygon([(504, 550), (520, 550), (526, 616), (498, 616)], fill=(255, 235, 160, 140))
    # Keyhole dark cavity
    kh_draw.ellipse([496, 526, 528, 558], fill=(20, 15, 10, 255))
    kh_draw.polygon([(506, 552), (518, 552), (524, 614), (500, 614)], fill=(20, 15, 10, 255))
    img = Image.alpha_composite(img, kh_layer)

    # 5. CLASSIC iOS 6 GLOSS OVERLAY (Diagonal curved specular shine)
    gloss = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    g_draw = ImageDraw.Draw(gloss)
    # Huge ellipse clipping across top half
    # Ellipse centered way to top-right to create diagonal crescent
    g_mask = Image.new("L", (W, H), 0)
    g_mask_draw = ImageDraw.Draw(g_mask)
    g_mask_draw.ellipse([-300, -500, 1324, 620], fill=255)
    
    # Fade out gloss from top (120 alpha) to bottom (0 alpha)
    g_grad = vertical_gradient((W, H), (255, 255, 255), (255, 255, 255))
    g_alpha = Image.new("L", (1, H))
    g_alpha.putdata([max(0, int(115 * (1.0 - (y / 620.0)))) if y < 620 else 0 for y in range(H)])
    g_alpha = g_alpha.resize((W, H), NEAREST)
    
    # Combined gloss alpha
    final_g_mask = Image.new("L", (W, H), 0)
    for x in range(0, W, 32):
        pass # use composite
    from PIL import ImageChops
    combined_mask = ImageChops.multiply(g_mask, g_alpha)
    gloss.paste(g_grad, (0, 0), combined_mask)
    img = Image.alpha_composite(img, gloss)

    # Top highlight rim
    top_rim = ImageDraw.Draw(img)
    top_rim.line([(0, 1), (W, 1)], fill=(255, 255, 255, 100), width=2)
    top_rim.line([(0, 2), (W, 2)], fill=(255, 255, 255, 45), width=2)
    
    return img.convert("RGBA")

def main():
    print("Generating Shield & Padlock master icon (1024x1024)...")
    master = create_shield_lock_icon()
    
    icon_specs = [
        ("iTunesArtwork@2x", 1024),
        ("iTunesArtwork", 512),
        ("Icon-83.5@2x.png", 167),
        ("Icon-76@2x.png", 152),
        ("Icon-76.png", 76),
        ("Icon-72@2x.png", 144),
        ("Icon-72.png", 72),
        ("Icon-60@3x.png", 180),
        ("Icon-60@2x.png", 120),
        ("Icon@2x.png", 114),
        ("Icon.png", 57),
        ("Icon-Small-50@2x.png", 100),
        ("Icon-Small-50.png", 50),
        ("Icon-Small@2x.png", 58),
        ("Icon-Small.png", 29),
        ("LaunchLogo@2x.png", 240),
        ("LaunchLogo.png", 120),
    ]

    for name, sz in icon_specs:
        out_path = os.path.join(OUT, name)
        resized = master.resize((sz, sz), LANCZOS)
        resized.save(out_path, format="PNG")
        print(f"  -> {name} ({sz}x{sz})")

    # Generate Launch Images with the new logo
    launch_screens = [
        ("Default.png", 320, 480),
        ("Default@2x.png", 640, 960),
        ("Default-568h@2x.png", 640, 1136),
        ("Default-Portrait~ipad.png", 768, 1024),
        ("Default-Portrait@2x~ipad.png", 1536, 2048),
        ("Default-Landscape~ipad.png", 1024, 768),
        ("Default-Landscape@2x~ipad.png", 2048, 1536),
    ]

    for name, w, h in launch_screens:
        out_path = os.path.join(OUT, name)
        bg = vertical_gradient((w, h), (26, 36, 52), (12, 16, 24))
        logo_sz = min(w, h) // 3
        logo = master.resize((logo_sz, logo_sz), LANCZOS)
        # Center logo
        lx = (w - logo_sz) // 2
        ly = (h - logo_sz) // 2 - (h // 20)
        bg.paste(logo, (lx, ly), logo)
        bg.convert("RGB").save(out_path, format="PNG")
        print(f"  -> {name} ({w}x{h})")

    print("All assets successfully generated!")

if __name__ == "__main__":
    main()
