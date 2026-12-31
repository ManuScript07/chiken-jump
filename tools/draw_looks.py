#!/usr/bin/env python3
"""Draws the character sheets in assets/looks: idle, blink and jump frames.

One frame covers 48x48 game units. The body is the 30-unit block of the player,
so every character stands and collides exactly like the plain cube. Ears, combs
and tails are decoration. Run it again after a change, then import the project.
"""
from pathlib import Path

INK = "#241b4b"
OUT = Path(__file__).resolve().parent.parent / "assets" / "looks"
FRAMES = ("idle", "blink", "jump")


def mix(a, b, t):
    pa, pb = (tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) for c in (a, b))
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in zip(pa, pb))


def shape(d, fill, width=1.6, ink=INK):
    line = f' stroke="{ink}" stroke-width="{width}" stroke-linejoin="round" stroke-linecap="round"' if width else ""
    return f'<path d="{d}" fill="{fill}"{line}/>'


def line(d, color=INK, width=1.6):
    return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"/>'


def oval(x, y, rx, ry, fill, width=0.0, ink=INK):
    extra = f' stroke="{ink}" stroke-width="{width}"' if width else ""
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}"{extra}/>'


def turned(content, angle, x, y):
    return f'<g transform="rotate({angle} {x} {y})">{content}</g>'


def block(color, light=None, dark=None):
    """The toy block: a lit top edge, a face and a thick lower side."""
    light = light or mix(color, "#ffffff", 0.55)
    dark = dark or mix(color, INK, 0.38)
    return "".join([
        f'<rect x="-15" y="-15" width="30" height="30" rx="6" fill="{INK}"/>',
        f'<rect x="-13.4" y="-13.4" width="26.8" height="26.8" rx="4.6" fill="{dark}"/>',
        f'<rect x="-13.4" y="-13.4" width="26.8" height="22.6" rx="4.6" fill="{light}"/>',
        f'<rect x="-13.4" y="-11.6" width="26.8" height="20.8" rx="4.4" fill="{color}"/>',
    ])


def eyes(frame, left=(1.4, -3.2), right=(9.2, -3.2), size=1.0, ink=INK, shine="#ffffff"):
    result = ""
    for x, y in (left, right):
        if frame == "blink":
            result += line(f"M{x - 2.2 * size} {y + .4} Q{x} {y + 2.2 * size} {x + 2.2 * size} {y + .4}", ink, 1.5)
            continue
        grow = 1.14 if frame == "jump" else 1.0
        rise = -0.7 if frame == "jump" else 0.0
        result += oval(x, y + rise, 2.35 * size * grow, 3.1 * size * grow, ink)
        result += oval(x + 0.75 * size, y + rise - 1.2 * size, 0.95 * size, 1.05 * size, shine)
    return result


def cheeks(color, left=(-2.6, 2.2), right=(12.0, 2.2)):
    return oval(*left, 2.0, 1.3, color) + oval(*right, 1.5, 1.3, color)


def beak(frame, x, y, color, dark):
    if frame == "jump":
        lower = shape(f"M{x} {y + 1.4} L{x + 5.6} {y + 4.0} Q{x + 3.6} {y + 6.4} {x} {y + 5.6} Z", dark, 1.3)
        return lower + shape(f"M{x} {y - 4.4} Q{x + 6.0} {y - 4.6} {x + 9.0} {y - .8} Q{x + 5.0} {y + 1.6} {x} {y + 1.6} Z", color, 1.3)
    lower = shape(f"M{x} {y} L{x + 6.6} {y + 1.2} Q{x + 4.4} {y + 4.4} {x} {y + 4.0} Z", dark, 1.3)
    return lower + shape(f"M{x} {y - 3.8} Q{x + 6.4} {y - 3.6} {x + 9.0} {y + .8} Q{x + 5.0} {y + 2.0} {x} {y + 1.4} Z", color, 1.3)


def wing(frame, color, x=-5.6, y=-1.0, tip=None):
    """A drop with three feather tips. It points back at rest and up in a jump."""
    ink = tip or mix(color, INK, 0.42)
    body = shape(f"M{x} {y - 3.6} C{x + 6.4} {y - 2.4} {x + 4.6} {y + 7.2} {x - 2.6} {y + 7.6} Q{x - 4.0} {y + 9.0} {x - 5.6} {y + 7.0} Q{x - 8.4} {y + 7.6} {x - 8.8} {y + 5.0} Q{x - 11.4} {y + 4.6} {x - 10.6} {y + 2.0} C{x - 8.0} {y + 1.0} {x - 5.0} {y - 4.4} {x} {y - 3.6} Z", color, 1.4)
    body += line(f"M{x - 5.4} {y + 5.6} L{x - 3.4} {y + 3.2} M{x - 8.4} {y + 3.8} L{x - 5.8} {y + 1.4}", ink, 1.0)
    return turned(body, 74, x, y) if frame == "jump" else body


def feet(color):
    return "".join(shape(f"M{x - 2.6} 15 Q{x - 2.4} 12.0 {x} 12.0 Q{x + 2.6} 12.0 {x + 2.8} 15 Z", color, 1.2) for x in (-5.0, 5.0))


def chick(frame):
    lift = -1.4 if frame == "jump" else 0.0
    tuft = shape(f"M-3.4 -13.4 C-6.4 {-17.4 + lift} -4.6 {-20.4 + lift} -1.8 {-20.0 + lift} C-1.6 {-22.8 + lift} 2.0 {-22.6 + lift} 1.8 {-19.6 + lift} C4.4 {-20.0 + lift} 5.0 {-16.8 + lift} 2.6 -13.4 Z", "#ffc22e", 1.5)
    return tuft + block("#ffd84d", "#fff3ae", "#e8921f") + cheeks("#ff9d5c") + eyes(frame, (0.8, -3.4), (8.6, -3.4)) + beak(frame, 11.0, 1.6, "#ff8a1e", "#c4531a") + wing(frame, "#ffb72b") + feet("#ff8a1e")


def rooster(frame):
    sway = -10 if frame == "jump" else 0
    tail = "".join(turned(shape(f"M-13 6 C-21 4 -23 {y} -20.6 {y - 4.4} C-16.6 {y - 4.0} -14 -1 -11 2 Z", c, 1.4), sway, -13, 4) for y, c in ((-8.0, "#2f9e8f"), (-2.6, "#2f6fd0"), (3.0, "#7a4fd0")))
    comb = shape("M-7.6 -13.2 C-10.4 -18.8 -5.6 -21.4 -3.6 -17.8 C-3.2 -23.0 2.6 -23.0 2.8 -18.0 C5.2 -21.2 9.4 -18.4 7.0 -13.2 Z", "#ff4d5e", 1.5)
    wattle = shape("M10.2 5.4 C8.4 12.0 15.0 12.8 14.4 5.6 Z", "#ff4d5e", 1.3)
    return tail + comb + block("#fff4e2", "#ffffff", "#c9a8b8") + cheeks("#ffc0b0") + eyes(frame, (0.8, -3.6), (8.6, -3.6)) + wattle + beak(frame, 11.0, 1.0, "#ffb62e", "#d9791a") + wing(frame, "#f0d2c4") + feet("#ffb62e")


def cat(frame):
    tail = turned(shape("M-12 9 C-21 9 -22.6 1 -19.4 -3.4 C-17.6 -5.2 -15.2 -3.4 -16.4 -1.2 C-17.8 2.4 -16.4 5.2 -11 5 Z", "#f27a2c", 1.5), -24 if frame == "jump" else 0, -12, 7)
    ears = shape("M-13.4 -9 L-12.2 -20.6 L-3.0 -13.6 Z", "#ff9a45", 1.5) + shape("M13.4 -9 L12.2 -20.6 L3.0 -13.6 Z", "#ff9a45", 1.5)
    ears += shape("M-11.0 -13 L-10.6 -17.0 L-7.0 -13.8 Z", "#ffb7b0", 0) + shape("M11.0 -13 L10.6 -17.0 L7.0 -13.8 Z", "#ffb7b0", 0)
    stripes = "".join(line(d, "#c4531a", 1.8) for d in ("M0.6 -11.4 L0.6 -8.6", "M4.6 -11.4 L4.6 -7.6", "M8.6 -11.4 L8.6 -8.6", "M-12.6 0.6 L-8.8 1.2", "M-12.6 4.8 L-9.2 4.6"))
    muzzle = oval(5.4, 3.6, 5.4, 3.7, "#fff1e2") + shape("M4.0 1.0 L6.8 1.0 L5.4 2.9 Z", "#ff6f7d", 0.9)
    mouth = oval(5.4, 5.4, 1.5, 1.6, "#a2283f") if frame == "jump" else line("M3.2 4.6 Q4.4 6.0 5.4 4.4 Q6.4 6.0 7.6 4.6", INK, 1.1)
    return tail + ears + block("#ff9a45", "#ffd0a0", "#c4531a") + stripes + eyes(frame, (1.2, -3.4), (9.6, -3.4)) + muzzle + mouth


def penguin(frame):
    side = shape("M-14 -4 C-19.6 0 -19.6 6 -16.4 9 C-14.4 7 -13.4 4 -13 0 Z", "#33448f", 1.4)
    side = turned(side, 62 if frame == "jump" else 0, -13.4, -3)
    face = shape("M-3.8 -5.8 C-3.8 -10.6 3.6 -10.8 5.2 -7.4 C7.0 -10.8 13.0 -10.2 13.0 -5.4 L13.0 5.4 C13.0 8.4 10.6 9.0 8.6 9.0 L-1.6 9.0 C-5.6 9.0 -5.2 0 -3.8 -5.8 Z", "#fdf6ff", 0)
    return side + block("#4058b4", "#8fa4ea", "#232c6b") + face + cheeks("#ffb3c0", (-0.8, 2.0), (11.6, 2.0)) + eyes(frame, (1.6, -3.4), (8.8, -3.4)) + beak(frame, 4.6, 1.2, "#ffa52e", "#c96a14") + feet("#ffa52e")


def frog(frame):
    bumps = "".join(oval(x, -13.6, 6.0, 5.8, "#6fd152", 1.6) for x in (-4.6, 8.2))
    whites = "".join(oval(x, -13.8, 4.0, 4.0, "#ffffff") for x in (-4.2, 8.6))
    look = eyes(frame, (-3.6, -13.8), (9.2, -13.8), 0.86)
    belly = oval(3.0, 6.4, 8.8, 3.0, "#d9f7a6")
    if frame == "jump":
        mouth = shape("M-5.6 -2.2 Q3 -4.0 11.6 -2.2 Q10.0 6.6 3 6.6 Q-4.0 6.6 -5.6 -2.2 Z", "#7c1f45", 1.4) + oval(3.4, 4.0, 4.2, 2.0, "#ff6f8b")
    else:
        mouth = line("M-6.0 -2.0 Q3 5.0 12.0 -2.0", INK, 1.6)
    return bumps + block("#6fd152", "#c4f59a", "#2f8a45") + belly + bumps.replace(f'stroke="{INK}" stroke-width="1.6"', "").replace("cy=\"-13.6\"", "cy=\"-12.8\"") + whites + look + cheeks("#ff9d8a", (-9.4, 0.6), (12.0, 1.4)) + mouth


def pig(frame):
    tail = turned(line("M-15 3 C-19 1 -20.6 5 -17.8 5.8 C-15.6 6.2 -16.4 2.6 -19.8 3.6 C-22 4.4 -22 7 -20.6 8", INK, 3.4) + line("M-15 3 C-19 1 -20.6 5 -17.8 5.8 C-15.6 6.2 -16.4 2.6 -19.8 3.6 C-22 4.4 -22 7 -20.6 8", "#ff86a8", 1.8), 16 if frame == "jump" else 0, -15, 4)
    flap = -18 if frame == "jump" else 0
    ears = turned(shape("M-13.0 -10 C-15.6 -18.4 -10.4 -20.4 -3.8 -14.0 Z", "#ff86a8", 1.5), flap, -9, -12) + turned(shape("M13.0 -10 C15.6 -18.4 10.4 -20.4 3.8 -14.0 Z", "#ff86a8", 1.5), -flap, 9, -12)
    snout = oval(6.4, 2.8, 5.8, 4.2, "#ff86a8", 1.4) + oval(4.6, 2.8, 1.0, 1.6, "#a2345c") + oval(8.4, 2.8, 1.0, 1.6, "#a2345c")
    return tail + ears + block("#ffabc2", "#ffe0ea", "#d2577f") + eyes(frame, (0.4, -5.0), (11.0, -5.0), 0.92) + cheeks("#ff7f9f", (-4.4, 1.6), (13.0, 1.4)) + snout


def panda(frame):
    ears = "".join(oval(x, -14.4, 4.8, 4.8, "#2c2550", 1.4) for x in (-9.6, 9.8))
    patches = turned(oval(0.4, -2.8, 3.9, 4.8, "#2c2550"), 18, 0.4, -2.8) + turned(oval(10.0, -2.8, 3.5, 4.8, "#2c2550"), -18, 10.0, -2.8)
    if frame == "blink":
        look = line("M-1.6 -2.4 Q.6 -.4 2.6 -2.4", "#ffffff", 1.5) + line("M7.8 -2.4 Q9.8 -.4 11.8 -2.4", "#ffffff", 1.5)
    else:
        rise = -0.6 if frame == "jump" else 0.0
        look = "".join(oval(x, -3.0 + rise, 2.1, 2.5, "#ffffff") + oval(x + .5, -2.8 + rise, 1.3, 1.7, "#120c2c") for x in (1.0, 9.8))
    nose = oval(5.6, 2.2, 1.9, 1.3, "#120c2c")
    mouth = oval(5.6, 5.4, 1.6, 1.7, "#a2283f") if frame == "jump" else line("M3.4 4.6 Q4.6 6.0 5.6 4.4 Q6.6 6.0 7.8 4.6", INK, 1.1)
    arm = turned(shape("M-13.8 0 C-8 -1.6 -6.6 7.4 -11.4 8.4 C-15 8.2 -15.6 1.4 -13.8 0 Z", "#2c2550", 1.2), 70 if frame == "jump" else 0, -12.4, 1)
    return ears + block("#fbf7ff", "#ffffff", "#a99fcf") + patches + look + nose + mouth + arm


def robot(frame):
    bulb = "#ffe27a" if frame == "jump" else "#ff4d5e"
    antenna = line("M0 -14 L0 -18.6", INK, 2.6) + oval(0, -20.0, 2.7, 2.7, bulb, 1.4)
    bolts = "".join(shape(f"M{x} -3 h{w} v6 h{-w} Z", "#8f9cc4", 1.4) for x, w in ((-18.2, 4.0), (14.2, 4.0)))
    screen = f'<rect x="-9.6" y="-9.4" width="21.4" height="15.0" rx="4" fill="{INK}"/><rect x="-8.2" y="-8.0" width="18.6" height="12.2" rx="3" fill="#17345c"/>'
    glow = "#5df2e0"
    if frame == "blink":
        look = line("M-4.6 -2.6 L-.6 -2.6", glow, 1.9) + line("M4.0 -2.6 L8.0 -2.6", glow, 1.9)
    elif frame == "jump":
        look = line("M-5.0 -1.2 L-2.6 -4.4 L-.2 -1.2", glow, 1.9) + line("M3.6 -1.2 L6.0 -4.4 L8.4 -1.2", glow, 1.9)
    else:
        look = "".join(f'<rect x="{x}" y="-5.6" width="3.6" height="5.4" rx="1.6" fill="{glow}"/>' for x in (-4.4, 4.2))
    smile = line("M-.6 1.6 Q1.6 3.4 3.8 1.6", glow, 1.3)
    fire = shape("M-7 15 Q-5 23 -3 15 Z", "#ffb62e", 1.2) + shape("M3 15 Q5 23 7 15 Z", "#ffb62e", 1.2) if frame == "jump" else ""
    return fire + antenna + bolts + block("#a9b8e0", "#e6edff", "#5b6aa3") + screen + look + smile


LOOKS = {"chick": chick, "cat": cat, "penguin": penguin, "frog": frog, "pig": pig, "panda": panda, "robot": robot, "rooster": rooster}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, draw in LOOKS.items():
        frames = "".join(f'<g transform="translate({24 + 48 * i} 24)">{draw(frame)}</g>' for i, frame in enumerate(FRAMES))
        (OUT / f"{name}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="1152" height="384" viewBox="0 0 144 48">{frames}</svg>\n', encoding="utf-8")
    print(len(LOOKS), "sheets")


if __name__ == "__main__":
    main()
