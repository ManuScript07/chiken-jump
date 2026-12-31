"""Renders everything that is collected or counted into assets/tokens.

    blender -b --factory-startup -P tools/art/tokens.py -- [draft] [names]

A turning token is a sheet of eight columns that starts at the front. Coins
look the same from behind, so their sheet holds half a turn and repeats.
Every sheet has a second copy of half the size below the first one, so that
small tokens stay sharp.
"""
import math
import os
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from studio import INK, Studio, outline, save, with_half  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
CELL_UNITS = 40
CELL_PIXELS = 128
COLUMNS = 8
GOLD, GOLD_DARK, GOLD_LIGHT = "#ffb822", "#ee9413", "#ffd95e"
# Gold has the dark rim of the star. Signs stand beside outlined letters.
RIM, RIM_LINE = "#96560f", 0.55
LINE = 1.15


def ring(radius, steps=40):
    return [(math.cos(math.tau * i / steps) * radius, math.sin(math.tau * i / steps) * radius) for i in range(steps)]


def coin(s, turn):
    """A thick disc with a raised rim and the cube of the game on both sides."""
    with s.at(yaw=turn):
        s.prism(ring(15.4), 2.9, 5.8, GOLD, bevel=1.2, metal=0.12, gloss=0.24)
        for side in (1, -1):
            with s.at(yaw=0 if side > 0 else 180):
                # A sunken face makes the rim visible.
                s.prism(ring(11.9), 3.05, 0.5, GOLD_DARK, bevel=0.1, metal=0.1, gloss=0.4)
                s.prism([(-6.2, -6.2), (6.2, -6.2), (6.2, 6.2), (-6.2, 6.2)], 4.3, 1.6, GOLD_LIGHT, bevel=1.0, metal=0.1, gloss=0.22)
                s.prism([(0.7, -4.4), (4.2, -4.4), (4.2, -0.9), (0.7, -0.9)], 4.5, 0.5, "#c8690c", bevel=0.15)


def egg_profile(radius, height, steps=28):
    points = []
    for i in range(steps + 1):
        a = math.pi * i / steps
        y = -math.cos(a)
        # A real egg is wider in its lower half.
        points.append((max(0.02, radius * math.sin(a) * (1.0 - 0.13 * y)), y * height))
    return points


def egg(s, turn):
    """The golden egg from the fairy tale, with a belt of raised diamonds."""
    with s.at(0, -0.4, 0, turn=0, yaw=turn):
        s.lathe(egg_profile(12.6, 16.0), GOLD, metal=0.12, gloss=0.2, coat=0.7)
        for i in range(6):
            a = math.tau * i / 6 + math.pi / 6
            for y, size in ((-2.2, 1.0), (6.6, 0.55)):
                shift = math.pi / 6 if y > 0 else 0.0
                r = 12.6 * math.sin(math.acos(max(-1, min(1, -y / 16.0)))) * (1.0 - 0.13 * y / 16.0) - 0.45
                with s.at(math.sin(a + shift) * r, y, math.cos(a + shift) * r, yaw=math.degrees(a + shift)):
                    with s.at(turn=45, size=size):
                        s.box(0, 0, 0, 5.6, 5.6, 1.7, "#fff3c4", bevel=0.7, gloss=0.25)


def bulb(s, lit):
    """A light bulb of the workshop. The lamp is clear when it is off."""
    glass = "#ffe27a" if lit else "#8d86c9"
    with s.at(0, 1.6, 0):
        profile = [(0.02, 13.6), (5.0, 12.9), (8.6, 10.4), (10.4, 6.6), (10.3, 2.4), (8.3, -1.8), (6.0, -5.0), (5.0, -7.4), (4.8, -8.0)]
        s.lathe(list(reversed(profile)), glass, glow=0.85 if lit else 0.0, gloss=0.12, coat=1.0)
        s.lathe([(5.2, -8.8), (5.9, -8.3), (5.9, -7.2), (5.2, -6.8)], GOLD, metal=0.3, gloss=0.25)
        for i in range(3):
            y = -9.4 - 2.0 * i
            s.lathe([(4.2, y - 1.0), (5.2, y - 0.55), (5.2, y + 0.45), (4.2, y + 0.9)], GOLD_DARK if i % 2 else GOLD, metal=0.3, gloss=0.25)
        s.lathe([(1.4, -16.6), (3.6, -15.2), (3.8, -14.4)], "#4a3b86", gloss=0.4)
        # A spiral that glows white, or sleeps.
        wire = [(-2.8, -5.0, 9.4), (-3.2, 1.0, 9.9), (-1.6, 5.4, 9.2), (0, 2.2, 10.4), (1.6, 5.4, 9.2), (3.2, 1.0, 9.9), (2.8, -5.0, 9.4)]
        s.tube(wire, 0.75, "#fffdf0" if lit else "#c9c4f0", glow=1.6 if lit else 0.0)
        if lit:
            s.ball(-5.0, 8.0, 6.4, 1.9, 2.6, 1.1, "#ffffff", glow=0.8, turn=35)
        else:
            s.ball(-5.0, 8.0, 6.4, 1.7, 2.8, 1.1, "#efeaff", turn=35)


def star(s):
    """The star of the game, for signs that stand beside other tokens."""
    points = [(math.sin(math.tau * i / 10) * r, math.cos(math.tau * i / 10) * r) for i in range(10) for r in [15.6 if i % 2 == 0 else 7.2]]
    with s.at(0, -1.0, 0):
        front = [(x * 0.84, y * 0.84, 3.0) for x, y in points]
        rim = [(x, y, 0.6) for x, y in points]
        back = [(x, y, -3.6) for x, y in points]
        solid = [(0, 0, 5.4)] + front + rim + back + [(0, 0, -3.6)]
        faces = []
        for i in range(10):
            n = (i + 1) % 10
            faces += [(0, 1 + i, 1 + n), (1 + i, 11 + i, 11 + n, 1 + n), (11 + i, 21 + i, 21 + n, 11 + n), (31, 21 + n, 21 + i)]
        s.solid(solid, faces, GOLD, bevel=0.35, round_steps=2, smooth=False, metal=0.26, gloss=0.26)


def cup(s):
    s.lathe([(3.4, -3.2), (7.2, -0.6), (9.6, 4.0), (10.6, 10.0), (10.9, 13.4), (9.6, 13.4), (9.0, 11.0)], GOLD, metal=0.24, gloss=0.24)
    s.lathe([(10.4, 12.0), (11.8, 12.6), (11.8, 14.0), (10.4, 14.6)], GOLD_LIGHT, metal=0.2, gloss=0.24)
    s.lathe([(2.4, -8.6), (2.0, -5.6), (3.8, -2.8)], GOLD_DARK, metal=0.2, gloss=0.3)
    s.box(0, -9.4, 0, 12.0, 3.2, 10.0, GOLD, bevel=1.2, metal=0.2, gloss=0.26)
    s.box(0, -13.2, 0, 16.4, 4.8, 12.0, "#7a4fd0", bevel=1.4)
    for side in (-1, 1):
        s.tube([(side * 9.6, 10.6, 0), (side * 15.4, 11.2, 0), (side * 16.0, 5.0, 0), (side * 12.4, 1.0, 0), (side * 7.0, 0.4, 0)], 1.5, GOLD_LIGHT, metal=0.2, gloss=0.26)
    s.ball(-5.0, 5.4, 7.6, 1.5, 4.0, 1.2, "#fff4c4", turn=-10)


def ghost(s):
    skin = "#efe8ff"
    s.lathe([(12.0, -9.0), (12.0, 2.0), (11.0, 7.6), (7.8, 12.4), (3.6, 14.6), (0.02, 15.2)], skin, gloss=0.35)
    for i in range(8):
        a = math.tau * i / 8 + math.pi / 8
        s.ball(math.sin(a) * 8.4, -9.4, math.cos(a) * 8.4, 4.2, 5.2, 4.2, skin, gloss=0.35)
    for x in (-1.6, 6.8):
        z = math.sqrt(11.8 ** 2 - x * x) - 0.6
        s.ball(x, 3.4, z, 2.5, 3.6, 1.5, "#2a2050", gloss=0.12, coat=1.0)
        s.ball(x + 0.9, 4.9, z + 1.35, 0.95, 1.05, 0.5, "#ffffff", glow=1.0)
    s.ball(2.8, -2.6, 11.2, 1.9, 2.3, 1.0, "#6a4fb0")
    for side in (-1, 1):
        s.ball(side * 12.6, -0.6, 3.6, 3.2, 4.4, 3.2, skin, turn=side * -28, gloss=0.35)


def flag(s):
    s.lathe([(5.4, -15.6), (5.4, -13.8), (2.4, -12.6)], "#6b52b8", gloss=0.4)
    with s.at(-7.6, 0, 0):
        s.lathe([(1.35, -14.6), (1.35, 14.6)], "#fff3dc", gloss=0.35)
        s.ball(0, 15.2, 0, 2.4, 2.4, 2.4, GOLD, metal=0.2)
        rows, columns = 4, 5
        for column in range(columns):
            for row in range(rows):
                wave = 1.8 * math.sin(column * 1.25)
                s.box(3.1 + column * 4.0, 12.0 - row * 4.0 + 0.4 * math.sin(column * 1.1), wave, 4.2, 4.2, 2.2, "#3ddc97" if (row + column) % 2 == 0 else "#f6fff9", bevel=0.35)


def jump(s):
    """The cube of the game on a pressed spring."""
    with s.at(1.0, 6.4, 0, turn=-13):
        s.box(0, 0, 0, 16.4, 16.4, 14.6, "#3fd79a", bevel=2.4)
        s.box(0, 0, 0.8, 11.6, 11.6, 14.6, "#74efbd", bevel=1.4)
        s.box(2.7, -2.7, 1.5, 4.4, 4.4, 14.6, "#23986a", bevel=0.6)
    coil = [(8.4 * math.cos(i * 0.72), -14.2 + i * 0.44, 6.4 * math.sin(i * 0.72)) for i in range(25)]
    s.tube(coil, 1.35, "#e6ddff", metal=0.25, gloss=0.25)
    s.box(0, -15.6, 0, 22.0, 2.8, 15.0, "#7a5fd0", bevel=1.1)


def clock(s):
    s.prism(ring(14.4), 3.4, 7.4, "#37a8ff", bevel=1.7)
    s.prism(ring(11.2), 4.0, 1.4, "#fffaf0", bevel=0.4)
    for i in range(12):
        a = math.tau * i / 12
        with s.at(math.sin(a) * 9.2, math.cos(a) * 9.2, 4.1, turn=math.degrees(a)):
            s.box(0, 0, 0, 1.0 if i % 3 else 1.5, 1.6 if i % 3 else 2.6, 0.7, "#7f77b8" if i % 3 else INK, bevel=0.2)
    for angle, length, width in ((-52, 6.2, 2.2), (38, 8.6, 1.7)):
        with s.at(0, 0, 4.8, turn=angle):
            s.box(0, length * 0.5 - 0.6, 0, width, length, 1.0, INK, bevel=0.45)
    s.ball(0, 0, 5.4, 1.8, 1.8, 1.0, "#ff5a5f")
    for side in (-1, 1):
        with s.at(side * 8.8, 13.2, 0, turn=side * 34):
            s.ball(0, 0.6, 0, 4.4, 3.0, 3.6, GOLD, metal=0.2)
        with s.at(side * 7.8, -14.0, 0, turn=side * -30):
            s.box(0, 0, 0, 2.6, 4.4, 3.2, "#2a72c8", bevel=0.9)


def nest(s, front):
    """A bowl of straw in two layers, so that eggs lie between them."""
    dice = random.Random(5 if front else 11)
    tones = ("#f6c955", "#e0a336", "#ffdf88", "#c98a2c")
    straws = []
    for _ in range(105 if front else 44):
        t = dice.uniform(-1.0, 1.0)
        bowl = math.sqrt(1.0 - t * t)
        sink = dice.uniform(0.0, 1.0) if front else dice.uniform(-0.12, 0.3)
        straws.append((sink, t, bowl))
    # The upper straws of the front lie over the lower ones.
    for sink, t, bowl in sorted(straws, reverse=True):
        x = t * 31.0
        y = 3.6 * t * t - 15.5 * bowl * sink - (1.5 if front else -4.0)
        lean = 0.5 * t * (1.0 - 0.3 * sink) + dice.uniform(-0.22, 0.22)
        length = dice.uniform(11.0, 20.0) * (1.0 - 0.35 * sink)
        dx, dy = math.cos(lean) * length * 0.5, math.sin(lean) * length * 0.5
        z = (8.0 * bowl * (1.0 - 0.45 * sink) if front else -8.0 * bowl) + dice.uniform(-1.2, 1.2)
        s.tube([(x - dx, y - dy, z - 1.0), (x, y - 0.6, z), (x + dx, y + dy, z - 1.0)], dice.uniform(1.2, 1.9), dice.choice(tones), tip=0.7)


# Name: model, frames, the turn between two frames in degrees.
TURNING = {"coin": (coin, 24, 7.5), "egg": (egg, 16, 3.75)}
SIGNS = {"star": star, "cup": cup, "ghost": ghost, "flag": flag, "jump": jump, "clock": clock}


def main():
    words = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    draft = "draft" in words
    words = [word for word in words if word != "draft"]
    out = Path(os.environ.get("TOKENS_OUT", ROOT / "assets" / "tokens"))
    out.mkdir(parents=True, exist_ok=True)

    def sheet(name, columns, rows, fill, units=CELL_UNITS, pixels=CELL_PIXELS, line=RIM_LINE, color=RIM):
        if words and name not in words:
            return
        s = Studio(samples=16 if draft else 64)
        for i in range(columns * rows):
            with s.at(i % columns * units, -(i // columns) * units):
                fill(s, i)
        path = out / f"{name}.png"
        image = s.render(path, columns, rows, units, pixels // (2 if draft else 1))
        save(path, with_half(outline(image, line * image.shape[1] / columns / units, color)))
        print("TOKEN", name, image.shape, flush=True)

    def sign(s, i):
        with s.at(yaw=-14, pitch=8):
            list(SIGNS.values())[i](s)

    for name, (model, frames, step) in TURNING.items():
        sheet(name, COLUMNS, frames // COLUMNS, lambda s, i: model(s, i * step))
    sheet("bulb", 2, 1, lambda s, i: bulb(s, i == 1))
    sheet("signs", len(SIGNS), 1, sign, line=LINE, color=INK)
    sheet("nest", 1, 2, lambda s, i: nest(s, i == 1), units=88, pixels=CELL_PIXELS * 2)


if __name__ == "__main__":
    main()
