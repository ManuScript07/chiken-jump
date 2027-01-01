"""Renders the sheets of the characters into assets/looks.

    blender -b --factory-startup -P tools/art/looks.py -- [names]
    blender -b --factory-startup -P tools/art/looks.py -- portraits [names]

A sheet has five columns, from ears pressed down by a rise to ears thrown up by
a fall, and three rows: calm, blinking, thrilled. The body is the block of 30
units that the player steers. Everything beyond it is decoration.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from studio import INK, Studio, mix, outline, save  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
CELL_UNITS = 56
CELL_PIXELS = 240
PORTRAIT_PIXELS = 416
FLOPS = (-2, -1, 0, 1, 2)
MOODS = ("calm", "blink", "thrill")
LINE = 1.5
FONT = ROOT / "assets" / "fonts" / "Nunito.ttf"
FRONT = 13.0  # The front face of the body.


def body(s, color, belly=None):
    s.box(0, 0, 0, 30, 30, 26, color, bevel=6.0, round_steps=8)
    if belly:
        s.ball(1.5, -8.5, 6.0, 10.5, 8.0, 8.6, belly)


def bead_eyes(s, mood, x=1.0, gap=9.2, y=2.6, size=1.0):
    """Shiny beads that look to the right."""
    for i in range(2):
        cx = x + gap * i
        if mood == "blink":
            s.tube([(cx - 2.3 * size, y + 0.3, FRONT + 0.4), (cx, y - 1.5 * size, FRONT + 0.7), (cx + 2.3 * size, y + 0.3, FRONT + 0.4)], 0.62, INK)
            continue
        grow = size * (1.22 if mood == "thrill" else 1.0)
        s.ball(cx, y, FRONT - 0.4, 2.75 * grow, 3.35 * grow, 1.7, "#1d1638", gloss=0.12, coat=1.0)
        s.ball(cx + 0.95 * grow, y + 1.35 * grow, FRONT + 1.15, 1.0 * grow, 1.1 * grow, 0.5, "#ffffff", glow=1.0)


def cheeks(s, color, x=1.0, gap=9.2, y=-2.6):
    for i in range(2):
        s.ball(x + gap * i + (2.6 if i else -2.6), y, FRONT - 0.5, 2.0, 1.25, 0.75, color)


def beak(s, mood, color, x=12.6, y=-1.4, size=1.0):
    """Two halves on the right edge. The lower one opens in the air."""
    open_by = 17.0 if mood == "thrill" else 3.0
    dark = mix(color, "#7a2413", 0.28)
    with s.at(x, y, 7.5, turn=6, size=size):
        s.solid([(0, -0.2, 5), (0, 4.4, 3.8), (0, 4.4, -3.8), (0, -0.2, -5), (10.2, -0.4, 0)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 1, 2, 3)], color, bevel=1.1)
    with s.at(x, y - 0.4, 7.5, turn=-open_by, size=size):
        s.solid([(0, 0, 4.2), (0, -3.2, 3.0), (0, -3.2, -3.0), (0, 0, -4.2), (7.0, -0.4, 0)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 1, 2, 3)], dark, bevel=0.9)


def feet(s, color, x=(-6.0, 6.5)):
    for cx in x:
        s.box(cx, -13.6, FRONT - 1.0, 7.4, 2.8, 7.0, color, bevel=1.2)


def feather(s, x, y, z, length, width, color, turn, thick=2.2):
    """A rounded blade that grows upwards from its root."""
    with s.at(x, y, z, turn=turn):
        s.ball(0, length * 0.5, 0, width * 0.5, length * 0.5, thick * 0.5, color)


def chick(s, flop, mood):
    body(s, "#ffcf33", "#ffe88a")
    bead_eyes(s, mood)
    cheeks(s, "#ff9f5a")
    beak(s, mood, "#ff8a24", size=0.92)
    for lean, length in ((34, 6.5), (4, 8.6), (-28, 6.5)):
        feather(s, -1.0, 13.2, 1.0, length, 3.7, "#ffdb57", lean * (1.0 - 0.14 * flop) + 11 * flop, thick=3.2)
    with s.at(-9.5, 0.5, FRONT - 1.0, turn=-14 + 34 * flop if flop > 0 else -14 + 10 * flop):
        s.ball(-3.6, -2.6, 0.8, 7.0, 4.5, 2.4, "#f7b51f", turn=16)
    feather(s, -13.4, -4.0, 0.0, 7.0, 5.2, "#f7b51f", 78 + 12 * flop, thick=5.0)
    feet(s, "#ff8a24")


def rooster(s, flop, mood):
    # Tail feathers fan out behind the block and rise when it falls.
    for color, turn, length in (("#1f9e8f", 36, 11.5), ("#2f63d8", 60, 12.5), ("#7a3fd0", 84, 11.5), ("#e23b4e", 106, 9.5)):
        feather(s, -8.5, -1.0, -3.0, length + 4.0, 6.6, color, turn - 6 * flop, thick=4.4)
    body(s, "#fff3e0")
    s.box(1.5, -10.5, 0.7, 25.0, 8.0, 25.6, "#f3c98b", bevel=3.4)
    bead_eyes(s, mood, y=2.2)
    if mood != "blink":
        for cx, lean in ((0.4, -15), (10.8, 15)):
            with s.at(cx, 6.5, FRONT + 0.6, turn=lean):
                s.box(0, 0, 0, 6.6, 1.7, 1.8, "#8a3a2a", bevel=0.7)
    for i, (x, size) in enumerate(((-6.5, 4.2), (0.3, 5.5), (7.0, 4.4))):
        with s.at(x, 13.0, 0.0, turn=-10 * flop + (i - 1) * 9):
            s.ball(0, size * 0.75, 0, 3.9, size, 3.4, "#ea2f3f")
    s.box(0.3, 14.4, 0.0, 18.0, 3.6, 6.2, "#ea2f3f", bevel=1.6)
    beak(s, mood, "#ffb01f", size=1.05)
    with s.at(11.8, -4.8, 9.0, turn=6 * flop):
        s.ball(0, -3.0, 0, 2.5, 3.9, 2.2, "#d3222f")
    with s.at(-8.5, 0.5, FRONT - 1.0, turn=-10 + 30 * max(flop, 0) + 9 * min(flop, 0)):
        for shift, color in ((-3.0, "#e79a45"), (0.0, "#f2b768"), (3.0, "#fbd596")):
            s.ball(-3.8 + shift * 0.35, -2.4 - shift * 0.75, 0.6 + shift * 0.32, 7.2, 2.6, 2.0, color, turn=20)
    feet(s, "#ffb01f")


def cat(s, flop, mood):
    coat, stripe = "#ff9838", "#d8601a"
    sway = 14 * flop
    s.tube([(-12, -9, -4), (-18, -9 + flop, -4), (-20.5 - flop * 0.5, -3 + 2 * flop, -4), (-17.5 - flop, 3.5 + 2.4 * flop, -4)], 2.5, coat, tip=0.9)
    s.ball(-17.5 - flop, 3.5 + 2.4 * flop, -4, 2.7, 3.0, 2.7, "#fff4e4")
    body(s, coat, "#ffe3bd")
    for x, h in ((-9.5, 6.0), (-4.8, 8.0), (-0.2, 5.6)):
        s.box(x, 15.0 - h * 0.42, 2.0, 2.5, h, 23.6, stripe, bevel=1.1)
    for y, w in ((1.5, 5.4), (-3.6, 4.4)):
        s.box(-14.4 + w * 0.36, y, 3.0, w, 2.3, 20.8, stripe, bevel=1.0)
    for x, side in ((-6.4, 1), (8.4, -1)):
        with s.at(x, 12.0, 3.0, turn=side * (12 - 8 * flop)):
            s.prism([(-5.2, 0), (5.2, 0), (0.7, 11.0), (-0.7, 11.0)], 2.2, 4.4, coat, bevel=1.5)
            s.prism([(-2.7, 1.8), (2.7, 1.8), (0.2, 7.6), (-0.2, 7.6)], 2.8, 1.6, "#ffb3bd", bevel=0.6)
    bead_eyes(s, mood, x=0.6, gap=10.2, y=2.4)
    for x in (3.6, 8.0):
        s.ball(x, -4.0, FRONT + 0.2, 3.3, 2.7, 1.9, "#fff4e4")
    s.ball(5.8, -2.1, FRONT + 2.0, 1.7, 1.15, 0.9, "#ff6f8a")
    if mood == "thrill":
        s.ball(5.8, -6.7, FRONT + 0.6, 1.8, 2.0, 0.9, "#a62a3c")
    for side, x, length in ((-1, 0.6, 6.0), (1, 10.6, 3.0)):
        for rise in (-0.9, 1.1):
            s.tube([(x, -3.9 + rise * 0.6, FRONT + 1.3), (x + side * length, -3.7 + rise * 1.8 - 0.4 * flop, FRONT + 0.6)], 0.34, "#7a3a12")
    feet(s, "#fff4e4")


def penguin(s, flop, mood):
    coat = "#3a4cb4"
    for i, turn in enumerate((74, 104)):
        with s.at(-12.0, -5.4, 3.0 - i * 2.0, turn=turn - 19 * flop):
            s.box(0, 6.0, 0, 5.6, 13.0 - 2.4 * i, 2.6, "#e8364b" if i == 0 else "#c42238", bevel=1.2, taper=(1.28, 1.0))
    body(s, coat)
    s.box(3.4, 1.9, FRONT - 1.2, 20.6, 15.8, 4.2, "#fff8ee", bevel=5.4)
    s.box(2.6, -11.0, FRONT - 1.4, 17.4, 7.6, 4.2, "#fff8ee", bevel=3.2)
    bead_eyes(s, mood, x=-0.6, gap=9.6, y=3.4)
    cheeks(s, "#ffb2a6", x=-0.6, gap=9.6, y=-1.6)
    beak(s, mood, "#ffa01f", x=12.4, y=0.2, size=0.95)
    s.box(0, -5.6, 0, 32.4, 5.0, 28.6, "#e8364b", bevel=2.3)
    s.box(-7.5, -5.7, FRONT + 1.0, 6.8, 6.6, 3.2, "#c42238", bevel=1.6)
    with s.at(-10.6, 2.4, 10.5, turn=-14 - 26 * max(flop, 0) - 7 * min(flop, 0)):
        s.ball(-0.6, -5.6, 2.2, 3.3, 7.8, 2.4, "#2b3990")
    feet(s, "#ffa01f")


def frog(s, flop, mood):
    skin = "#62cf4a"
    s.ball(-10.0, -9.0, 5.5, 7.4, 6.6, 7.5, "#4ab43a")
    body(s, skin, "#d8f6a8")
    for x in (0.6, 11.6):
        s.ball(x, 13.6 + 0.35 * flop, 4.0, 6.1, 6.1, 6.1, skin)
        if mood == "blink":
            s.tube([(x - 3.4, 13.0, 10.2), (x + 0.8, 11.6, 10.9), (x + 4.2, 13.0, 9.8)], 0.7, INK)
        else:
            grow = 1.14 if mood == "thrill" else 1.0
            s.ball(x + 0.9, 14.0 + 0.35 * flop, 7.2, 4.3 * grow, 4.4 * grow, 3.4, "#fffdf4")
            s.ball(x + 2.0, 13.9 + 0.55 * flop, 10.0, 2.3 * grow, 2.7 * grow, 1.3, "#1d1638", gloss=0.12, coat=1.0)
            s.ball(x + 2.8, 15.0 + 0.55 * flop, 11.0, 0.8, 0.9, 0.5, "#ffffff", glow=1.0)
    if mood == "thrill":
        s.ball(6.4, -2.6, FRONT - 0.3, 6.0, 3.9, 1.4, "#8e2540")
        s.ball(6.9, -4.4, FRONT + 0.6, 3.6, 1.9, 1.0, "#ff7f92")
    else:
        s.tube([(-2.0, -0.4, FRONT + 0.2), (1.5, -3.4, FRONT + 0.7), (6.0, -4.2, FRONT + 0.7), (10.6, -3.2, FRONT + 0.6), (13.2, 0.0, FRONT - 1.0)], 0.75, "#1f6b2c")
    cheeks(s, "#ff9c8a", x=0.2, gap=12.0, y=1.6)
    # A crown from the fairy tale. It hops up when the frog falls.
    with s.at(-8.8, 14.2 + 0.8 * max(flop, 0), 1.0, turn=11 + 5 * flop, size=0.88):
        s.prism([(-5.4, 0), (5.4, 0), (6.2, 7.0), (2.9, 4.0), (0, 8.4), (-2.9, 4.0), (-6.2, 7.0)], 3.6, 7.2, "#ffc62e", bevel=0.7, metal=0.35, gloss=0.25)
        s.ball(0, 2.3, 3.9, 1.4, 1.4, 0.9, "#ff3f5f", gloss=0.1, coat=1.0)
        for x, y in ((-6.2, 7.4), (0, 8.9), (6.2, 7.4)):
            s.ball(x, y, 0.0, 1.25, 1.25, 1.25, "#fff1b8")
    feet(s, "#4ab43a", x=(-7.0, 7.0))


def pig(s, flop, mood):
    skin, dark = "#ff9fbb", "#f0708f"
    lift = 1.1 * flop
    coil = [(-12.0, -4.0, -3.0), (-15.5, -5.2, -3.0)]
    for step in range(9):
        angle = math.radians(-70 + step * 50)
        coil.append((-18.6 - 0.25 * step + 3.5 * math.cos(angle), -1.6 + lift * step / 8 + 3.5 * math.sin(angle), -3.0 + 0.75 * step))
    s.tube(coil, 1.55, dark, tip=0.62)
    body(s, skin, "#ffd0dc")
    for x, side in ((-7.4, -1), (9.4, 1)):
        with s.at(x, 13.2, 6.0, turn=side * (24 + 15 * flop), pitch=-16):
            s.prism([(-4.6, -1.0), (4.6, -1.0), (2.2, 7.8), (-2.2, 7.8)], 1.9, 3.8, dark, bevel=1.6)
            s.prism([(-2.5, 0.4), (2.5, 0.4), (1.0, 5.4), (-1.0, 5.4)], 2.4, 1.4, "#ffc3d0", bevel=0.6)
    bead_eyes(s, mood, x=-0.4, gap=12.4, y=3.6)
    with s.at(5.9, -2.4, FRONT + 1.4):
        s.ball(0, 0, 0, 6.1, 4.7, 3.4, "#ff7f9f")
        s.ball(0, 0, 1.4, 5.2, 3.8, 2.5, "#ff93b0")
        for x in (-2.0, 2.0):
            s.ball(x, 0.1, 3.7, 1.05, 1.6, 0.7, "#a8304f")
    if mood == "thrill":
        s.ball(5.6, -9.0, FRONT - 0.2, 3.0, 2.0, 0.9, "#a62a4a")
    cheeks(s, "#ff6f8f", x=-0.8, gap=13.0, y=-1.4)
    feet(s, "#c94f70")


def panda(s, flop, mood):
    black = "#2c2741"
    for x in (-9.0, 10.0):
        with s.at(x, 12.6, 0.0, turn=(8 if x < 0 else -8) * flop):
            s.ball(0, 3.2, 0, 5.6, 5.6, 3.8, black)
            s.ball(0, 3.0, 3.0, 2.9, 2.9, 1.2, "#6d6390")
    body(s, "#fffaf2")
    for x, lean in ((-0.6, 24), (11.0, -24)):
        s.ball(x, 1.7, FRONT - 0.3, 4.3, 5.5, 1.3, black, turn=lean)
    for x in (0.0, 10.4):
        if mood == "blink":
            s.tube([(x - 1.8, 1.4, FRONT + 1.3), (x, 2.9, FRONT + 1.5), (x + 1.8, 1.4, FRONT + 1.3)], 0.6, "#fffaf2")
        else:
            grow = 1.24 if mood == "thrill" else 1.0
            s.ball(x, 2.3, FRONT + 0.7, 2.3 * grow, 2.7 * grow, 1.1, "#fffaf2")
            s.ball(x + 0.6, 2.2, FRONT + 1.6, 1.45 * grow, 1.8 * grow, 0.7, "#120d26", gloss=0.1, coat=1.0)
            s.ball(x + 1.1, 3.1, FRONT + 2.1, 0.6, 0.65, 0.4, "#ffffff", glow=1.0)
    s.ball(5.4, -3.0, FRONT + 0.7, 2.2, 1.5, 1.2, black)
    if mood == "thrill":
        s.ball(5.4, -6.4, FRONT + 0.2, 2.4, 2.2, 0.9, "#b23a52")
    else:
        s.tube([(3.4, -5.7, FRONT + 0.3), (5.4, -6.5, FRONT + 0.4), (7.4, -5.7, FRONT + 0.3)], 0.42, "#6d6390")
    cheeks(s, "#ffb7b7", x=-1.4, gap=13.4, y=-3.8)
    s.box(0, -11.2, 0, 30.6, 7.8, 26.6, black, bevel=3.6)
    s.ball(2.0, -10.4, FRONT - 0.6, 7.4, 3.9, 1.8, "#fffaf2")
    # A bamboo sprig keeps the only bright color and swings the most.
    with s.at(0.4, 14.0, 3.0, turn=8 + 16 * flop, size=0.82):
        s.tube([(0, 0, 0), (0.4, 3.4, 0), (1.2, 6.0, 0)], 0.95, "#3f9a35")
        for turn, length in ((-62, 8.5), (-8, 7.6), (52, 9.0)):
            feather(s, 1.1, 5.4, 0.4, length, 3.7, "#6fd04a", turn, thick=1.6)


def robot(s, flop, mood):
    steel, dark = "#b3c8f2", "#6377bd"
    bend = -13 * flop
    s.box(-15.6, 0.5, 0, 4.6, 9.0, 11.0, dark, bevel=1.4)
    s.box(15.4, 0.5, 0, 4.2, 9.0, 11.0, dark, bevel=1.4)
    s.box(0, 0.4, 0, 29.6, 29.2, 26, steel, bevel=4.6, round_steps=7, gloss=0.3, metal=0.25)
    s.box(2.0, 2.2, FRONT - 0.4, 23.0, 14.4, 2.4, "#6f82cc", bevel=3.4)
    s.box(2.0, 2.2, FRONT + 0.2, 20.4, 11.8, 2.4, "#1c1b45", bevel=2.8, gloss=0.15, coat=1.0)
    glow = "#5ff4ff"
    for x in (-2.6, 7.4):
        if mood == "blink":
            s.box(x, 2.0, FRONT + 1.7, 5.0, 1.3, 0.8, glow, bevel=0.5, glow=2.2)
        elif mood == "thrill":
            for lean, shift in ((-38, -1.35), (38, 1.35)):
                with s.at(x + shift, 2.5, FRONT + 1.7, turn=-lean):
                    s.box(0, 0, 0, 1.5, 4.8, 0.8, glow, bevel=0.5, glow=2.2)
        else:
            s.box(x, 2.4, FRONT + 1.7, 3.7, 5.4, 0.8, glow, bevel=1.4, glow=2.2)
    for i in range(4):
        s.box(-5.4 + 3.6 * i, -9.4, FRONT + 0.1, 2.0, 3.4, 1.4, dark if i else "#ff5a4e", bevel=0.7)
    with s.at(-3.0, 14.2, 0.0):
        s.box(0, 0.8, 0, 7.6, 2.6, 7.6, dark, bevel=1.0)
        s.tube([(0, 1.5, 0), (0, 4.0, 0), (-0.055 * bend, 6.6, 0), (-0.16 * bend, 8.6 - 0.02 * abs(bend), 0)], 0.85, "#dfe7ff")
        s.ball(-0.16 * bend, 9.6 - 0.02 * abs(bend), 0, 2.7, 2.7, 2.7, "#ff5a4e", gloss=0.15, coat=1.0)
    for x in (-7.4, 7.4):
        s.box(x, -13.3, 1.0, 11.4, 3.6, 26.6, "#39406f", bevel=1.6)


def bunny(s, flop, mood):
    coat, inner = "#d9a06c", "#ffc2c2"
    # Each ear bends in the middle: folded back by a rise, straight in a fall.
    for x, z, extra in ((-4.6, 1.0, 9), (6.0, 4.0, 0)):
        root = 30 + extra - 13 * flop
        with s.at(x, 12.2, z, turn=root, size=0.84):
            s.ball(0, 4.2, 0, 3.5, 5.8, 2.6, coat)
            s.ball(0.2, 4.2, 1.5, 1.8, 4.6, 1.5, inner)
            with s.at(0, 7.6, 0, turn=26 - 12 * flop):
                s.ball(0, 3.2, 0, 3.3, 5.2, 2.5, coat)
                s.ball(0.2, 2.6, 1.5, 1.7, 4.0, 1.4, inner)
    s.ball(-16.2, -8.2, 0.0, 4.4, 4.4, 4.4, "#fff6ea")
    body(s, coat, "#fff1df")
    bead_eyes(s, mood, x=0.4, gap=10.4, y=2.8)
    for x in (4.0, 7.8):
        s.ball(x, -3.8, FRONT + 0.2, 2.9, 2.4, 1.7, "#fff1df")
    s.ball(5.9, -1.9, FRONT + 1.7, 1.6, 1.1, 0.9, "#ff7f93")
    s.box(5.9, -7.0, FRONT + 0.4, 3.2, 2.8, 1.2, "#ffffff", bevel=0.6)
    cheeks(s, "#ff9f8a", x=-0.6, gap=12.6, y=-1.6)
    with s.at(-7.0, -11.0, FRONT - 3.0, turn=4 * flop):
        s.ball(0, 0, 0, 7.4, 4.6, 4.6, mix(coat, "#8a4a1e", 0.18))
    feet(s, "#fff1df", x=(7.4,))


def dragon(s, flop, mood):
    skin, wing, horn = "#8c5cf2", "#ff8f3f", "#ffe9b8"
    s.tube([(-11, -10, -3), (-17, -10.4 + 0.5 * flop, -3), (-20.5, -6.5 + flop, -3), (-19.6, -2.5 + 1.5 * flop, -3)], 2.7, skin, tip=0.55)
    with s.at(-19.4, -1.4 + 1.6 * flop, -3.0, turn=8 - 6 * flop):
        s.prism([(-3.4, 0.4), (0, -1.4), (3.4, 0.4), (0, 5.8)], 1.0, 2.0, wing, bevel=0.6)
    for x, y, turn, size in ((-15.0, 9.0, 62, 1.0), (-11.6, 14.0, 32, 1.12), (-4.6, 15.2, 6, 1.0)):
        with s.at(x, y, 0.0, turn=turn, size=size):
            s.prism([(-3.0, -1.4), (3.0, -1.4), (0.4, 5.0), (-0.4, 5.0)], 1.5, 3.0, wing, bevel=0.7)
    body(s, skin)
    s.box(3.0, -8.6, FRONT - 1.2, 16.5, 11.4, 4.0, "#ffd37a", bevel=3.4)
    for y in (-6.4, -9.6):
        s.box(3.0, y, FRONT + 0.75, 13.0, 0.75, 0.7, "#e0a043", bevel=0.3)
    for x, lean in ((3.4, 14), (11.0, -10)):
        with s.at(x, 13.8, 3.5, turn=lean):
            s.lathe([(2.3, -1.0), (2.1, 1.0), (1.4, 4.0), (0.5, 6.4)], horn, steps=24)
    bead_eyes(s, mood, x=1.0, gap=10.0, y=3.4, size=1.05)
    for x in (4.6, 8.2):
        s.ball(x, -1.4, FRONT + 0.3, 0.75, 0.55, 0.5, "#4d2a9c")
    if mood == "thrill":
        s.ball(6.4, -5.0, FRONT + 1.6, 3.8, 2.6, 1.0, "#7c1f48")
    for x in (3.0, 9.8):
        s.solid([(x - 1.0, -3.2, FRONT + 1.4), (x + 1.0, -3.2, FRONT + 1.4), (x, -5.4, FRONT + 1.9), (x, -3.2, FRONT + 2.6)], [(0, 1, 2), (0, 1, 3), (1, 2, 3), (2, 0, 3)], "#ffffff", bevel=0.2)
    # A bat wing in front of the block.
    with s.at(-5.6, 1.4, FRONT + 0.4, turn=12 - 20 * flop):
        s.prism([(1.6, -2.6), (1.8, 2.4), (-5.0, 7.4), (-15.4, 8.0), (-12.6, 3.0), (-11.4, -1.6), (-8.0, 0.2), (-6.4, -4.0), (-3.0, -1.6)], 1.6, 2.4, wing, bevel=0.8)
        s.tube([(0.8, 0.4, 1.8), (-5.0, 6.0, 1.8), (-14.6, 7.4, 1.8)], 1.15, "#e2662a", tip=0.6)
        for end in ((-11.0, -0.8), (-6.2, -3.0)):
            s.tube([(-3.6, 4.6, 1.7), (end[0] * 0.75, (4.0 + end[1]) * 0.6, 1.7), (end[0], end[1], 1.5)], 0.6, "#e2662a", tip=0.6)
    feet(s, mix(skin, "#2a1470", 0.22))


def surprise(s, flop, mood):
    """Any look at all: four colors of paint and a question mark."""
    import bpy
    half = 15.0
    for x, y, color in ((-1, 1, "#49dba1"), (1, 1, "#ff516a"), (-1, -1, "#25baff"), (1, -1, "#ffb22b")):
        s.box(x * half / 2, y * half / 2, 0, half - 0.5, half - 0.5, 26, color, bevel=3.2, round_steps=6)
    s.box(0, 0, 0, 26, 26, 22, "#3a2a72", bevel=2.0)
    letter = bpy.data.curves.new("Question", "FONT")
    letter.font = bpy.data.fonts.load(str(FONT), check_existing=True)
    letter.body = "?"
    letter.size = 26.0
    letter.extrude = 1.6
    letter.bevel_depth = 0.7
    letter.bevel_resolution = 3
    letter.align_x = "CENTER"
    letter.align_y = "CENTER"
    for grow, z, color in ((1.0, FRONT + 1.4, "#fffaf0"),):
        from mathutils import Matrix
        sign = bpy.data.objects.new("Question", letter)
        sign.matrix_world = s.stack[-1] @ Matrix.Translation((0, -z, 0)) @ Matrix.Rotation(math.radians(-5 * flop), 4, "Y") @ Matrix.Rotation(math.pi / 2, 4, "X")
        letter.materials.append(s.paint(color))
        s.scene.collection.objects.link(sign)


LOOKS = {
    "chick": chick, "rooster": rooster, "cat": cat, "penguin": penguin,
    "frog": frog, "pig": pig, "panda": panda, "robot": robot,
    "bunny": bunny, "dragon": dragon, "random": surprise,
}


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    draft = "draft" in names
    portrait = "portraits" in names
    columns = (0,) if portrait else FLOPS
    rows = MOODS[:2] if portrait else MOODS
    resolution = PORTRAIT_PIXELS if portrait else CELL_PIXELS
    names = [name for name in names if name in LOOKS] or list(LOOKS)
    out = Path(__import__("os").environ.get("LOOKS_OUT", ROOT / "assets" / "looks"))
    if portrait:
        out = out / "portraits"
    out.mkdir(parents=True, exist_ok=True)
    for name in names:
        s = Studio(samples=16 if draft else 64)
        for row, mood in enumerate(rows):
            for column, flop in enumerate(columns):
                with s.at(column * CELL_UNITS, -row * CELL_UNITS):
                    LOOKS[name](s, flop, mood)
        path = out / f"{name}.png"
        pixels = s.render(path, len(columns), len(rows), CELL_UNITS, resolution // (2 if draft else 1))
        save(path, outline(pixels, LINE * pixels.shape[1] / len(columns) / CELL_UNITS, INK))
        print("LOOK", name, pixels.shape)


if __name__ == "__main__":
    main()
