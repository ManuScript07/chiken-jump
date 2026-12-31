class_name CubeCursor
extends Node2D
## The player's cube stands beside the selected word and jumps to the next one.
## Both go down with the round key.

const TYPE_SIZE := 44.0
const CUBE_HALF := 15.0
const GAP := 15.0
## Room that a list leaves beside its longest word.
const REACH := GAP + 2.0 * CUBE_HALF
const SINK := 4.0
const MOVE_TIME := 0.24
const IDLE_PAUSE := 2.7
const IDLE_TIME := 0.34

var hero := SquareAvatar.new()
## The word copies the travel of this key.
var confirm_key: SculptedKey
var pressure := 0.0
var _word: MenuText
var _word_y := 0.0
var _unit := 1.0
var _from := Vector2.ZERO
var _rest := Vector2.ZERO
var _travel := 1.0
var _turn := 1.0
var _idle := 0.0

func _ready() -> void:
	add_child(hero)
	hero.hide()

## Call after the label of the selected item has been laid out.
func mark(label: MenuText) -> void:
	var unit := label.point_size / TYPE_SIZE
	# The label has an empty margin of 5 pixels. The cube stands on the baseline.
	var next := label.position + Vector2(5.0 - (GAP + CUBE_HALF) * unit, label.optical_center_y() - 2.0 * unit)
	var jump := _word != null and is_visible_in_tree() and can_process()
	_word = label
	_word_y = label.position.y
	_unit = unit
	hero.show()
	if jump and next.is_equal_approx(_rest):
		_apply_pressure()
		return
	_from = hero.position if jump else next
	_rest = next
	_travel = 0.0 if jump else 1.0
	_idle = 0.0
	_turn = signf(next.y - _from.y) if absf(next.y - _from.y) > 1.0 else 1.0
	_advance(0.0)

## Where the cube comes to rest, without the current motion.
func target() -> Rect2:
	var half := Vector2.ONE * CUBE_HALF * _unit
	return Rect2(_rest - half, half * 2.0)

## Forget the previous item, for example when another page opens.
func reset() -> void:
	_word = null

func _process(delta: float) -> void:
	if _word == null or not is_visible_in_tree():
		return
	pressure = confirm_key.pressure if confirm_key != null else 0.0
	_apply_pressure()
	_advance(delta)

func _apply_pressure() -> void:
	if is_instance_valid(_word):
		_word.position.y = _word_y + SINK * pressure * _unit

func _advance(delta: float) -> void:
	var moving := _travel < 1.0
	_travel = minf(1.0, _travel + delta / MOVE_TIME)
	_idle = 0.0 if moving or pressure > 0.0 else _idle + delta
	if _idle > IDLE_PAUSE + IDLE_TIME:
		_idle = 0.0
	var point := _rest
	var lift := 0.0
	var spin := 0.0
	if moving:
		point = _from.lerp(_rest, smoothstep(0.0, 1.0, _travel))
		lift = sin(PI * _travel) * (20.0 * _unit + 0.12 * _from.distance_to(_rest))
		spin = _turn * smoothstep(0.0, 1.0, _travel) * PI * 0.5
		if _travel >= 1.0:
			spin = 0.0
			hero.landing_pulse = 1.0
			if delta > 0.0:
				hero.marks.play(to_global(point) + Vector2.DOWN * CUBE_HALF * _unit, 0.0, CubeContactMarks.Kind.LANDING, 0.7)
	elif _idle > IDLE_PAUSE:
		lift = sin(PI * (_idle - IDLE_PAUSE) / IDLE_TIME) * 9.0 * _unit
	# The cube squashes against the line it stands on.
	var squash := Vector2(1.0 + 0.10 * pressure, 1.0 - 0.20 * pressure)
	hero.scale = squash * _unit
	hero.spin = spin
	hero.position = point + Vector2(0.0, (SINK * pressure + CUBE_HALF * (1.0 - squash.y)) * _unit - lift)
	hero.landing_pulse = move_toward(hero.landing_pulse, 0.0, delta * 5.0)
	hero.queue_redraw()
