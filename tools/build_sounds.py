#!/usr/bin/env python3
"""Synthesizes the short sounds that belong to this project. Needs numpy.

The tones come from one pentatonic scale, so they fit under any theme.
"""
import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"


def envelope(count, attack, decay):
    t = np.arange(count) / RATE
    return np.minimum(1, t / attack) * np.exp(-t / decay)


def tone(pitch, seconds, decay, attack=0.003, bright=0.35, glide=1.0):
    """A soft mallet: a sine with a quiet octave and a short bright attack."""
    count = int(seconds * RATE)
    t = np.arange(count) / RATE
    frequency = pitch * glide ** (t / seconds)
    phase = 2 * np.pi * np.cumsum(frequency) / RATE
    body = np.sin(phase) * envelope(count, attack, decay)
    body += bright * np.sin(2 * phase) * envelope(count, attack, decay * 0.5)
    body += bright * 0.4 * np.sin(4 * phase) * envelope(count, attack, decay * 0.18)
    return body


def mix(parts, seconds):
    total = np.zeros(int(seconds * RATE))
    for start, level, sound in parts:
        first = int(start * RATE)
        end = min(len(total), first + len(sound))
        total[first:end] += level * sound[:end - first]
    return total


def save(name, sound, peak):
    fade = int(0.012 * RATE)
    sound[-fade:] *= np.linspace(1, 0, fade)
    data = (sound / np.abs(sound).max() * peak * 32767).astype("<i2")
    with wave.open(str(OUT / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(data.tobytes())
    print(name, f"{len(sound) / RATE:.2f} s")


def main():
    d5, e5, g5, a5, b5, d6, g6 = 587.33, 659.26, 783.99, 880.0, 987.77, 1174.66, 1567.98
    save("coin", mix([(0, 0.8, tone(b5, 0.3, 0.05)), (0.07, 1, tone(g6, 0.33, 0.10))], 0.40), 0.55)
    notes = [(0, d5), (0.09, g5), (0.18, b5), (0.27, d6), (0.40, g6)]
    chord = [(0.40, 0.5, tone(p, 0.9, 0.26)) for p in (g5, b5, d6)]
    save("win", mix([(s, 0.75, tone(p, 0.7, 0.16)) for s, p in notes] + chord, 1.30), 0.6)
    save("deny", mix([(0, 1, tone(196.0, 0.16, 0.045, bright=0.5, glide=0.8)), (0.10, 0.9, tone(164.8, 0.2, 0.05, bright=0.5, glide=0.8))], 0.30), 0.55)
    save("egg", mix([(0, 0.7, tone(g5, 0.2, 0.05, glide=1.12)), (0.06, 1, tone(d6, 0.25, 0.07, bright=0.2))], 0.31), 0.5)
    save("fade", mix([(0, 1, tone(d6, 0.3, 0.09, bright=0.15, glide=0.75)), (0.11, 0.7, tone(b5, 0.3, 0.08, bright=0.12, glide=0.75)), (0.22, 0.45, tone(g5, 0.35, 0.08, bright=0.1, glide=0.75))], 0.55), 0.45)
    save("jump", tone(330.0, 0.13, 0.05, attack=0.006, bright=0.12, glide=1.9), 0.5)


if __name__ == "__main__":
    main()
