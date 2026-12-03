class_name TimedSpawn
extends Marker2D

enum Kind { STAR, BOMB }
enum Motion { ONCE, LOOP, PING_PONG }

@export var kind := Kind.STAR
@export_range(0.0, 600.0, 0.05, "or_greater", "suffix:s") var spawn_time := 0.0
@export_range(0.0, 60.0, 0.05, "or_greater", "suffix:s") var random_delay := 0.0
## Zero keeps the object active until it is collected, hit, or the run ends.
@export_range(0.0, 600.0, 0.05, "or_greater", "suffix:s") var lifetime := 0.0
@export var path: Path2D
@export_range(0.1, 120.0, 0.05, "or_greater", "suffix:s") var travel_time := 2.5
@export var motion := Motion.PING_PONG
## Optional cycle of visible and translucent phases for a star.
@export var star_phase: StarPhase

func point_at(age: float) -> Vector2:
	if path == null or path.curve == null or path.curve.point_count < 2:
		return position
	var progress := age / maxf(travel_time, 0.1)
	match motion:
		Motion.LOOP:
			progress = fposmod(progress, 1.0)
		Motion.PING_PONG:
			progress = pingpong(progress, 1.0)
		_:
			progress = clampf(progress, 0.0, 1.0)
	var point := path.curve.sample_baked(progress * path.curve.get_baked_length(), true)
	return (get_parent() as Node2D).to_local(path.to_global(point))
