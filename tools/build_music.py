#!/usr/bin/env python3
"""Cuts the seamless loops in assets/audio/themes from the original tracks.

    tools/build_music.py <folder with the originals> [themes...]

Needs ffmpeg and numpy. The sources and their licenses are listed in
assets/audio/themes/SOURCES.md. Every loop holds whole bars and starts on the
first beat, so the game counts beats from the position alone.
"""
import subprocess
import sys
from pathlib import Path

import numpy as np

RATE = 44100
FADE = int(0.045 * RATE)
LOUDNESS = -14.0
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio" / "themes"
# name: file, tempo, first bar, bars in the loop, second of bar zero
THEMES = {
    "menu": ("7_lost_utopia.wav", 127, 32, 32, 0.0),
    "arcade": ("1_ascend.wav", 130, 40, 32, 0.0),
    "lamp": ("2_starting_over.wav", 124, 0, 32, 79.150),
    "workshop": ("5_flying_temple.wav", 128, 19, 32, 0.0),
    "port": ("8_passing_timeline.wav", 132, 24, 48, 0.0),
}


def decode(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "2", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2)


def main():
    folder = Path(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[2:] or THEMES:
        file, tempo, bar, bars, zero = THEMES[name]
        sound = decode(folder / file)
        start = round((zero + bar * 240 / tempo) * RATE)
        length = round(bars * 240 / tempo * RATE)
        loop = sound[start:start + length].copy()
        # The last moment turns into the music that came before the start.
        weight = np.linspace(0, 1, FADE, dtype=np.float32)[:, None]
        loop[-FADE:] = loop[-FADE:] * (1 - weight) + sound[start - FADE:start] * weight
        encode = ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-"]
        meter = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-af", "ebur128=framelog=quiet", "-f", "null", "-"], input=loop.tobytes(), capture_output=True).stderr.decode()
        level = float(meter.rsplit("I:", 1)[1].split()[0])
        loop *= 10 ** ((LOUDNESS - level) / 20)
        peak = float(np.abs(loop).max())
        if peak > 0.97:
            loop *= 0.97 / peak
        subprocess.run(encode + ["-c:a", "libvorbis", "-q:a", "3", "-map_metadata", "-1", str(OUT / f"{name}.ogg")], input=loop.tobytes(), check=True)
        print(f"{name}: from {start / RATE:.3f} s, {length / RATE:.4f} s, was {level:.1f} LUFS, peak {min(peak, 0.97):.2f}")


if __name__ == "__main__":
    main()
