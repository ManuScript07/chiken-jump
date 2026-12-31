class_name CoinCount
extends Control
## A number of coins with the coin on its right.

const ROLL_TIME := 0.45
const SPIN_TIME := 0.8
## Shares of the type size.
const COIN_RADIUS := 0.42
const GAP := 0.14
const SWAY := 0.075
const SWAY_SPEED := 2.4
var label := PickerLabel.new()
var amount := 0
var prefix := ""
var _shown := 0
var _type := 26.0
var _right := Vector2.ZERO
var _clock := 0.0
var _spin := 0.0
var _roll: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.material = MenuLettering.material()
	add_child(label)

## The right edge of the coin and the middle line of the digits.
func place(right: Vector2, type_size: float) -> void:
	_right = right
	_type = type_size
	_layout()

func show_amount(value: int, roll := false) -> void:
	if _roll:
		_roll.kill()
	var from := _shown
	amount = value
	if roll and is_visible_in_tree() and from != value:
		_spin = 1.0
		_roll = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_roll.tween_method(_show, from, value, ROLL_TIME)
	else:
		_show(value)

func _show(value: int) -> void:
	_shown = value
	_layout()

## The rectangle covers everything that is drawn. Godot skips a control whose
## rectangle is outside the screen, and an empty one skips at the first pixel.
func _layout() -> void:
	label.configure(prefix + str(_shown), _type, GameArt.PALETTE.text)
	var digits := label.size.x - 2.0 * MenuText.MARGIN
	size = Vector2(digits + (GAP + 2.0 * COIN_RADIUS) * _type, _type * 1.3)
	position = _right - Vector2(size.x, size.y * 0.5)
	label.position = Vector2(-MenuText.MARGIN, size.y * 0.5 - label.digit_center_y())
	queue_redraw()

func _process(delta: float) -> void:
	_clock = fposmod(_clock + delta * SWAY_SPEED, TAU)
	_spin = move_toward(_spin, 0.0, delta / SPIN_TIME)
	queue_redraw()

func _draw() -> void:
	var radius := COIN_RADIUS * _type
	var turn := SWAY * sin(_clock) - smoothstep(0.0, 1.0, _spin)
	GameArt.draw_coin(self, Vector2(size.x - radius, size.y * 0.5), radius, turn)

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		set_process(is_visible_in_tree())
