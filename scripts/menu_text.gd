@abstract
class_name MenuText
extends TextureRect

var value := ""
var point_size := 0.0
var tint := Color.TRANSPARENT

@abstract func configure(text_value: String, font_size: float, color: Color, direction: int = 0) -> void
@abstract func optical_center_y() -> float
