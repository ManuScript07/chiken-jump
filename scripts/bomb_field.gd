class_name BombField
extends Node3D

signal fades_finished
signal drop_landed(point: Vector2)

enum Retirement { LIVE, SHRINK_ON_RESULT, FADE_ON_RESULT }

const BOMB := preload("res://scenes/bomb.tscn")
const HOVER_HEIGHT := 58.0
const PLAYER_GAP := 118.0
const TARGET_GAP := 78.0
const BOMB_GAP := 96.0
const SPAWN_RETRY := 0.8

var active: Array[WallBomb] = []
var wall_camera: Camera3D
var _departing: Dictionary[WallBomb, Tween] = {}
var _pattern: BombPattern
var _opening_pending := false
var _surprise_remaining := -1.0
var _random := RandomNumberGenerator.new()

static func prepare_rendering(viewport: SubViewport, camera: Camera3D) -> void:
	# Draw both material variants behind the splash before Compatibility needs them in a run.
	var bomb := BOMB.instantiate() as WallBomb
	bomb.wall_camera = camera
	var wall_origin := Vector2(LevelDesign.WALL_CROP_X, LevelDesign.WALL_CROP_Y)
	bomb.anchor_point = wall_origin + Vector2(LevelDesign.WALL_TEXTURE_SIZE) * 0.5
	viewport.add_child(bomb)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(bomb):
		return
	bomb.fade_out()
	await RenderingServer.frame_post_draw
	if is_instance_valid(bomb):
		bomb.queue_free()

## The same number gives the same bombs again.
func repeat(value: int) -> void:
	_random.seed = value

func begin_wave(pattern: BombPattern) -> void:
	fade_out_wave()
	_pattern = pattern
	if pattern == null:
		return
	_opening_pending = not pattern.opening_lanes.is_empty()
	if not pattern.surprise_lanes.is_empty():
		_surprise_remaining = _random.randf_range(pattern.surprise_delay.x, pattern.surprise_delay.y)

func fade_out_wave(reason := Retirement.LIVE) -> bool:
	for bomb in active:
		_retire_bomb(bomb, reason)
	active.clear()
	_opening_pending = false
	_surprise_remaining = -1.0
	if reason != Retirement.LIVE:
		for fade: Tween in _departing.values():
			fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return not _departing.is_empty()

func _retire_bomb(bomb: WallBomb, reason := Retirement.LIVE) -> void:
	# Keep the opaque material pass during play and for trial and hard results.
	var fade := bomb.fade_out() if reason == Retirement.FADE_ON_RESULT else bomb.shrink_out()
	_departing[bomb] = fade
	fade.finished.connect(_remove_bomb.bind(bomb))

func _remove_bomb(bomb: WallBomb) -> void:
	bomb.hide()
	bomb.queue_free()
	_departing.erase(bomb)
	if _departing.is_empty():
		fades_finished.emit()

func advance(delta: float, player: Rect2, targets: PackedVector2Array, platforms: Array[PackedVector2Array]) -> WallBomb:
	if _departing.is_empty():
		if _opening_pending:
			_opening_pending = false
			_spawn(_pattern.opening_lanes, player.get_center(), targets, platforms)
		if _surprise_remaining >= 0.0:
			_surprise_remaining -= delta
			if _surprise_remaining <= 0.0:
				_surprise_remaining = -1.0 if _spawn(_pattern.surprise_lanes, player.get_center(), targets, platforms) else SPAWN_RETRY
	var index := 0
	while index < active.size():
		var bomb := active[index]
		if bomb.lifetime > 0.0 and bomb.age + delta >= bomb.lifetime:
			active.remove_at(index)
			_retire_bomb(bomb)
			continue
		if bomb.advance(delta, player):
			return bomb
		if bomb.drop_speed > 0.0 and bomb.wall_point.y >= bomb.impact_point.y:
			# Check the player first, then burst on the visible floor line.
			active.remove_at(index)
			bomb.hide()
			bomb.queue_free()
			drop_landed.emit(bomb.impact_point)
			continue
		index += 1
	return null

func spawn_from_marker(marker: TimedSpawn) -> WallBomb:
	return _create_bomb(marker.point_at(0.0), marker)

func spawn_drop(point: Vector2, landing_x: float, warning_time: float, speed: float) -> WallBomb:
	var bomb := _create_bomb(point)
	bomb.impact_point = Vector2(landing_x, LevelDesign.WALL_ORIGIN.y - WallBomb.RADIUS)
	bomb.drop_delay = warning_time
	bomb.drop_speed = speed
	return bomb

func _spawn(lanes: PackedFloat32Array, player: Vector2, targets: PackedVector2Array, platforms: Array[PackedVector2Array]) -> bool:
	var offset := _random.randi_range(0, lanes.size() - 1)
	for i in lanes.size():
		var x := lanes[(i + offset) % lanes.size()]
		var y := LevelDesign.top_at(x, platforms) - HOVER_HEIGHT
		var point := Vector2(x, clampf(y, 265.0, 552.0))
		if not _has_clearance(point, player, targets):
			continue
		_create_bomb(point)
		return true
	return false

func _create_bomb(point: Vector2, marker: TimedSpawn = null) -> WallBomb:
	var bomb := BOMB.instantiate() as WallBomb
	bomb.anchor_point = point
	bomb.wall_camera = wall_camera
	bomb.trajectory = marker
	if marker != null:
		bomb.lifetime = marker.lifetime
	add_child(bomb)
	active.append(bomb)
	return bomb

func _has_clearance(point: Vector2, player: Vector2, targets: PackedVector2Array) -> bool:
	if point.distance_squared_to(player) < PLAYER_GAP * PLAYER_GAP:
		return false
	for target in targets:
		if point.distance_squared_to(target) < TARGET_GAP * TARGET_GAP:
			return false
	for bomb in active:
		if point.distance_squared_to(bomb.anchor_point) < BOMB_GAP * BOMB_GAP:
			return false
	return true
