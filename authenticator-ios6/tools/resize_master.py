#!/usr/bin/env python3
"""Resizes a master 1024x1024 icon into all iOS 6 icon sizes and launch screens.
"""
import os
import sys
from PIL import Image

_R = getattr(Image, "Resampling", Image)
LANCZOS, NEAREST = _R.LANCZOS, _R.NEAREST

def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))

def vertical_gradient(size, top, bottom):
    w, h = size
    col = Image.new("RGB", (1, h))
    col.putdata([lerp(top, bottom, y / max(1, h - 1)) for y in range(h)])
    return col.resize((w, h), NEAREST)

def main():
    if len(sys.argv) < 3:
        print("Usage: python3 resize_master.py <master_image.png> <output_dir>")
        sys.exit(1)
        
    master_path = sys.argv[1]
    out_dir = sys.argv[2]
    os.makedirs(out_dir, exist_ok=True)
    
    master = Image.open(master_path).convert("RGBA")
    # If not square, crop to square
    w, h = master.size
    if w != h:
        dim = min(w, h)
        left = (w - dim) // 2
        top = (h - dim) // 2
        master = master.crop((left, top, left + dim, top + dim))
    
    if master.size != (1024, 1024):
        master = master.resize((1024, 1024), LANCZOS)
        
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
        out_path = os.path.join(out_dir, name)
        resized = master.resize((sz, sz), LANCZOS)
        resized.save(out_path, format="PNG")
        print(f"Generated {name} ({sz}x{sz})")

    # Generate Launch Images with the new logo centered
    launch_screens = [
        ("Default.png", 320, 480),
        ("Default@2x.png", 640, 960),
        ("Default-568h@2x.png", 640, 1136),
        ("Default-Portrait~ipad.png", 768, 1024),
        ("Default-Portrait@2x~ipad.png", 1536, 2048),
        ("Default-Landscape~ipad.png", 1024, 768),
        ("Default-Landscape@2x~ipad.png", 2048, 1536),
    ]

    for name, lw, lh in launch_screens:
        out_path = os.path.join(out_dir, name)
        bg = vertical_gradient((lw, lh), (24, 32, 44), (10, 14, 20))
        logo_sz = min(lw, lh) // 3
        logo = master.resize((logo_sz, logo_sz), LANCZOS)
        lx = (lw - logo_sz) // 2
        ly = (lh - logo_sz) // 2 - (lh // 20)
        bg.paste(logo, (lx, ly), logo)
        bg.convert("RGB").save(out_path, format="PNG")
        print(f"Generated {name} ({lw}x{lh})")

    print("Master resize complete!")

if __name__ == "__main__":
    main()
