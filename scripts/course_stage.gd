class_name CourseStage
extends Resource

## STARS: collect every star. EGGS: carry the eggs to the nest one at a time.
## LANTERNS: reach every lantern before it goes out. BEAM: stay in a moving light.
enum Goal { STARS, EGGS, LANTERNS, BEAM }
const STAR_REACH := 26.0
const EGG_REACH := 34.0
const BEAM_RADIUS := 58.0
## The light rests at a corner for this part of the way to the next one.
const BEAM_REST := 0.3

@export var goal := Goal.STARS
@export var nest := Vector2(270, 520)
## Seconds to reach the next lantern.
@export_range(1.0, 20.0, 0.1) var fuse := 6.0
## Each second in the light gives a star. The stars array holds the corners of
## the path and star_period the time of one lap.
@export_range(1, 30) var beam_seconds := 8
@export var tide: TidePattern
@export var wind: WindPattern
## A transparent color keeps the room of the level.
@export var wall_color := Color.TRANSPARENT
@export var floor_color := Color.TRANSPARENT
@export var installation: PackedScene
@export var start := Vector2(75,581)
@export_range(0.0,360.0,0.1) var start_angle_degrees := 0.0
@export var stars := PackedVector2Array()
@export var bombs: BombPattern
## Follow the gold target; the other stars preview the rest of the route.
@export var ordered := false
@export var phase: StarPhaseModifier
## Fractional variation around the baseline speed.
@export_range(0.0, 0.85, 0.05) var speed_pulse := 0.0
@export_range(1.0, 12.0, 0.1) var pulse_period := 5.0
## Optional per-star horizontal travel, in projection coordinates. Missing entries stay still.
@export var star_travel := PackedFloat32Array()
@export_range(1.0,20.0,0.1) var star_period := 4.0
@export_range(0.0,60.0,0.1) var rotation_degrees_per_second := 30.0
## The disk swings to both sides of its start angle instead of turning.
@export_range(0.0, 90.0, 0.5, "degrees") var sway_degrees := 0.0
@export_range(4.0, 30.0, 0.1) var sway_period := 10.0
## Zero leaves the disk turning in one direction.
@export_range(0.0,60.0,0.1) var reverse_interval := 0.0
## Horizontal travel from the center, in 3D world units.
@export_range(0.0, 0.6, 0.01) var disk_travel := 0.0
## Travel toward the lamp and back, in the same units. Near the lamp all shadows grow.
@export_range(0.0, 1.0, 0.01) var disk_depth := 0.0
@export_range(2.0,30.0,0.1) var disk_period := 9.0
## Zero disables the stage countdown.
@export_range(0.0,180.0,1.0) var time_limit := 0.0
## The countdown of the stage before goes on and gains these seconds.
@export var keeps_clock := false

## On its way to the lamp the disk keeps the middle of its shadow in place.
func disk_offset_at(seconds: float) -> Vector3:
	if disk_travel == 0.0 and disk_depth == 0.0:
		return Vector3.ZERO
	return (Vector3.RIGHT * disk_travel + LevelDesign.TO_LAMP * disk_depth) * sin(seconds * TAU / disk_period)

static func reach(kind: Goal) -> float:
	match kind:
		Goal.EGGS: return EGG_REACH
		Goal.BEAM: return BEAM_RADIUS
	return STAR_REACH

## Everything to touch, in order. An egg is followed by the nest.
func route() -> PackedVector2Array:
	var points := PackedVector2Array()
	match goal:
		Goal.EGGS:
			for egg in stars:
				points.append(egg)
				points.append(nest)
		Goal.BEAM:
			points.resize(beam_seconds)
			points.fill(stars[0])
		_:
			points = stars.duplicate()
	return points

func reward() -> int:
	return beam_seconds if goal == Goal.BEAM else stars.size()

func clock() -> float:
	return fuse if goal == Goal.LANTERNS else time_limit

func beam_position(elapsed: float) -> Vector2:
	var count := stars.size()
	var lap := fposmod(elapsed / star_period, 1.0) * count
	var i := int(lap) % count
	return stars[i].lerp(stars[(i + 1) % count], smoothstep(BEAM_REST, 1.0, lap - floorf(lap)))

func rotation_at(elapsed: float) -> float:
	if sway_degrees > 0.0:
		var pace := TAU / sway_period
		return deg_to_rad(sway_degrees) * pace * cos(pace * elapsed)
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
