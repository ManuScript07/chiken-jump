class_name ArcadeRig
extends RefCounted

const INSTALLATION := preload("res://scenes/levels/arcade_installation.tscn")
# A roof or a beam travels with its pillar, including when a stack has to wait.
const STACKS := [
	["BeigeCube"], ["RedSupport", "RedCrossbar", "WoodenStick"],
	["BlueTower", "RoundedRoof"], ["MintRamp"], ["GrapePrism"],
]
const CLEARANCE := 10.0
const RELEASE_TIME := 0.1

var vertices: Array[PackedVector3Array] = []
var _local: Array[PackedVector3Array] = []
var _previous: Array[Transform3D] = []
var _current: Array[Transform3D] = []
var _from: Array[Transform3D] = []
var _to: Array[Transform3D] = []
var _stacks: Array[PackedInt32Array] = []
var _progress := PackedFloat32Array()
var _blocked := PackedFloat32Array()
var _remaining := 0
var _player: SquarePlayer
var duration: float
var _support_height: float
var _rest: Array[Dictionary]
var _changed := false
var _settle := true

func _init(pieces: Array[Dictionary], player: SquarePlayer, morph_time: float) -> void:
	_rest = pieces
	_player = player
	duration = morph_time
	_stacks.resize(STACKS.size())
	_progress.resize(STACKS.size())
	_blocked.resize(STACKS.size())
	for i in pieces.size():
		var piece := pieces[i]
		if piece.id == "RedSupport":
			_support_height = piece.size.y
		for group in STACKS.size():
			if piece.id in STACKS[group]:
				_stacks[group].append(i)
		_local.append(PrimitiveGeometry.local_vertices(piece))
		_current.append(piece.transform)
		vertices.append(piece.transform * _local[i])
	_previous.assign(_current)

func transition(shape: ArcadePose) -> void:
	_progress.fill(0.0)
	_remaining = STACKS.size()
	_from.assign(_current)
	_to.clear()
	for piece in _rest:
		_to.append(shape.pose(piece, _support_height))

func settled() -> bool:
	return _remaining == 0

func advance(delta: float, field: ShadowField) -> void:
	_settle = _changed
	if _changed:
		_previous.assign(_current)
		_changed = false
	if _remaining == 0:
		return
	var clearance := _player.bounds().grow(CLEARANCE)
	# Don't start a new move under a jump. An already moving, distant beam
	# must not stop against the spinning disk and then reverse on every jump.
	var taking_off := _player.jump_pending or (not _player.is_on_floor() and _player.velocity.y <= 0.0)
	if not taking_off and not _player.is_on_floor():
		var vy := _player.velocity.y
		var height := maxf(0.0, LevelDesign.WALL_ORIGIN.y - clearance.end.y)
		var flight := (sqrt(vy * vy + 2.0 * SquarePlayer.GRAVITY * height) - vy) / SquarePlayer.GRAVITY
		# A stationary cube cannot reach top speed instantly at the apex.
		var speed := absf(_player.velocity.x)
		var accelerating := clampf((SquarePlayer.SPEED - speed) / SquarePlayer.ACCELERATION, 0.0, flight)
		var reach := speed * accelerating + 0.5 * SquarePlayer.ACCELERATION * accelerating * accelerating
		reach += (flight - accelerating) * maxf(speed, SquarePlayer.SPEED)
		clearance = clearance.grow_individual(reach, 0.0, reach, height)
	for group in _stacks.size():
		if taking_off and _progress[group] == 0.0:
			continue
		if _progress[group] >= 1.0:
			continue
		if _busy(_stacks[group], field, clearance):
			_blocked[group] = RELEASE_TIME
			continue
		# Avoid toggling every tick at the boundary of the landing strip.
		if _blocked[group] > 0.0:
			_blocked[group] = maxf(0.0, _blocked[group] - delta)
			continue
		_progress[group] = minf(1.0, _progress[group] + delta / duration)
		if _progress[group] >= 1.0:
			_remaining -= 1
		var weight := smoothstep(0.0, 1.0, _progress[group])
		for i in _stacks[group]:
			_current[i] = _from[i].interpolate_with(_to[i], weight)
			vertices[i] = _current[i] * _local[i]
		_changed = true

func _busy(stack: PackedInt32Array, field: ShadowField, clearance: Rect2) -> bool:
	for i in stack:
		if _player.support == field.platform_bodies[i] or clearance.intersects(field.rectangles[i]):
			return true
	return false

func deployed(index: int) -> bool:
	# The retracted base still has a nonzero thickness for the clearance test.
	return _current[index].origin.y > 0.01

func display(nodes: Array[MeshInstance3D], weight: float) -> void:
	if not _changed and not _settle:
		return
	for i in nodes.size():
		nodes[i].visible = deployed(i)
		if not nodes[i].visible:
			continue
		nodes[i].transform = _previous[i].interpolate_with(_current[i], weight) if _changed and weight < 1.0 else _current[i]
