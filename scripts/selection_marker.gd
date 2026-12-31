class_name SelectionMarker
extends Node2D
## A pair of arrows around the current item. They point at an item of a list
## that the round key opens, and away from an item that the side keys replace.

enum Way { TOWARD, AWAY }

const TYPE_SIZE := 44.0
const GAP := 15.0
## Room that a word leaves on each side for its arrow.
const REACH := GAP + 2.0 * MenuArrow.HALF_WIDTH + 8.0
const BREATH := 3.4
const BREATH_TIME := 1.25
const FOLLOW := 21.0
const KICK := 9.0
const SINK := 4.0
const POP := 0.07

var way := Way.AWAY
## The arrows close in on the word while this key is down.
var confirm_key: SculptedKey
var arrows: Array[MenuArrow] = []
var _word: MenuText
## The word and the value beside it.
var _row: Array[MenuText] = []
var _row_y := PackedFloat32Array()
var _unit := 1.0
var _center := Vector2.ZERO
var _reach := 0.0
var _goal := Vector2.ZERO
var _goal_reach := 0.0
var _clock := 0.0
var _pop := 0.0
var _kick := PackedFloat32Array([0.0, 0.0])

func _init(value := Way.AWAY) -> void:
	way = value

func _ready() -> void:
	for i in 2:
		var side := 2 * i - 1
		var arrow := MenuArrow.new()
		arrow.pointing = side if way == Way.AWAY else -side
		arrow.action = way == Way.TOWARD
		arrows.append(arrow)
		add_child(arrow)

## Call after the label of the current item has been laid out. The arrows
## also go around a value that stands on the right of the label.
func mark(label: MenuText, value: MenuText = null) -> void:
	var glide := _word != null and is_visible_in_tree() and can_process()
	if _word != label:
		_release_row()
	if glide and _word != label:
		_pop = 1.0
		_clock = 0.0
	_word = label
	_row.assign([label] if value == null else [label, value])
	_row_y = _row.map(func(item: MenuText) -> float: return item.position.y)
	_unit = label.point_size / TYPE_SIZE
	var right := (value if value != null else label).get_rect().end.x
	_goal = Vector2((label.position.x + right) * 0.5, label.position.y + label.optical_center_y())
	# The label has an empty margin of 5 pixels on each side.
	_goal_reach = (right - label.position.x) * 0.5 - 5.0 + (GAP + MenuArrow.HALF_WIDTH) * _unit
	if not glide:
		_center = _goal
		_reach = _goal_reach
		_pop = 0.0
	_place(0.0)

## Where an arrow comes to rest, without the current motion.
func target(index: int) -> Rect2:
	var half := Vector2(MenuArrow.HALF_WIDTH, MenuArrow.HALF_HEIGHT + MenuArrow.DEPTH * 0.5) * _unit
	return Rect2(_goal + Vector2((2 * index - 1) * _goal_reach, 0.0) - half, half * 2.0)

## Answer a press of a side key with the arrow that has its shape.
func kick(direction: int) -> void:
	if direction != 0:
		_kick[0 if direction < 0 else 1] = 1.0

## Forget the previous item, for example when another page opens.
func reset() -> void:
	_release_row()
	_word = null

func _release_row() -> void:
	for label in _row:
		label.scale = Vector2.ONE
	_row.clear()

func _process(delta: float) -> void:
	if _word != null and is_visible_in_tree():
		_place(delta)

func _place(delta: float) -> void:
	if not is_instance_valid(_word):
		return
	_clock += delta
	var follow := 1.0 - exp(-FOLLOW * delta)
	_center = _center.lerp(_goal, follow)
	_reach = lerpf(_reach, _goal_reach, follow)
	_pop = move_toward(_pop, 0.0, delta * 5.5)
	var pressure := confirm_key.pressure if confirm_key != null else 0.0
	var breath := (0.5 - 0.5 * cos(_clock * TAU / BREATH_TIME)) * BREATH
	for i in 2:
		_kick[i] = move_toward(_kick[i], 0.0, delta * 5.0)
		var shift := breath + KICK * smoothstep(0.0, 1.0, _kick[i])
		if way == Way.TOWARD:
			shift = -shift - 5.0 * pressure
		arrows[i].position = _center + Vector2((2 * i - 1) * (_reach + shift * _unit), SINK * pressure * _unit)
		arrows[i].scale = Vector2.ONE * _unit
	for i in _row.size():
		_row[i].position.y = _row_y[i] + SINK * pressure * _unit
		_row[i].scale = Vector2.ONE * (1.0 + POP * sin(PI * _pop))
