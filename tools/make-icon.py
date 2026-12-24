#!/usr/bin/env python3
# Uso: python3 tools/make-icon.py   (serve Pillow)
# Disegna l'icona di OmArcade, il robot con il joystick in testa, e
# riscrive tutte le sue copie:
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
BODY, INK, WHITE, ACCENT, LINE = "#DBDBD7", "#1C1C1C", "#F7F7F5", "#FF5D17", "#B4B4AF"
CLEAR = (0, 0, 0, 0)
BIG = 2048  # si disegna in grande e poi si rimpicciolisce: bordi lisci


def robot(d, scale, offset):
    """Il robot, pensato su un quadrato 512x512 (scale e offset lo spostano)."""
    p = lambda v: v * scale + offset

    def circle(x, y, r, fill):
        d.ellipse([p(x - r), p(y - r), p(x + r), p(y + r)], fill=fill)

    def box(x, y, w, h, r, fill):
        d.rounded_rectangle([p(x), p(y), p(x + w), p(y + h)], radius=r * scale, fill=fill)

    # joystick, inclinato di 12 gradi: (x, y) sono le misure da dritto
    a = math.radians(12)

    def tilt(x, y):
        dx, dy = x - 256, y - 200
        return 256 + dx * math.cos(a) - dy * math.sin(a), 200 + dx * math.sin(a) + dy * math.cos(a)

    stick = [tilt(*c) for c in ((242, 104), (270, 104), (270, 214), (242, 214))]
    d.polygon([(p(x), p(y)) for x, y in stick], fill=INK)
    circle(*tilt(256, 84), 46, ACCENT)
    circle(*tilt(242, 70), 10, WHITE)

    # testa: bordo nero, dentro bianca
    box(90, 176, 332, 260, 66, INK)
    box(106, 192, 300, 228, 50, WHITE)

    # occhi: due manopole girate di 35 gradi
    b = math.radians(35)
    for x, color in ((188, INK), (324, ACCENT)):
        circle(x, 284, 54, color)
        r0, r1 = 54 * 0.30, 54 * 0.70
        ends = [(x + r * math.sin(b), 284 - r * math.cos(b)) for r in (r0, r1)]
        d.line([(p(ex), p(ey)) for ex, ey in ends], fill=WHITE, width=round(17 * scale))
        for ex, ey in ends:
            circle(ex, ey, 8.5, WHITE)

    # bocca: un tasto
    box(192, 364, 128, 32, 16, INK)


def tile():
    """Icona completa: tessera grigia con gli angoli tondi."""
    img = Image.new("RGBA", (BIG, BIG), CLEAR)
    d = ImageDraw.Draw(img)
    k = BIG / 512
    d.rounded_rectangle([16 * k, 16 * k, 496 * k, 496 * k], radius=104 * k,
                        fill=BODY, outline=LINE, width=round(6 * k))
    robot(d, 0.94 * k, (512 - 512 * 0.94) / 2 * k)
    return img


def foreground():
    """Solo il robot. Dei 108 dp dell'icona adattiva se ne vedono i 72 centrali."""
    img = Image.new("RGBA", (BIG, BIG), CLEAR)
    robot(ImageDraw.Draw(img), BIG * 72 / 108 / 512, BIG * 18 / 108)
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
