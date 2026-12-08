#!/usr/bin/env python3
"""Draw the Podfin app icon and export every size iOS 9 asks for.

Usage: python3 tools/make-icon.py            # writes Resources/Icon-*.png
       python3 tools/make-icon.py --preview  # also writes icon-preview.png
Needs Pillow. The art is drawn at 4096 px and scaled down for clean edges.
iOS 9 rounds the corners itself, so the PNGs are square and fully opaque.
"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter

S = 4096
TOP = (255, 94, 120)     # warm pink
BOTTOM = (214, 27, 92)   # deep pink, close to the app tint #FF2D55
WHITE = (255, 255, 255)

def bezier(p0, p1, p2, p3, n=200):
    pts = []
    for i in range(n + 1):
        t = i / n; u = 1 - t
        pts.append((u**3*p0[0] + 3*u*u*t*p1[0] + 3*u*t*t*p2[0] + t**3*p3[0],
                    u**3*p0[1] + 3*u*u*t*p1[1] + 3*u*t*t*p2[1] + t**3*p3[1]))
    return pts

DX, DY = -52, 0  # nudge the whole glyph so it sits optically centred

def sc(p):  # design grid is 0..1024
    return ((p[0] + DX) * S / 1024, (p[1] + DY) * S / 1024)

def draw():
    # Vertical gradient background, the way iOS 7-9 stock icons do it.
    grad = Image.new("RGB", (1, S))
    for y in range(S):
        t = y / (S - 1)
        grad.putpixel((0, y), tuple(round(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3)))
    img = grad.resize((S, S))

    glyph = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(glyph)

    # Note head: a tilted ellipse.
    cx, cy, rx, ry, ang = 392, 700, 118, 84, math.radians(-24)
    head = [sc((cx + rx*math.cos(a)*math.cos(ang) - ry*math.sin(a)*math.sin(ang),
                cy + rx*math.cos(a)*math.sin(ang) + ry*math.sin(a)*math.cos(ang)))
            for a in [i * 2 * math.pi / 360 for i in range(360)]]
    d.polygon(head, fill=255)

    # Stem rising from the right side of the head.
    sx = 488
    d.polygon([sc(p) for p in [(sx - 34, 690), (sx - 34, 236), (sx + 22, 236), (sx + 22, 662)]], fill=255)

    # The flag is a swept-back fin: convex leading edge, concave trailing edge.
    lead = bezier((sx - 34, 236), (600, 210), (700, 300), (730, 470))
    trail = bezier((730, 470), (660, 400), (590, 380), (sx + 22, 420))
    d.polygon([sc(p) for p in lead + trail], fill=255)

    # A water line the fin rides on: a rounded stroke with two gentle crests.
    r = 19
    for i in range(1201):
        x = 548 + i * 300 / 1200
        y = 650 - 18 * math.sin((x - 548) / 300 * 2 * math.pi)
        d.ellipse([*sc((x - r, y - r)), *sc((x + r, y + r))], fill=255)

    # Soft drop shadow under the glyph, like the stock Music icon's depth.
    shadow = glyph.filter(ImageFilter.GaussianBlur(S / 160)).point(lambda v: int(v * 0.22))
    off = Image.new("L", (S, S), 0); off.paste(shadow, (0, S // 128))
    img = Image.composite(Image.new("RGB", (S, S), (120, 0, 40)), img, off)
    img = Image.composite(Image.new("RGB", (S, S), WHITE), img, glyph)
    return img

SIZES = {  # file name -> pixels (iPhone/iPod touch, iOS 7-9)
    "Icon-60@2x.png": 120, "Icon-60@3x.png": 180,
    "Icon-40.png": 40, "Icon-40@2x.png": 80, "Icon-40@3x.png": 120,
    "Icon-Small.png": 29, "Icon-Small@2x.png": 58, "Icon-Small@3x.png": 87,
    "iTunesArtwork.png": 512, "iTunesArtwork@2x.png": 1024,
}

def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    art = draw()
    out = os.path.join(root, "Resources")
    for name, px in SIZES.items():
        dest = os.path.join(root, "icon") if name.startswith("iTunes") else out
        os.makedirs(dest, exist_ok=True)
        art.resize((px, px), Image.LANCZOS).save(os.path.join(dest, name), optimize=True)
    if "--preview" in sys.argv:
        art.resize((1024, 1024), Image.LANCZOS).save(os.path.join(root, "icon-preview.png"))

if __name__ == "__main__":
    main()
