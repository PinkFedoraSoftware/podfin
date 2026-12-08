#!/usr/bin/env python3
"""Export every app icon size iOS 9 asks for from icon/podfin-icon-source.png.

Usage: python3 tools/make-icon.py [source.png]   # writes Resources/Icon-*.png
Needs Pillow. iOS 9 rounds the corners itself, so the PNGs are square and opaque.
The current source is 120 px, so sizes above that (180, 512, 1024) are upscaled;
drop in a larger source and rerun for sharper big sizes.
"""
import os, sys
from PIL import Image

SIZES = {  # file name -> pixels (iPhone/iPod touch, iOS 7-9)
    "Icon-60@2x.png": 120, "Icon-60@3x.png": 180,
    "Icon-40.png": 40, "Icon-40@2x.png": 80, "Icon-40@3x.png": 120,
    "Icon-Small.png": 29, "Icon-Small@2x.png": 58, "Icon-Small@3x.png": 87,
    "iTunesArtwork.png": 512, "iTunesArtwork@2x.png": 1024,
}

def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(root, "icon", "podfin-icon-source.png")
    im = Image.open(src).convert("RGBA")
    art = Image.new("RGB", im.size, (0, 0, 0))
    art.paste(im, mask=im.getchannel("A"))  # flatten: iOS icons must be opaque
    for name, px in SIZES.items():
        dest = os.path.join(root, "icon") if name.startswith("iTunes") else os.path.join(root, "Resources")
        os.makedirs(dest, exist_ok=True)
        art.resize((px, px), Image.LANCZOS).save(os.path.join(dest, name), optimize=True)

if __name__ == "__main__":
    main()
