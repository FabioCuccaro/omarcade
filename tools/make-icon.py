#!/usr/bin/env python3
# Uso: python3 tools/make-icon.py game/assets/icon/omarcade.png  (serve Pillow)
# Disegna l'icona di OmArcade (512x512) nello stile della piattaforma,
# e accanto a questo script tools/omarcade.ico per omarcade.exe.
import sys
from PIL import Image, ImageDraw
S = 4  # supersampling
N = 512 * S
img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
body, ink, white, accent, line = (0xDB,0xDB,0xD7), (0x1C,0x1C,0x1C), (0xF7,0xF7,0xF5), (0xFF,0x5D,0x17), (0xB4,0xB4,0xAF)
p = lambda v: int(v * S)
# corpo
d.rounded_rectangle([p(24), p(24), p(488), p(488)], radius=p(72), fill=body, outline=line, width=p(6))
# display a punti
dx0, dy0, dx1, dy1 = 72, 72, 440, 312
d.rounded_rectangle([p(dx0), p(dy0), p(dx1), p(dy1)], radius=p(18), fill=white)
# "A" a matrice 5x7 al centro del display, puntini grigi intorno
A = ["01110","10001","10001","11111","10001","10001","10001"]
cols, rows, step = 15, 9, 24
ox = (dx0 + dx1) / 2 - (cols - 1) * step / 2
oy = (dy0 + dy1) / 2 - (rows - 1) * step / 2
for r in range(rows):
    for c in range(cols):
        x, y = ox + c * step, oy + r * step
        on = 1 <= r <= 7 and 5 <= c <= 9 and A[r - 1][c - 5] == "1"
        rad = 8 if on else 3
        d.ellipse([p(x - rad), p(y - rad), p(x + rad), p(y + rad)], fill=accent if on else line)
# manopole: una nera, una arancione + tasto
for cx, col in ((150, ink), (256, accent)):
    d.ellipse([p(cx - 50), p(392 - 50), p(cx + 50), p(392 + 50)], fill=col)
    d.line([p(cx), p(392), p(cx), p(392 - 40)], fill=white, width=p(10))
d.rounded_rectangle([p(326), p(356), p(440), p(428)], radius=p(14), fill=ink)
img = img.resize((512, 512), Image.LANCZOS)
img.save(sys.argv[1])
# La stessa icona per l'exe di Windows (tools/build.sh win la mette con rcedit)
import os
ico = os.path.join(os.path.dirname(os.path.abspath(__file__)), "omarcade.ico")
img.save(ico, sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
