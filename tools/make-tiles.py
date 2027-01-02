#!/usr/bin/env python3
"""Le anteprime del launcher: game/assets/tiles/<tema>/<id>.jpg

Apre ogni gioco nei quattro temi, fa uno scatto e ne ritaglia il quadrato
più bello. Servono love, xvfb-run e Pillow (pip install pillow).

    tools/make-tiles.py              # tutti i giochi
    tools/make-tiles.py snake pong   # solo questi
    tools/make-tiles.py --shots DIR  # tiene gli scatti interi in DIR e riusa quelli che trova

Per un gioco nuovo aggiungi una riga in CROP: x, y e lato del ritaglio,
misurati su uno scatto rimpicciolito a 320x180. Senza riga si prende il
quadrato al centro del display.
"""
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game" / "assets" / "tiles"
THEMES = ("light", "dark", "paper", "table")
SIDE = 320          # lato dell'anteprima, in pixel
CENTER = (106, 35, 108)

# Chi viene meglio con il computer che gioca (--demo), e dopo quanti frame.
# Gli altri usano la partita già pronta di --screen play.
DEMO = {"flap": 300, "haunt": 300, "hearts": 420, "blackjack": 420, "mines": 420, "breakout": 600}

CROP = {
    "pinball": (108, 50, 106),
    "trails": (130, 33, 114),
    "burrow": (108, 28, 126),
    "fuse": (72, 25, 130),
    "crawler": (90, 25, 130),
    "skyhop": (109, 26, 102),
    "touchdown": (135, 33, 114),
    "skyguard": (72, 34, 113),
    "spider": (50, 20, 105),
    "pyramid": (88, 22, 134),
    "tripeaks": (98, 28, 124),
    "videopoker": (95, 22, 136),
    "crazyeights": (105, 56, 104),
    "ginrummy": (105, 55, 106),
    "spades": (95, 25, 134),
    "pegs": (97, 27, 126),
    "hanoi": (74, 44, 98),
    "kakuro": (96, 25, 128),
    "hangman": (105, 28, 112),
    "pipes": (95, 25, 129),
    "links": (94, 25, 130),
    "triplet": (99, 29, 122),
    "nonogram": (112, 42, 110),
    "go": (60, 21, 138),
    "domino": (72, 62, 100),
    "yacht": (37, 18, 135),
    "mancala": (20, 36, 110),
    "dots": (58, 20, 140),
    "gomoku": (88, 50, 84),
    "backgammon": (15, 21, 136),
    "chess": (96, 23, 128),
    "gambit": (0, 30, 150),
    "leap": (93, 25, 129),
    "burst": (111, 55, 98),
    "holdem": (100, 20, 140),
    "delve": (186, 66, 66),
    "swarm": (100, 38, 102),
    "drift": (130, 33, 110),
    "haunt": (102, 34, 116),
    "sudoku": (97, 27, 126),
    "memory": (114, 43, 92),
    "battleship": (105, 34, 119),
    "pong": (10, 30, 112),
    "tris": (108, 40, 104),
    "mines": (96, 26, 128),
    "2048": (103, 33, 114),
    "snake": (80, 36, 108),
    "quatris": (120, 80, 80),
    "checkers": (106, 37, 107),
    "connect4": (106, 35, 108),
    "simon": (103, 33, 114),
    "reversi": (106, 35, 108),
    "breakout": (106, 32, 108),
    "solitaire": (110, 20, 112),
    "flap": (106, 33, 108),
    "codebreaker": (112, 35, 100),
    "chesspuzzles": (106, 34, 108),
    "words": (125, 31, 73),
    "invaders": (106, 37, 108),
    "crates": (96, 26, 128),
    "lights": (97, 27, 126),
    "slide": (97, 27, 126),
    "freecell": (95, 20, 135),
    "blackjack": (120, 25, 106),
    "hearts": (105, 22, 136),
    "mill": (102, 32, 118),
}


def shoot(theme, game, path):
    """Uno scatto 1600x900, con una cartella dei salvataggi tutta sua."""
    mode = ["--demo"] if game in DEMO else ["--screen", "play"]
    with tempfile.TemporaryDirectory() as home:
        save = Path(home) / "love" / "omarcade"
        save.mkdir(parents=True)
        (save / "arcade-graphics.txt").write_text(f"theme {theme.upper()}\n")
        subprocess.run(
            ["xvfb-run", "-a", "-s", "-screen 0 1700x1000x24", "love", str(ROOT / "game"),
             "--frames", str(DEMO.get(game, 90)), "--size", "1600x900",
             "--open", game, *mode, "--shot", "tile.png"],
            env={**os.environ, "XDG_DATA_HOME": home, "SDL_AUDIODRIVER": "dummy"},
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=90, check=True)
        path.write_bytes((save / "tile.png").read_bytes())


def tile(theme, game, shots):
    shot = shots / f"{theme}-{game}.png"
    if not shot.exists():
        shoot(theme, game, shot)
    x, y, side = (5 * n for n in CROP.get(game, CENTER))      # 1600 / 320 = 5
    out = OUT / theme / f"{game}.jpg"
    out.parent.mkdir(parents=True, exist_ok=True)
    square = Image.open(shot).convert("RGB").crop((x, y, x + side, y + side))
    square.resize((SIDE, SIDE), Image.LANCZOS).save(out, quality=84)


def main():
    args = sys.argv[1:]
    keep = None
    if "--shots" in args:
        i = args.index("--shots")
        keep = Path(args[i + 1])
        keep.mkdir(parents=True, exist_ok=True)
        del args[i:i + 2]
    every = re.findall(r'^ *require\("games\.(\w+)"\)', (ROOT / "game/main.lua").read_text(), re.M)
    unknown = set(args) - set(every)
    if unknown:
        sys.exit("giochi sconosciuti: " + ", ".join(sorted(unknown)))
    jobs = [(t, g) for t in THEMES for g in (args or every)]
    with tempfile.TemporaryDirectory() as tmp, ThreadPoolExecutor(os.cpu_count()) as pool:
        list(pool.map(lambda j: tile(*j, keep or Path(tmp)), jobs))
    print(f"{len(jobs)} anteprime in {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
