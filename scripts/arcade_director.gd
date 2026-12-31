class_name ArcadeDirector
extends WaveDirector

const DROP_TOP := 224.0
const RETRY_DELAY := 0.2
const DODGE_DISTANCE := 56.0
const BEATS := 3
const LANE_GAP := 48.0
const GOAL_CLEARANCE := 32.0
const GOAL_REACH := 99.0
## Two stars that seek a dry place keep this distance.
const GOAL_GAP := 58.0
const DRY_MARGIN := 12.0
const DRY_STEP := 18.0
## How much of the own colours of a mode stays in every formation.
const MOOD := 0.6

var rules: ArcadeRules
var current_wave: ArcadeWave
var current_shape: ArcadeFormation
var _order: ArcadeOrder
var _hard := false
var _volley := 0
var section := 0
## The water of the current formation, until it is gone.
var tide: TidePattern
var tide_time := 0.0
var _section_start := 0
var anchors := PackedVector2Array()
var _wave_age := 0.0
var _hard_elapsed := 0.0
var _hard_beats := 0.0
var _until_drop := 0.0
## A mode with an own mood paints the rooms of the formations over.
var mood: CourseCard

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
		if tide != null and tide_time > tide.calm - tide.warning:
			_seek_dry_place(i, session, polygons, delta)
		var point := anchors[i]
		if wave != null and wave.moving_star == i + 1:
			var swing := sin(TAU * _wave_age / wave.period)
			point += wave.travel * Vector2(swing, -swing * swing)
			point.x = clampf(point.x, 34.0, LevelDesign.WALL_ORIGIN.x * 2.0 - 34.0)
		# A changing silhouette can bury a goal or leave it above jump height.
		# Keep its authored position inside this band and ease across ledges.
		var top := minf(LevelDesign.top_at(point.x, polygons), _waterline())
		var height := clampf(point.y, top - GOAL_REACH, top - GOAL_CLEARANCE)
		point.y = move_toward(session.targets[i].y, height, rules.goal_speed * delta)
		session.targets[i] = point

## Stars float to the closest shadow above the water and show the way there.
func _seek_dry_place(index: int, session: RunSession, polygons: Array[PackedVector2Array], delta: float) -> void:
	var x := anchors[index].x
	var goal := _dry_place(x, polygons)
	var next := move_toward(x, goal, rules.goal_speed * delta)
	for i in anchors.size():
		if i != index and not session.collected[i] and absf(anchors[i].x - next) < GOAL_GAP and absf(anchors[i].x - next) < absf(anchors[i].x - x):
			return
	anchors[index].x = next

func _dry_place(x: float, polygons: Array[PackedVector2Array]) -> float:
	var dry := LevelDesign.WALL_ORIGIN.y - tide.height - DRY_MARGIN
	var offset := 0.0
	while offset < LevelDesign.WALL_ORIGIN.x * 2.0:
		for place: float in [x + offset, x - offset]:
			if place > 40.0 and place < LevelDesign.WALL_ORIGIN.x * 2.0 - 40.0 and LevelDesign.top_at(place, polygons) < dry:
				return place
		offset += DRY_STEP
	return x

func enter_hard(field: ShadowField) -> void:
	_hard = true
	_drain()
	field.arcade_rig.duration = rules.hard_morph_time
	field.acceleration = rules.hard_acceleration
	field.speed_limit = rules.hard_speed_limit
	_begin_section(0, field.arcade_rig)
	field.set_rotation_target(rotation_target(0))

func advance_formation(phase: int, rig: ArcadeRig) -> bool:
	var beat := phase - _section_start
	# Nobody has to look for a new way while the water is up. A tide that is still
	# waiting for the toys, because the hero stands in their way, is skipped.
	if beat < (BEATS if current_shape == null else current_shape.beats) or (tide != null and tide_time > 0.0):
		if current_shape != null and current_shape.countermove != null and beat == current_shape.switch_beat:
			rig.transition(current_shape.countermove, rotation_target(phase))
		return false
	_begin_section(phase, rig)
	return true

func _begin_section(phase: int, rig: ArcadeRig) -> void:
	section += 1
	_section_start = phase
	if _hard:
		current_shape = rules.hard_formations[_order.hard.take()]
	else:
		current_shape = rules.formations[_order.formations.take()]
	rig.transition(current_shape, rotation_target(phase))
	if not _hard:
		tide = current_shape.tide
		tide_time = 0.0

func advance_tide(delta: float, settled: bool) -> void:
	if tide == null or (tide_time == 0.0 and not settled):
		return
	tide_time += delta
	if tide_time >= tide.period():
		tide = null

## Hard mode sends the water back at once, from the level it has reached.
func _drain() -> void:
	if tide == null:
		return
	var level := tide.level_at(tide_time)
	if level <= 0.0:
		tide = null
		return
	var ebb := tide.calm + tide.rise + tide.high
	if tide_time < tide.calm + tide.rise:
		tide_time = ebb + tide.fall * (1.0 - (tide_time - tide.calm) / tide.rise)
	else:
		tide_time = maxf(tide_time, ebb)

func _waterline() -> float:
	return LevelDesign.WALL_ORIGIN.y if tide == null else tide.surface_at(tide_time)

func color_room(room: DiskDiorama) -> void:
	var wall := current_shape.wall_color
	var floor_color := current_shape.floor_color
	if mood != null:
		wall = wall.lerp(mood.wall_color, MOOD)
		floor_color = floor_color.lerp(mood.floor_color, MOOD)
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
	var speed := speeds[(phase - _section_start) % BEATS]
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
