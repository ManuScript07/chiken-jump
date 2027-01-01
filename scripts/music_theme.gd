class_name MusicTheme
extends Resource
## A seamless loop of whole bars that starts on the first beat.
## tools/build_music.py cuts the loops, SOURCES.md lists the originals.

const SWELL := 0.07
const FADE := 0.25

@export var stream: AudioStreamOggVorbis
@export_range(60.0, 200.0, 0.001) var tempo := 128.0
@export_range(1, 256) var beats := 128
@export var beats_per_phrase := 8
## The chords repeat after so many beats. Two themes with the same chords can
## change on any beat.
@export var beats_per_round := 32

func position(time: float) -> float:
	return time * tempo / 60.0

## Where this theme has the beat and the chord of another one.
func matching(beat: float) -> float:
	return fposmod(beat, beats_per_round) * 60.0 / tempo

## One on a beat. It swells shortly before, so that nothing jumps with it, and
## fades within a quarter of a second.
func pulse(time: float) -> float:
	var beat := fposmod(position(time), 1.0) * 60.0 / tempo
	return maxf(1.0 - smoothstep(0.0, FADE, beat), 1.0 - smoothstep(0.0, SWELL, 60.0 / tempo - beat))
