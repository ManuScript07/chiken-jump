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
var current_wave: ArcadeWave
var current_shape: ArcadeFormation
var _order: ArcadeOrder
var _hard := false
var _volley := 0
var section := 0
var anchors := PackedVector2Array()
var _wave_age := 0.0
var _hard_elapsed := 0.0
var _hard_beats := 0.0
var _until_drop := 0.0

func _init(profile: ArcadeRules, order: ArcadeOrder) -> void:
	rules = profile
	_order = order
	_order.begin(rules)
	_until_drop = rules.first_delay

func build_wave(index: int, polygons: Array[PackedVector2Array], player: Vector2, previous: PackedVector2Array) -> PackedVector2Array:
	_wave_age = 0.0
	if index == 0:
		current_wave = null
		anchors = rules.openings[_order.openings.take()].duplicate()
	else:
		current_wave = rules.waves[_order.waves.take()]
		anchors = build_pattern(current_wave.lanes, polygons, player, previous)
	return anchors

func protect_route(pattern: BombPattern) -> BombPattern:
	var safe := pattern.duplicate() as BombPattern
	safe.opening_lanes = PackedFloat32Array() if current_wave != null and current_wave.delayed_threat else _safe_lanes(pattern.opening_lanes)
	safe.surprise_lanes = _safe_lanes(pattern.surprise_lanes)
	return safe

func _safe_lanes(lanes: PackedFloat32Array) -> PackedFloat32Array:
	var safe := PackedFloat32Array()
	for x in lanes:
		var blocked := false
		for i in anchors.size():
			var travel := absf(current_wave.travel.x) if current_wave != null and current_wave.moving_star == i + 1 else 0.0
			if absf(x - anchors[i].x) < LANE_GAP + travel:
				blocked = true
				break
		if not blocked:
			safe.append(x)
	return safe

func move_goals(session: RunSession, polygons: Array[PackedVector2Array], delta: float) -> void:
	if session.awaiting_wave or (session.wave_index == 0 and section == 0):
		return
	var wave := current_wave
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

func enter_hard(field: ShadowField) -> void:
	_hard = true
	field.arcade_rig.duration = rules.hard_morph_time
	field.acceleration = rules.hard_acceleration
	field.speed_limit = rules.hard_speed_limit
	advance_formation(0, field.arcade_rig)
	field.set_rotation_target(rotation_target(0))

func advance_formation(phase: int, rig: ArcadeRig) -> bool:
	if not _hard and phase < BEATS:
		return false
	if phase % BEATS != 0:
		if current_shape.countermove != null and phase % BEATS == current_shape.switch_beat:
			rig.transition(current_shape.countermove)
		return false
	section += 1
	if _hard:
		current_shape = rules.hard_formations[_order.hard.take()]
	else:
		current_shape = rules.formations[_order.formations.take()]
	rig.transition(current_shape)
	return true

func color_room(room: DiskDiorama) -> void:
	var wall := current_shape.wall_color
	var floor_color := current_shape.floor_color
	if _hard:
		wall = wall.lerp(rules.hard_wall, rules.hard_tint)
		floor_color = floor_color.lerp(rules.hard_floor, rules.hard_tint)
	room.blend_room_colors(wall, floor_color, rules.blend_time)

func rotation_phase(elapsed: float) -> int:
	if _hard:
		return floori(_hard_beats)
	return floori(elapsed / rules.beat_time)

func rotation_target(phase: int) -> float:
	var speeds := rules.opening_speeds if current_shape == null else current_shape.speeds
	var speed := speeds[phase % BEATS]
	var gain := rules.pace_gain * minf(1.0, phase * rules.beat_time / 30.0)
	if _hard:
		gain = rules.pace_gain + _intensity() * rules.hard_gain
	return signf(speed) * minf(absf(speed) + gain, rules.hard_speed_limit if _hard else rules.speed_limit)

func _intensity() -> float:
	return clampf(_hard_elapsed / rules.ramp_time, 0.0, 1.0)

func advance_hard(delta: float, player: SquarePlayer, field: BombField) -> void:
	_hard_elapsed += delta
	var intensity := _intensity()
	_hard_beats += delta / lerpf(rules.hard_beat_time.x, rules.hard_beat_time.y, intensity)
	_until_drop -= delta
	if _until_drop > 0.0 or not field.active.is_empty():
		return
	_until_drop = RETRY_DELAY
	if player.position.y < DROP_TOP + DODGE_DISTANCE or not _has_exit(player):
		return
	_until_drop = lerpf(rules.drop_interval.x, rules.drop_interval.y, intensity)
	var speed := lerpf(rules.drop_speed.x, rules.drop_speed.y, intensity)
	var warning := lerpf(rules.warning_time.x, rules.warning_time.y, intensity)
	var count := 1 if _volley == 0 else rules.volleys[(_volley - 1) % rules.volleys.size()]
	var paths := ArcadeVolley.lanes(player.position.x, count, rules.lane_spacing, _volley % 2 == 0)
	_volley += 1
	for i in paths.size():
		var delay := warning + (rules.gate_delay if i == 0 and count == 3 else 0.0)
		field.spawn_drop(Vector2(paths[i].x, DROP_TOP), paths[i].y, delay, speed)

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
