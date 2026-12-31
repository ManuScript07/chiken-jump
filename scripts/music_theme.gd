class_name MusicTheme
extends Resource
## A seamless loop of whole bars that starts on the first beat.
## tools/build_music.py cuts the loops, SOURCES.md lists the originals.

@export var stream: AudioStreamOggVorbis
@export_range(60.0, 200.0, 0.001) var tempo := 128.0
@export_range(1, 256) var beats := 128
@export var beats_per_phrase := 8

func position(time: float) -> float:
	return time * tempo / 60.0

## One on a beat, falling to zero within a quarter of a second.
func pulse(time: float) -> float:
	return 1.0 - smoothstep(0.0, 0.25, fposmod(position(time), 1.0) * 60.0 / tempo)
