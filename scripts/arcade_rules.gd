class_name ArcadeRules
extends Resource

@export var openings: Array[PackedVector2Array]
@export var waves: Array[ArcadeWave]
@export var formations: Array[ArcadeFormation]
@export_range(-180, 180, 0.1, "degrees") var start_angle := 10.3
@export var opening_speeds := Vector3(0.38, 0.66, 0.42)
@export_range(0, 0.3, 0.01) var pace_gain := 0.09
@export_range(0, 0.3, 0.01) var hard_gain := 0.14
@export_range(30, 240, 1) var goal_speed := 138.0
@export_range(1.0, 5.0, 0.1, "suffix:s") var beat_time := 2.0
@export_range(0.5, 3.0, 0.05, "suffix:s") var morph_time := 1.25
@export_range(0.3, 2.0, 0.05) var acceleration := 0.95
@export_range(0.5, 1.2, 0.01) var speed_limit := 0.94
@export_range(0.2, 3.0, 0.05, "suffix:s") var blend_time := 0.85
@export var hard_wall: Color
@export var hard_floor: Color
@export_range(0.0, 1.0, 0.05) var hard_tint := 0.55

@export_group("Hard")
@export var hard_formations: Array[ArcadeFormation]
@export var hard_beat_time := Vector2(1.2, 0.95)
@export_range(0.5, 1.5, 0.05, "suffix:s") var hard_morph_time := 0.85
@export_range(0.5, 1.3, 0.01) var hard_speed_limit := 1.08
@export_range(0.5, 3.0, 0.05) var hard_acceleration := 1.65
@export_range(0.5, 5.0, 0.1, "suffix:s") var first_delay := 0.7
@export_range(10.0, 180.0, 1.0, "suffix:s") var ramp_time := 40.0
## After the single opening shot, alternate pairs and staggered gates.
@export var volleys := PackedInt32Array([2, 3, 2, 3, 3])
@export_range(110, 150) var lane_spacing := 124.0
@export_range(0.1, 0.4, 0.01, "suffix:s") var gate_delay := 0.19
## Start and end values during the ramp, in seconds and wall units per second.
@export var warning_time := Vector2(0.58, 0.46)
@export var drop_interval := Vector2(1.85, 1.3)
@export var drop_speed := Vector2(445, 605)

func is_playable() -> bool:
	if formations.is_empty() or beat_time <= 0 or morph_time <= 0 or acceleration <= 0 or speed_limit <= 0:
		return false
	if hard_formations.is_empty() or hard_morph_time <= 0 or ramp_time <= 0:
		return false
	if minf(hard_beat_time.x, hard_beat_time.y) < hard_morph_time or volleys.is_empty() or openings.is_empty():
		return false
	for count in volleys:
		if count < 1 or count > 3:
			return false
	for opening in openings:
		if opening.size() < 2 or opening.size() > 4:
			return false
	if minf(warning_time.x, warning_time.y) < WallBomb.ARM_TIME or lane_spacing < 110.0:
		return false
	for shape in formations:
		if shape != null and shape.tide != null and (shape.countermove != null or shape.tide.calm < shape.tide.warning or shape.beats * beat_time < morph_time + shape.tide.period()):
			return false
	for shape in hard_formations:
		if shape != null and shape.tide != null:
			return false
	for shape in formations + hard_formations:
		if shape == null or not shape.is_valid() or (shape.countermove != null and not shape.countermove.is_valid()):
			return false
	if waves.is_empty() or drop_interval.x <= 0 or drop_interval.y <= 0 or drop_speed.x <= 0 or drop_speed.y <= 0:
		return false
	for pattern in waves:
		if pattern == null or pattern.lanes.size() < 2 or pattern.lanes.size() > 4 or pattern.period <= 0:
			return false
	return true
