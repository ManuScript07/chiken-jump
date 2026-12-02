class_name MusicCues
extends Resource

# Onsets in seconds from the edited recording, in chronological order.
@export var beats := PackedFloat32Array()
@export var accents := PackedFloat32Array()
@export var beats_per_phrase := 8

func position(time: float) -> float:
	var index := beats.bsearch(time, false) - 1
	if index < 0 or beats.size() < 2:
		return 0.0
	var last := beats.size() - 1
	var following := beats[index + 1] if index < last else beats[index] + beats[last] - beats[last - 1]
	var fraction := clampf(inverse_lerp(beats[index], following, time), 0.0, 1.0)
	return index + fraction


func pulse(time: float) -> float:
	var index := accents.bsearch(time, false) - 1
	if index < 0:
		return 0.0
	return 1.0 - smoothstep(0.0, 0.25, time - accents[index])
