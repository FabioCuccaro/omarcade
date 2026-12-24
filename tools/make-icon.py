#!/usr/bin/env python3
# Uso: python3 tools/make-icon.py   (serve Pillow)
# Disegna l'icona di OmArcade, un joystick, e riscrive tutte le sue copie:
#   game/assets/icon/omarcade.png      finestra e menu di Linux (512x512)
#   tools/omarcade.ico                 omarcade.exe
#   android/res/drawable-*/love.png    Android vecchi (fino al 7)
#   android/res/drawable-*/love_foreground.png   icona adattiva (Android 8+)
# Il colore dietro l'icona adattiva è in android/res/values/omarcade.xml:
# deve restare uguale a BODY.
import math
import os
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BODY, INK, DARK = "#DBDBD7", "#1C1C1C", "#545452"
WHITE, ACCENT, LINE = "#F7F7F5", "#FF5D17", "#B4B4AF"
CLEAR = (0, 0, 0, 0)
BIG = 2048  # si disegna in grande e poi si rimpicciolisce: bordi lisci


def joystick(d, scale, offset):
    """Il joystick, pensato su un quadrato 512x512 (scale e offset lo spostano)."""
    p = lambda v: v * scale + offset

    def circle(x, y, r, fill):
        d.ellipse([p(x - r), p(y - r), p(x + r), p(y + r)], fill=fill)

    def box(x, y, w, h, r, fill):
        d.rounded_rectangle([p(x), p(y), p(x + w), p(y + h)], radius=r * scale, fill=fill)

    # leva inclinata di 12 gradi: (x, y) sono le misure da dritta
    a = math.radians(12)

    def tilt(x, y):
        dx, dy = x - 256, y - 256
        return 256 + dx * math.cos(a) - dy * math.sin(a), 256 + dx * math.sin(a) + dy * math.cos(a)

    stick = [tilt(*c) for c in ((234, 190), (278, 190), (278, 380), (234, 380))]
    d.polygon([(p(x), p(y)) for x, y in stick], fill=INK)
    circle(*tilt(256, 142), 92, ACCENT)
    circle(*tilt(226, 112), 21, WHITE)

    # snodo (mezza ellisse), base e tasto
    d.pieslice([p(166), p(320), p(314), p(416)], 180, 360, fill=DARK)
    box(96, 344, 320, 84, 24, INK)
    box(322, 372, 60, 28, 14, ACCENT)


def tile():
    """Icona completa: tessera grigia con gli angoli tondi."""
    img = Image.new("RGBA", (BIG, BIG), CLEAR)
    d = ImageDraw.Draw(img)
    k = BIG / 512
    d.rounded_rectangle([16 * k, 16 * k, 496 * k, 496 * k], radius=104 * k,
                        fill=BODY, outline=LINE, width=round(6 * k))
    joystick(d, 0.94 * k, (512 - 512 * 0.94) / 2 * k)
    return img


def foreground():
    """Solo il joystick. Dei 108 dp dell'icona adattiva se ne vedono i 72 centrali."""
    img = Image.new("RGBA", (BIG, BIG), CLEAR)
    joystick(ImageDraw.Draw(img), BIG * 72 / 108 / 512, BIG * 18 / 108)
    return img


def save(img, size, *path):
    img.resize((size, size), Image.LANCZOS).save(os.path.join(ROOT, *path))


full, front = tile(), foreground()
save(full, 512, "game", "assets", "icon", "omarcade.png")
full.resize((256, 256), Image.LANCZOS).save(
    os.path.join(ROOT, "tools", "omarcade.ico"),
    sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])
for name, density in (("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)):
    folder = "drawable-" + name
    save(full, int(48 * density), "android", "res", folder, "love.png")
    save(front, int(108 * density), "android", "res", folder, "love_foreground.png")
