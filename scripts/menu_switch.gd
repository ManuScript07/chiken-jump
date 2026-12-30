class_name MenuSwitch
extends Control
## A toggle for the settings page. The position of the knob shows the state
## without relying on color.

const SIZE := Vector2(62.0, 32.0)

var factor := 1.0
var on := false
var _slide := 0.0
var _box := StyleBoxFlat.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_state(value: bool, center: Vector2, scale_factor: float, animate: bool) -> void:
	on = value
	factor = scale_factor
	size = SIZE * factor
	position = center - size * 0.5
	if not animate:
		_slide = 1.0 if on else 0.0
	queue_redraw()

func _process(delta: float) -> void:
	var goal := 1.0 if on else 0.0
	if not is_equal_approx(_slide, goal):
		_slide = move_toward(_slide, goal, delta * 8.0)
		queue_redraw()

func _capsule(rect: Rect2, color: Color) -> void:
	_box.bg_color = color
	_box.set_corner_radius_all(roundi(rect.size.y * 0.5))
	draw_style_box(_box, rect)

func _draw() -> void:
	var colors := GameArt.PALETTE
	var rect := Rect2(Vector2.ZERO, size)
	_capsule(rect.grow(2.0 * factor), colors.key_outline)
	_capsule(rect, colors.meter_slot.lerp(colors.switch_on, smoothstep(0.0, 1.0, _slide)))
	var radius := size.y * 0.5 - 4.0 * factor
	var center := Vector2(lerpf(size.y * 0.5, size.x - size.y * 0.5, smoothstep(0.0, 1.0, _slide)), size.y * 0.5)
	draw_circle(center + Vector2.DOWN * 2.0 * factor, radius, colors.key_outline, true, -1.0, true)
	draw_circle(center, radius, colors.locked.lerp(colors.key_face, _slide), true, -1.0, true)
