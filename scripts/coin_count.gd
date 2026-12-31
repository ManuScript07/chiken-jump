class_name CoinCount
extends Control
## A number of coins with the coin on its right. The anchor is the right edge.

const ROLL_TIME := 0.45
var label := PickerLabel.new()
var amount := 0
var prefix := ""
var _shown := 0
var _anchor := Vector2.ZERO
var _type := 26.0
var _roll: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.material = MenuLettering.material()
	add_child(label)

## The right edge of the coin and the height of the middle of the digits.
func place(right: Vector2, type_size: float) -> void:
	_anchor = right
	_type = type_size
	_layout()

func width() -> float:
	return label.size.x - 10.0 + _type * 0.95

func show_amount(value: int, roll := false) -> void:
	if _roll:
		_roll.kill()
	var from := _shown
	amount = value
	if roll and is_visible_in_tree() and from != value:
		_roll = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_roll.tween_method(_show, from, value, ROLL_TIME)
	else:
		_show(value)

func _show(value: int) -> void:
	_shown = value
	_layout()

func _layout() -> void:
	label.configure(prefix + str(_shown), _type, GameArt.PALETTE.text)
	label.position = Vector2(_anchor.x - _type * 0.95 - label.size.x + 5.0, _anchor.y - label.optical_center_y())
	queue_redraw()

func _draw() -> void:
	GameArt.draw_coin(self, _anchor + Vector2(-0.40, 0.0) * _type, _type * 0.38)
