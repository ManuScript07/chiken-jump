class_name ArcadeDirector
extends WaveDirector

const DROP_TOP := 224.0
const RETRY_DELAY := 0.2
const DODGE_DISTANCE := 56.0
const BEATS := 3
const LANE_GAP := 48.0
const GOAL_CLEARANCE := 32.0
const GOAL_REACH := 99.0

var rules: ArcadeRules
var section := 0
var anchors := PackedVector2Array()
var _wave_age := 0.0
var _hard_elapsed := 0.0
var _until_drop := 0.0

func _init(profile: ArcadeRules) -> void:
	rules = profile
	_until_drop = rules.first_delay

func build_wave(index: int, polygons: Array[PackedVector2Array], player: Vector2, previous: PackedVector2Array) -> PackedVector2Array:
	_wave_age = 0.0
	if index == 0:
		anchors = super.build_wave(index, polygons, player, previous)
	else:
		anchors = build_pattern(rules.wave(index - 1).lanes, polygons, player, previous)
	return anchors

func protect_route(pattern: BombPattern, wave_index: int) -> BombPattern:
	var wave := rules.wave(wave_index - 1) if wave_index > 0 else null
	var safe := pattern.duplicate() as BombPattern
	safe.opening_lanes = PackedFloat32Array() if wave != null and wave.delayed_threat else _safe_lanes(pattern.opening_lanes, wave)
	safe.surprise_lanes = _safe_lanes(pattern.surprise_lanes, wave)
	return safe

func _safe_lanes(lanes: PackedFloat32Array, wave: ArcadeWave) -> PackedFloat32Array:
	var safe := PackedFloat32Array()
	for x in lanes:
		var blocked := false
		for i in anchors.size():
			var travel := absf(wave.travel.x) if wave != null and wave.moving_star == i + 1 else 0.0
			if absf(x - anchors[i].x) < LANE_GAP + travel:
				blocked = true
				break
		if not blocked:
			safe.append(x)
	return safe

func move_goals(session: RunSession, polygons: Array[PackedVector2Array], delta: float) -> void:
	if session.awaiting_wave or (session.wave_index == 0 and section == 0):
		return
	var wave := rules.wave(session.wave_index - 1) if session.wave_index > 0 else null
	_wave_age += delta
	for i in anchors.size():
		if session.collected[i]:
			continue
		var point := anchors[i]
		if wave != null and wave.moving_star == i + 1:
			var swing := sin(TAU * _wave_age / wave.period)
			point += wave.travel * Vector2(swing, -swing * swing)
			point.x = clampf(point.x, 34.0, LevelDesign.WALL_ORIGIN.x * 2.0 - 34.0)
		# A changing silhouette can bury a goal or leave it above jump height.
		# Keep its authored position inside this band and ease across ledges.
		var top := LevelDesign.top_at(point.x, polygons)
		var height := clampf(point.y, top - GOAL_REACH, top - GOAL_CLEARANCE)
		point.y = move_toward(session.targets[i].y, height, rules.goal_speed * delta)
		session.targets[i] = point

func advance_formation(phase: int, rig: ArcadeRig) -> bool:
	var next := floori(float(phase) / BEATS)
	if next == 0:
		return false
	var shape := rules.formation(next - 1)
	if section == next:
		if shape.countermove != null and phase % BEATS == shape.switch_beat:
			rig.transition(shape.countermove)
		return false
	section = next
	rig.transition(shape)
	return true

func color_room(room: DiskDiorama, mode: RunMode, session: RunSession) -> void:
	var wall := mode.wall_color
	var floor_color := mode.floor_color
	if section > 0:
		var shape := rules.formation(section - 1)
		wall = shape.wall_color
		floor_color = shape.floor_color
	if session.hard:
		wall = wall.lerp(rules.hard_wall, rules.hard_tint)
		floor_color = floor_color.lerp(rules.hard_floor, rules.hard_tint)
	room.blend_room_colors(wall, floor_color, rules.blend_time)

func rotation_phase(elapsed: float) -> int:
	return floori(elapsed / rules.beat_time)

func rotation_target(phase: int) -> float:
	var index := floori(float(phase) / BEATS) - 1
	var speeds := rules.opening_speeds if index < 0 else rules.formation(index).speeds
	var speed := speeds[phase % BEATS]
	var gain := rules.pace_gain * minf(1.0, phase * rules.beat_time / 30.0) + _intensity() * rules.hard_gain
	return signf(speed) * minf(absf(speed) + gain, rules.speed_limit)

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
