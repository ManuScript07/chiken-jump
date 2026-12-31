"""The tense version of the main theme for hard mode.

It plays the groove of the original faster, lays a driving bass, a dark
arpeggio and more drums over it and brings the melody back in the second half.
Every eight bars walk through the same chords as the main loop, so the game can
change between the two versions on any beat.
"""
import numpy as np

RATE = 44100
TEMPO = 140
BARS = 32
STEPS = 16  # In a bar.
# Roots of the original, two bars each: F, B flat, E flat, C.
ROOTS = [41, 46, 39, 48]
# The groove without the melody leaves room for a minor chord.
MINOR = [(0, 3, 7), (0, 3, 7), (0, 4, 7), (0, 4, 7)]
ARPEGGIO = [0, 2, 1, 2, 0, 1, 2, 1, 0, 2, 1, 2, 1, 0, 2, 1]
SIXTEENTH = 240 / TEMPO / STEPS
noise = np.random.default_rng(7)


def pitch(note):
    return 440 * 2 ** ((note - 69) / 12)


def saw(note, seconds, bright, decay, detune=0.0):
    """A sawtooth whose upper harmonics fade first, like a closing filter."""
    t = np.arange(round(seconds * RATE)) / RATE
    base = pitch(note + detune)
    cutoff = 120 + bright * np.exp(-t / decay)
    sound = np.zeros_like(t)
    for k in range(1, min(48, int(9000 / base)) + 1):
        sound += np.sin(2 * np.pi * k * base * t) / k * np.exp(-((k * base / cutoff) ** 2) * 0.5)
    edge = np.minimum(1, np.minimum(t / 0.003, (seconds - t) / 0.012))
    return sound * np.clip(edge, 0, 1)


def band(sound, low, high):
    spectrum = np.fft.rfft(sound)
    f = np.fft.rfftfreq(len(sound), 1 / RATE)
    spectrum *= 1 / (1 + (low / np.maximum(f, 1)) ** 6) / (1 + (f / high) ** 6)
    return np.fft.irfft(spectrum, len(sound))


def hit(seconds, decay, low, high):
    t = np.arange(round(seconds * RATE)) / RATE
    sound = band(noise.standard_normal(len(t)), low, high) * np.exp(-t / decay)
    return sound / np.abs(sound).max()


class Track:
    """A loop that wraps: a tail over the end sounds at the beginning."""

    def __init__(self):
        self.sound = np.zeros((round(BARS * 240 / TEMPO * RATE), 2))

    def add(self, bar, step, sound, gain, pan=0.0):
        start = round((bar * STEPS + step) * SIXTEENTH * RATE)
        places = (start + np.arange(len(sound))) % len(self.sound)
        self.sound[places, 0] += sound * gain * np.sqrt(0.5 * (1 - pan))
        self.sound[places, 1] += sound * gain * np.sqrt(0.5 * (1 + pan))

    def echo(self, steps, gain):
        shift = round(steps * SIXTEENTH * RATE)
        self.sound += gain * np.roll(self.sound, shift, 0)[:, ::-1] + gain ** 2 * np.roll(self.sound, 2 * shift, 0)


def duck(depth, release):
    """Room for the kick on every beat."""
    count = round(BARS * 240 / TEMPO * RATE)
    age = np.mod(np.arange(count) / RATE, 60 / TEMPO)
    return (1 - depth * np.exp(-age / release))[:, None]


def bass():
    track = Track()
    for bar in range(BARS):
        root = ROOTS[bar // 2 % 4]
        # The filter opens through the first half and stays open in the second.
        opened = 0.35 + 0.65 * min(1.0, bar / 12)
        for step in range(STEPS):
            octave = 12 if step % 4 == 2 or (step == 15 and bar % 2) else 0
            for side in (-1, 1):
                track.add(bar, step, saw(root + octave, SIXTEENTH * 0.86, 700 + 3300 * opened, 0.06, side * 0.05), 0.17, side * 0.35)
    return track.sound * duck(0.8, 0.075)


def arpeggio():
    track = Track()
    for bar in range(16):
        part = bar // 2 % 4
        loud = 0.55 + 0.45 * (bar % 8) / 7
        for step in range(STEPS):
            note = ROOTS[part] + 24 + MINOR[part][ARPEGGIO[step]] + (12 if step % 8 >= 6 else 0)
            track.add(bar, step, saw(note, SIXTEENTH * 1.5, 2400 + 4600 * loud, 0.06), 0.24 * loud, 0.5 if step % 2 else -0.5)
    # Behind the melody only roots and fifths, they suit every chord.
    for bar in range(16, BARS):
        root = ROOTS[bar // 2 % 4]
        for step in range(0, STEPS, 2):
            track.add(bar, step, saw(root + 24 + (7 if step % 8 == 6 else 0), SIXTEENTH * 1.4, 4200, 0.05), 0.15, 0.4 if step % 4 else -0.4)
    track.echo(3, 0.35)
    return track.sound * duck(0.55, 0.06)


def alarm():
    """The fifth and the half tone above it, the oldest sign of danger."""
    track = Track()
    for bar in (4, 5, 6, 7, 12, 13, 14, 15):
        root = ROOTS[bar // 2 % 4] + 36
        for step in range(0, STEPS, 2):
            note = root + (8 if step % 8 >= 4 else 7)
            track.add(bar, step, saw(note, SIXTEENTH * 1.2, 3600, 0.08), 0.07 + 0.05 * (bar % 4) / 3, 0.0)
    track.echo(3, 0.3)
    return track.sound * duck(0.5, 0.05)


def drums():
    track = Track()
    closed = [hit(0.05, 0.011, 7000, 15000) for _ in range(6)]
    ringing = hit(0.20, 0.055, 6000, 14000)
    clap = hit(0.22, 0.05, 900, 7000)
    for bar in range(BARS):
        for step in range(STEPS):
            track.add(bar, step, closed[(bar * 5 + step) % 6], (0.24 if step % 4 else 0.15) * (1.0 + 0.35 * (step % 2)), 0.3 * (-1) ** step)
        for beat in range(4):
            track.add(bar, beat * 4 + 2, ringing, 0.24)
            if beat % 2:
                track.add(bar, beat * 4, clap, 0.36)
    # A roll and a rush of air lead into every section.
    for end in (8, 16, 24, 32):
        for i in range(24):
            step = 8 + i / 3 if i < 12 else 12 + (i - 12) / 3
            track.add(end - 1, step, clap[:round(0.09 * RATE)], 0.08 + 0.22 * i / 23)
        length = round(2 * 240 / TEMPO * RATE)
        ramp = np.linspace(0, 1, length)
        rush = band(noise.standard_normal(length), 500, 3500) * (1 - ramp) + band(noise.standard_normal(length), 3000, 12000) * ramp
        fall = np.minimum(1, (1 - ramp) / 0.01)
        track.add(end - 2, 0, rush / np.abs(rush).max() * ramp ** 2.2 * fall, 0.34)
    return track.sound


def mix(original):
    """The original at the new tempo: 16 bars of groove, 16 bars of melody."""
    song = original * 0.80 + bass() + arpeggio() + alarm() + drums()
    return np.tanh(song * 1.15) / np.tanh(1.15)
