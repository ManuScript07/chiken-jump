#!/usr/bin/env python3
"""Builds the seamless loops in assets/audio/themes from the original track.

    tools/build_music.py <folder with the original>

Needs ffmpeg with rubberband and numpy. The source and its license are listed
in assets/audio/themes/SOURCES.md. Both loops hold whole bars and start on the
first beat, so the game counts beats from the position alone.
"""
import subprocess
import sys
from pathlib import Path

import numpy as np

import tense_music

RATE = 44100
FADE = int(0.045 * RATE)
LOUDNESS = -14.0
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio" / "themes"
SONG = "7_lost_utopia.wav"
TEMPO = 127
MELODY = (32, 32)  # The first bar and the number of bars.
GROOVE = (8, 8)
RAW = ["-ac", "2", "-ar", str(RATE), "-f", "f32le"]


def ffmpeg(*arguments, sound=None):
    given = None if sound is None else sound.astype(np.float32).tobytes()
    return subprocess.run(["ffmpeg", "-hide_banner", "-nostats", *arguments], input=given, capture_output=True, check=True)


def samples(result):
    return np.frombuffer(result.stdout, np.float32).reshape(-1, 2)


def cut(song, bars, tempo=TEMPO):
    """Whole bars, in another tempo if asked, and the moment before them."""
    first, count = bars
    start = round((first - 1) * 240 / TEMPO * RATE)
    part = song[start:start + round((count + 2) * 240 / TEMPO * RATE)]
    if tempo != TEMPO:
        speed = f"rubberband=tempo={tempo / TEMPO}:transients=crisp:detector=compound:window=short:pitchq=quality"
        part = samples(ffmpeg(*RAW, "-i", "-", "-af", speed, *RAW, "-", sound=part))
    start = round(240 / tempo * RATE)
    length = round(count * 240 / tempo * RATE)
    return part[start - FADE:start], part[start:start + length]


def chain(*pieces):
    """A ring of pieces. The end of each turns into the lead of the next one."""
    weight = np.linspace(0, 1, FADE, dtype=np.float32)[:, None]
    bodies = []
    for i, (_, body) in enumerate(pieces):
        lead = pieces[(i + 1) % len(pieces)][0]
        bodies.append(np.concatenate([body[:-FADE], body[-FADE:] * (1 - weight) + lead * weight]))
    return np.concatenate(bodies)


def level(sound):
    report = ffmpeg(*RAW, "-i", "-", "-af", "ebur128=framelog=quiet", "-f", "null", "-", sound=sound).stderr.decode()
    return float(report.rsplit("I:", 1)[1].split()[0])


def write(name, loop):
    loop = loop * 10 ** ((LOUDNESS - level(loop)) / 20)
    loop *= min(1.0, 0.97 / float(np.abs(loop).max()))
    ffmpeg("-y", *RAW, "-i", "-", "-c:a", "libvorbis", "-q:a", "3", "-map_metadata", "-1", str(OUT / f"{name}.ogg"), sound=loop)
    print(f"{name}: {len(loop) / RATE:.4f} s, {level(loop):.1f} LUFS")


def main():
    song = samples(ffmpeg("-i", str(Path(sys.argv[1]) / SONG), *RAW, "-"))
    write("main", chain(cut(song, MELODY)))
    groove = cut(song, GROOVE, tense_music.TEMPO)
    melody = cut(song, (MELODY[0], 16), tense_music.TEMPO)
    write("hard", tense_music.mix(chain(groove, groove, melody)))


if __name__ == "__main__":
    main()
