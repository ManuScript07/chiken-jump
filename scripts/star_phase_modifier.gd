class_name StarPhaseModifier
extends Resource

## Wave and star numbers start at one.
@export_range(1, 100, 1, "or_greater") var first_wave := 3
## Zero applies the modifier only to the first selected wave.
@export_range(0, 100, 1, "or_greater") var repeat_every := 2
@export var star_numbers := PackedInt32Array([2])
@export_range(0.1, 15.0, 0.05, "or_greater", "suffix:s") var visible_time := 2.4
@export_range(0.1, 15.0, 0.05, "or_greater", "suffix:s") var translucent_time := 1.0
@export_range(0.0, 3.0, 0.01, "suffix:s") var fade_time := 0.2
@export_range(0.15, 0.75, 0.01) var translucent_opacity := 0.36

func applies_to_wave(wave_number: int) -> bool:
	var later := wave_number - first_wave
	return later == 0 or (later > 0 and repeat_every > 0 and later % repeat_every == 0)

func is_collectible(age: float) -> bool:
	return _phase_time(age) < visible_time

func opacity_at(age: float) -> float:
	var phase := _phase_time(age)
	var translucent_start := visible_time + fade_time
	var fade_in_start := translucent_start + translucent_time
	if phase < visible_time:
		return 1.0
	if phase < translucent_start:
		return lerpf(1.0, translucent_opacity, smoothstep(visible_time, translucent_start, phase))
	if phase < fade_in_start:
		return translucent_opacity
	return lerpf(translucent_opacity, 1.0, smoothstep(fade_in_start, fade_in_start + fade_time, phase))

func _phase_time(age: float) -> float:
	return fposmod(maxf(0.0, age), visible_time + translucent_time + 2.0 * fade_time)
