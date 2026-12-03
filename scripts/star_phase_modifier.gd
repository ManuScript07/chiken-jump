class_name StarPhaseModifier
extends StarPhase

## Wave and star numbers start at one.
@export_range(1, 100, 1, "or_greater") var first_wave := 3
## Zero applies the modifier only to the first selected wave.
@export_range(0, 100, 1, "or_greater") var repeat_every := 2
@export var star_numbers := PackedInt32Array([2])

func applies_to_wave(wave_number: int) -> bool:
	var later := wave_number - first_wave
	return later == 0 or (later > 0 and repeat_every > 0 and later % repeat_every == 0)
