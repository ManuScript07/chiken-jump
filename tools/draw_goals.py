#!/usr/bin/env python3
"""Draws the objects of the level goals in assets/goals: an egg, a nest, a lantern.

They share the ink, the outline and the lit top edge with the characters of
draw_looks.py. Run it again after a change, then import the project.
"""
from pathlib import Path

from draw_looks import INK, line, mix, oval, shape

OUT = Path(__file__).resolve().parent.parent / "assets" / "goals"
SCALE = 6


def save(name, width, height, content):
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / f"{name}.svg").write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width * SCALE}" height="{height * SCALE}" '
        f'viewBox="0 0 {width} {height}"><g transform="translate({width / 2} {height / 2})">{content}</g></svg>\n')


def egg():
    body = "M0 -10.4 C5.2 -10.4 8.2 -2.6 8.2 2.2 C8.2 7.4 4.6 10.2 0 10.2 C-4.6 10.2 -8.2 7.4 -8.2 2.2 C-8.2 -2.6 -5.2 -10.4 0 -10.4 Z"
    shade = "M-7.3 3.4 C-6.4 6.6 -3.8 8.2 0 8.2 C3.8 8.2 6.4 6.6 7.3 3.4 C7.2 7.4 4 9.4 0 9.4 C-4 9.4 -7.2 7.4 -7.3 3.4 Z"
    return "".join([
        shape(body, "#fff6dd", 1.8), shape(shade, "#eebf86", 0),
        oval(-2.8, -4.4, 1.5, 2.6, "#ffffff"),
        oval(3.0, -2.6, 1.5, 1.5, "#ff8f6b"), oval(-3.4, 2.2, 1.2, 1.2, "#ff8f6b"), oval(1.6, 4.0, 1.7, 1.6, "#ff8f6b"),
    ])


def nest():
    straw = [("M-26 -4 L-31 -9", "#f3b548"), ("M-22 -5 L-25 -12", "#d98b2b"), ("M25 -4 L31 -8", "#d98b2b"), ("M21 -5 L25 -12", "#f3b548")]
    bowl = "M-27 -5 Q0 1.5 27 -5 Q26 13 11 13.2 L-11 13.2 Q-26 13 -27 -5 Z"
    lower = "M-24.6 3 Q-21 11.6 -11 11.8 L11 11.8 Q21 11.6 24.6 3 Q14 8.6 0 8.6 Q-14 8.6 -24.6 3 Z"
    parts = [line(d, INK, 4.4) + line(d, color, 2.2) for d, color in straw]
    parts += [shape(bowl, "#f0a63a", 1.8), shape(lower, "#b9641c", 0)]
    for d in ("M-22 -1 Q-8 6 6 2", "M22 0 Q10 6.4 -4 4", "M-16 7.6 Q-2 10 12 6.4", "M-10 0 Q2 3 16 -0.4"):
        parts.append(line(d, "#8f4715", 1.3))
    parts.append(line("M-24.6 -2.6 Q0 3.6 24.6 -2.6", "#ffd98a", 1.5))
    return "".join(parts)


def lantern(lit):
    metal, glass = ("#5a49c9", "#ffd84d") if lit else ("#4d4470", "#a9b6d8")
    parts = [
        line("M-4.5 -13 Q-4.5 -19 0 -19 Q4.5 -19 4.5 -13", INK, 4.2), line("M-4.5 -13 Q-4.5 -19 0 -19 Q4.5 -19 4.5 -13", mix(metal, "#ffffff", 0.35), 1.6),
        shape("M-9.4 -6 L9.4 -6 L8 11 L-8 11 Z", glass, 1.8),
        shape("M-8 5.6 L8 5.6 L7.6 10 L-7.6 10 Z", mix(glass, INK, 0.25), 0),
    ]
    if lit:
        parts += [oval(0, 2, 4.6, 6.4, "#fff3ae"), shape("M0 -4.6 C3.4 -0.6 3.8 2.2 3.2 4.4 Q2.4 7.4 0 7.4 Q-2.4 7.4 -3.2 4.4 C-3.8 2.2 -1.2 0.6 0 -4.6 Z", "#ff8a1e", 0), oval(0, 4.4, 1.5, 2.2, "#ffffff")]
    else:
        parts += [line("M-5.6 -3 L-4.8 6", "#dfe6f7", 1.6), line("M0 6.6 L0 2.8", INK, 1.5)]
    parts += [
        line("M-3.2 -5 L-2.8 10", INK, 1.0) if not lit else "",
        shape("M-11.4 -6 Q-9.6 -13.6 0 -13.6 Q9.6 -13.6 11.4 -6 Z", metal, 1.8), line("M-7 -9.4 Q-4.6 -11.6 0 -11.8", mix(metal, "#ffffff", 0.55), 1.5),
        shape("M-9.8 10.4 L9.8 10.4 L10.6 15.2 L-10.6 15.2 Z", metal, 1.8), line("M-7.6 12 L7.6 12", mix(metal, "#ffffff", 0.45), 1.1),
    ]
    return "".join(parts)


def main():
    save("egg", 20, 24, egg())
    save("nest", 68, 32, nest())
    save("lantern", 28, 42, lantern(False))
    save("lantern_lit", 28, 42, lantern(True))


if __name__ == "__main__":
    main()
