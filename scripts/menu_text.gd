@abstract
class_name MenuText
extends TextureRect

## Digits are taller than lowercase letters, so their middle is higher by this
## share of the type size. Measured on the baked glyphs.
const DIGIT_RISE := 0.10
## The empty border of a label.
const MARGIN := 5.0

var value := ""
var point_size := 0.0
var tint := Color.TRANSPARENT

@abstract func configure(text_value: String, font_size: float, color: Color, direction: int = 0) -> void
@abstract func optical_center_y() -> float

func digit_center_y() -> float:
	return optical_center_y() - DIGIT_RISE * point_size

func _notification(what: int) -> void:
	# Godot moves every control to a whole pixel. The corner of a word that
	# swells would jump from pixel to pixel, so it grows smoothly from the one
	# where it rests.
	if what == NOTIFICATION_DRAW and scale != Vector2.ONE:
		var exact := get_transform()
		exact.origin += position.round() - position
		RenderingServer.canvas_item_set_transform(get_canvas_item(), exact)
