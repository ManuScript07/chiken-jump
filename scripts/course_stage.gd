class_name CourseStage
extends Resource

@export var installation: PackedScene
@export var start := Vector2(75,581)
@export_range(0.0,360.0,0.1) var start_angle_degrees := 0.0
@export var stars := PackedVector2Array()
@export var bombs: BombPattern
## Follow the outlined target; the other stars preview the rest of the route.
@export var ordered := false
@export var phase: StarPhaseModifier
## Fractional variation around the baseline speed.
@export_range(0.0, 0.85, 0.05) var speed_pulse := 0.0
@export_range(1.0, 12.0, 0.1) var pulse_period := 5.0
## Optional per-star horizontal travel, in projection coordinates. Missing entries stay still.
@export var star_travel := PackedFloat32Array()
@export_range(1.0,20.0,0.1) var star_period := 4.0
@export_range(0.0,60.0,0.1) var rotation_degrees_per_second := 30.0
## Zero leaves the disk turning in one direction.
@export_range(0.0,60.0,0.1) var reverse_interval := 0.0
## Horizontal travel from the center, in 3D world units.
@export_range(0.0,0.25,0.01) var disk_travel := 0.0
@export_range(2.0,30.0,0.1) var disk_period := 9.0
## Zero disables the stage countdown.
@export_range(0.0,180.0,1.0) var time_limit := 0.0

func rotation_at(elapsed: float) -> float:
	var speed := deg_to_rad(rotation_degrees_per_second)
	if speed_pulse > 0.0:
		speed *= 1.0 + speed_pulse * sin(TAU * elapsed / pulse_period)
	if reverse_interval > 0.0 and floori(elapsed / reverse_interval) % 2 == 1:
		return -speed
	return speed

func star_position(index: int, elapsed: float) -> Vector2:
	var point := stars[index]
	if index<star_travel.size():
		point.x += star_travel[index]*sin(elapsed*TAU/star_period)
	return point
