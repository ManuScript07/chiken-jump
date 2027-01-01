"""Renders everything that is collected or counted into assets/tokens.

    blender -b --factory-startup -P tools/art/tokens.py -- [draft] [names]

A turning token is a sheet of eight columns that starts at the front. Coins
look the same from behind, so their sheet holds half a turn and repeats.
Every sheet has a second copy of half the size below the first one, so that
small tokens stay sharp.
"""
import math
import os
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
    """Caramel edge, polished lip and the player's cube struck in relief."""
    with s.at(yaw=turn):
        s.prism(ring(15.7, 64), 2.7, 5.4, "#d87510", bevel=0.85, metal=0.24)
        for side in (0, 180):
            with s.at(yaw=side):
                s.prism(ring(15.5, 64), 3.25, 1.65, GOLD_LIGHT, bevel=0.65, gloss=0.26, metal=0.18)
                s.prism(ring(12.9), 3.35, 0.6, "#bb5908", bevel=0.24)
                s.prism(ring(11.9), 3.47, 0.5, "#f79306", bevel=0.18)
                with s.at(turn=-6):
                    s.box(0, -0.5, 3.95, 14.2, 14.2, 1.5, "#a94c0c", bevel=0.72)
                    s.box(0, 0.5, 4.65, 13.8, 13.8, 2.1, "#ffe571", bevel=1.0, gloss=0.25)
                    s.box(2.6, -1.9, 5.7, 4.6, 4.6, 0.6, "#cb6905", bevel=0.27)


def stroke(path, width):
    """The outline of a line through the points, with mitred corners."""
    half, sides = width / 2, ([], [])
    for i, (x, y) in enumerate(path):
        ahead = path[min(i + 1, len(path) - 1)], path[min(i, len(path) - 2)]
        behind = path[max(i, 1)], path[max(i - 1, 0)]
        across = []
        for (bx, by), (ax, ay) in (ahead, behind):
            length = math.hypot(bx - ax, by - ay)
            across.append((-(by - ay) / length, (bx - ax) / length))
        mx, my = (sum(part) for part in zip(*across))
        reach = half * 2 / (mx * mx + my * my)
        sides[0].append((x + mx * reach, y + my * reach))
        sides[1].append((x - mx * reach, y - my * reach))
    return sides[0] + sides[1][::-1]


def medal(s):
    """The seal of a finished task: the rim of a coin, enamel and a raised tick."""
    s.prism(ring(15.7, 64), 2.7, 6.4, "#d87510", bevel=0.85, metal=0.24)
    s.prism(ring(15.5, 64), 3.25, 1.65, GOLD_LIGHT, bevel=0.65, gloss=0.26, metal=0.18)
    s.prism(ring(12.5), 3.4, 0.6, "#07432f", bevel=0.24)
    s.prism(ring(11.8), 3.55, 0.5, "#02804c", bevel=0.18, gloss=0.3)
    tick = [(-6.7, 0.3), (-1.9, -4.8), (6.7, 5.3)]
    with s.at(0, -0.5, 4.2):
        s.prism(stroke(tick, 5.8), 0, 0.7, "#07432f", bevel=0.2)
    with s.at(0, 0.5, 6.2):
        s.prism(stroke(tick, 5.0), 0, 2.6, "#fffaf0", bevel=0.8, gloss=0.3)


def egg_profile(radius, height, steps=28):
    points = []
    for i in range(steps + 1):
        a = math.pi * i / steps
        y = -math.cos(a)
        # A real egg is wider in its lower half.
        points.append((max(0.02, radius * math.sin(a) * (1.0 - 0.13 * y)), y * height))
    return points


def egg(s):
    """One seamless shell. Its silhouette and light are invariant under yaw."""
    with s.at(0, -0.2, 0):
        s.lathe(egg_profile(12.4, 16.3, 44), "#ffcc66", gloss=0.28, coat=0.38, steps=64)


def bulb(s, lit):
    """One continuous moulded globe, a spring filament and a brass socket."""
    glass = "#ffb613" if lit else "#558fee"
    # The shoulder and neck share a tangent. Only the socket has a hard edge.
    profile = [(0.01, 15.5), (4.8, 15.15), (9.1, 12.9), (11.85, 8.6),
               (12.2, 3.7), (11.3, -0.2), (8.5, -3.4), (6.1, -6.0),
               (5.9, -8.0), (5.9, -9.1)]
    s.lathe(profile[::-1], glass, steps=64, subdivide=2, glow=0.38 if lit else 0.0, gloss=0.23, coat=0.46)
    s.lathe([(2.2, -16.3), (3.4, -15.9), (4.0, -14.1), (5.1, -13.6),
             (5.45, -8.1)], "#57355b", gloss=0.32)
    for i, radius in enumerate((6.6, 5.9, 5.35)):
        y = -8.3 - 2.45 * i
        s.lathe([(radius - 0.85, y - 1.1), (radius, y - 0.75), (radius, y + 0.65),
                 (radius - 0.85, y + 1.0)], GOLD_LIGHT if not i else GOLD, metal=0.28)
    wire = [(-2.2, -5.8, 6.7), (-2.4, -2.6, 9.1), (-5.6, 2.7, 11.6),
            (-4.2, 5.1, 11.9), (0, 0.6, 12.45), (4.2, 5.1, 11.9),
            (5.6, 2.7, 11.6), (2.4, -2.6, 9.1), (2.2, -5.8, 6.7)]
    s.tube(wire, 1.02, "#fffcd7" if lit else "#d2f3ff", glow=1.25 if lit else 0.14)
    s.ball(-6.1, 9.3, 8.0, 1.45, 3.1, 0.88, "#fffef0", turn=-40, glow=0.45)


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
    """Layered willow bowl. Leave the centre open for delivered eggs."""
    if front:
        bowl = [(-33, 1), (-28, -10), (-18, -16), (0, -19), (18, -16), (28, -10), (33, 1)]
        s.prism(bowl, 2, 9, "#93431d", bevel=2.2)
        for row, tone in enumerate(("#c96a21", "#e5962c", "#ffba48")):
            width = 21 + row * 5
            points = [(width * t, -15 + 5.45 * row + 6 * t*t, 5 - 2*t*t)
                      for t in (i / 9 for i in range(-9, 10))]
            s.tube(points, 2.85, tone, tip=0.85)
        for i in range(-3, 4):
            x = i * 8
            y = -9 + 5 * (i / 3)**2
            s.tube([(x-4, y-6, 5), (x, y, 9), (x+5, y+5, 6)], 1.8, "#ffcf69", tip=0.72)
    else:
        s.ball(0, 3, -5, 32, 7.5, 5, "#9d481f")
    for side in (-1, 1):
        for i in range(3):
            s.tube([(21*side, -4, 0), (30*side, 2, 1), ((39-3*i)*side, 4+5*i, 1)],
                   2.2, ("#e78727", "#f7b339", "#ffdb72")[i], tip=0.36)
    # Twisted rim. The near half passes in front of the eggs.
    for strand, color in enumerate(("#ffc453", "#e28020")):
        path = []
        for i in range(65):
            t = i / 32 - 1
            a = 5 * math.pi * t + strand * math.pi
            path.append((33*t, (0 if front else 9) + 4*t*t + 1.6*math.sin(a), 10+1.6*math.cos(a)))
        s.tube(path, 2.25, color, tip=0.9)


SIGNS = {"star": star, "cup": cup, "ghost": ghost, "flag": flag, "jump": jump, "clock": clock, "medal": medal}
# The medal lies on a bar and shows its lower edge, like the letters there.
LEVEL = {"medal": (0, -13)}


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
        name = list(SIGNS)[i]
        yaw, pitch = LEVEL.get(name, (-14, 8))
        with s.at(yaw=yaw, pitch=pitch):
            SIGNS[name](s)

    sheet("coin", COLUMNS, 3, lambda s, i: coin(s, i * 7.5))
    sheet("egg", 1, 1, lambda s, _: egg(s), line=0.85)
    sheet("bulb", 2, 1, lambda s, i: bulb(s, i == 1), color="#4b335e", line=0.85)
    sheet("signs", len(SIGNS), 1, sign, line=LINE, color=INK)
    sheet("nest", 1, 2, lambda s, i: nest(s, i == 1), units=88, pixels=CELL_PIXELS * 2)


if __name__ == "__main__":
    main()
