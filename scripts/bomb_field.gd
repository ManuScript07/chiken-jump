class_name BombField
extends Node3D

const BOMB := preload("res://scenes/bomb.tscn")
const HOVER_HEIGHT := 58.0
const WALL_OFFSET := 0.24
const PLAYER_GAP := 118.0
const TARGET_GAP := 78.0
const BOMB_GAP := 96.0
const SPAWN_RETRY := 0.8

var active: Array[WallBomb] = []
var _pattern: BombPattern
var _opening_pending := false
var _surprise_remaining := -1.0
var _random := RandomNumberGenerator.new()

func begin_wave(pattern: BombPattern) -> void:
	clear()
	_pattern = pattern
	if pattern == null:
		return
	_opening_pending = not pattern.opening_lanes.is_empty()
	if not pattern.surprise_lanes.is_empty():
		_surprise_remaining = _random.randf_range(pattern.surprise_delay.x, pattern.surprise_delay.y)

func clear() -> void:
	for bomb in active:
		bomb.hide()
		bomb.queue_free()
	active.clear()
	_opening_pending = false
	_surprise_remaining = -1.0

func advance(delta: float, player: Rect2, targets: PackedVector2Array, platforms: Array[PackedVector2Array]) -> WallBomb:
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
		bomb.wall_point = point
		bomb.position = LevelDesign.canvas_to_wall(point) + Vector3.BACK * WALL_OFFSET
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
		if point.distance_squared_to(bomb.wall_point) < BOMB_GAP * BOMB_GAP:
			return false
	return true
