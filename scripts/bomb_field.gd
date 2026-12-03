class_name BombField
extends Node3D

signal fades_finished

const BOMB := preload("res://scenes/bomb.tscn")
const HOVER_HEIGHT := 58.0
const PLAYER_GAP := 118.0
const TARGET_GAP := 78.0
const BOMB_GAP := 96.0
const SPAWN_RETRY := 0.8

var active: Array[WallBomb] = []
var wall_camera: Camera3D
var _departing: Array[Tween] = []
var _pattern: BombPattern
var _opening_pending := false
var _surprise_remaining := -1.0
var _random := RandomNumberGenerator.new()

func begin_wave(pattern: BombPattern) -> void:
	fade_out_wave()
	_pattern = pattern
	if pattern == null:
		return
	_opening_pending = not pattern.opening_lanes.is_empty()
	if not pattern.surprise_lanes.is_empty():
		_surprise_remaining = _random.randf_range(pattern.surprise_delay.x, pattern.surprise_delay.y)

func fade_out_wave(while_paused := false) -> bool:
	for bomb in active:
		var fade := bomb.fade_out()
		_departing.append(fade)
		fade.finished.connect(_remove_bomb.bind(fade, bomb))
	active.clear()
	_opening_pending = false
	_surprise_remaining = -1.0
	if while_paused:
		for fade in _departing:
			fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return not _departing.is_empty()

func _remove_bomb(fade: Tween, bomb: WallBomb) -> void:
	bomb.hide()
	bomb.queue_free()
	_departing.erase(fade)
	if _departing.is_empty():
		fades_finished.emit()

func advance(delta: float, player: Rect2, targets: PackedVector2Array, platforms: Array[PackedVector2Array]) -> WallBomb:
	if not _departing.is_empty():
		return null
	if _opening_pending:
		_opening_pending = false
		_spawn(_pattern.opening_lanes, player.get_center(), targets, platforms)
	if _surprise_remaining >= 0.0:
		_surprise_remaining -= delta
		if _surprise_remaining <= 0.0:
			_surprise_remaining = -1.0 if _spawn(_pattern.surprise_lanes, player.get_center(), targets, platforms) else SPAWN_RETRY
	for bomb in active:
		if bomb.advance(delta, player):
			return bomb
	return null

func _spawn(lanes: PackedFloat32Array, player: Vector2, targets: PackedVector2Array, platforms: Array[PackedVector2Array]) -> bool:
	var offset := _random.randi_range(0, lanes.size() - 1)
	for i in lanes.size():
		var x := lanes[(i + offset) % lanes.size()]
		var y := LevelDesign.top_at(x, platforms) - HOVER_HEIGHT
		var point := Vector2(x, clampf(y, 265.0, 552.0))
		if not _has_clearance(point, player, targets):
			continue
		var bomb := BOMB.instantiate() as WallBomb
		bomb.anchor_point = point
		bomb.wall_camera = wall_camera
		add_child(bomb)
		active.append(bomb)
		return true
	return false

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
