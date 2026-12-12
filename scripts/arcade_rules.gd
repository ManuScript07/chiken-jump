class_name ArcadeRules
extends Resource

@export var waves: Array[ArcadeWave]
@export_range(0.2, 3.0, 0.05, "suffix:s") var blend_time := 0.85
@export var hard_wall: Color
@export var hard_floor: Color
@export_range(0.0, 1.0, 0.05) var hard_tint := 0.55

@export_group("Hard")
@export_range(0.5, 5.0, 0.1, "suffix:s") var first_delay := 2.0
@export_range(0.7, 2.0, 0.05, "suffix:s") var warning_time := 1.1
@export_range(10.0, 180.0, 1.0, "suffix:s") var ramp_time := 60.0
## Start and end values during the ramp, in seconds and wall units per second.
@export var drop_interval := Vector2(4.4, 2.7)
@export var drop_speed := Vector2(340, 510)

func is_playable() -> bool:
	if waves.is_empty() or drop_interval.x <= 0 or drop_interval.y <= 0 or drop_speed.x <= 0 or drop_speed.y <= 0:
		return false
	for pattern in waves:
		if pattern == null or pattern.lanes.size() < 2 or pattern.lanes.size() > 4:
			return false
	return true

func wave(index: int) -> ArcadeWave:
	return waves[index % waves.size()]
