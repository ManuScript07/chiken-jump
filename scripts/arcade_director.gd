class_name ArcadeDirector
extends WaveDirector

const DROP_TOP := 224.0
const RETRY_DELAY := 0.2
const DODGE_DISTANCE := 56.0
const MIN_HARD_SPEED := 0.38

var rules: ArcadeRules
var _hard_elapsed := 0.0
var _until_drop := 0.0

func _init(profile: ArcadeRules) -> void:
	rules = profile
	_until_drop = rules.first_delay

func build_wave(index: int, polygons: Array[PackedVector2Array], player: Vector2, previous: PackedVector2Array) -> PackedVector2Array:
	if index == 0:
		return super.build_wave(index, polygons, player, previous)
	return build_pattern(rules.wave(index - 1).lanes, polygons, player, previous)

func color_wave(room: DiskDiorama, mode: RunMode, session: RunSession) -> void:
	var wall := mode.wall_color
	var floor_color := mode.floor_color
	if session.wave_index > 0:
		var wave := rules.wave(session.wave_index - 1)
		wall = wave.wall_color
		floor_color = wave.floor_color
	if session.hard:
		wall = wall.lerp(rules.hard_wall, rules.hard_tint)
		floor_color = floor_color.lerp(rules.hard_floor, rules.hard_tint)
	room.blend_room_colors(wall, floor_color, rules.blend_time)

func rotation_target(phase: int) -> float:
	var speed := super.rotation_target(phase)
	if _hard_elapsed <= 0.0:
		return speed
	return signf(speed) * maxf(absf(speed), lerpf(MIN_HARD_SPEED, MAX_ROTATION_SPEED, _intensity()))

func _intensity() -> float:
	return clampf(_hard_elapsed / rules.ramp_time, 0.0, 1.0)

func advance_hard(delta: float, player: SquarePlayer, field: BombField) -> WallBomb:
	_hard_elapsed += delta
	_until_drop -= delta
	if _until_drop > 0.0 or not field.active.is_empty():
		return null
	_until_drop = RETRY_DELAY
	if player.position.y < DROP_TOP + DODGE_DISTANCE or not _has_exit(player):
		return null
	var intensity := _intensity()
	_until_drop = lerpf(rules.drop_interval.x, rules.drop_interval.y, intensity)
	var speed := lerpf(rules.drop_speed.x, rules.drop_speed.y, intensity)
	var x := clampf(player.position.x, 26.0, LevelDesign.WALL_ORIGIN.x * 2.0 - 26.0)
	return field.spawn_drop(Vector2(x, DROP_TOP), rules.warning_time, speed)

func _has_exit(player: SquarePlayer) -> bool:
	var base := player.shadow_field.base_polygon
	for direction: float in [-1.0, 1.0]:
		var step := Vector2.RIGHT * DODGE_DISTANCE * direction
		var destination := player.position + step
		if not Geometry2D.is_point_in_polygon(Vector2(destination.x, LevelDesign.WALL_ORIGIN.y + 2.0), base):
			continue
		if not player.test_move(player.global_transform, step):
			return true
	return false
