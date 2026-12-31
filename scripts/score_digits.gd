class_name ScoreDigits
extends Control

# Baked by tools/bake_score_atlas.gd at 96 pixels per em. A constant advance
# keeps the star and the slash stationary when a narrow 1 replaces a 0.
const ATLAS := preload("res://assets/score_atlas.png")
const CELL := Vector2(96, 160)
const ADVANCE := 0.62
const LETTER_DEPTH := 0.32
const MARGIN := 4.0
var value := ""
var point_size := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func configure(text: String, font_size: float) -> void:
	if value == text and is_equal_approx(point_size, font_size):
		return
	value = text
	point_size = font_size
	size = Vector2(point_size * ADVANCE * value.length() + 2.0 * MARGIN, point_size * CELL.y / CELL.x)
	queue_redraw()

func _draw() -> void:
	var glyph_size := CELL * (point_size / CELL.x)
	var step := point_size * ADVANCE
	var left := (size.x - (value.length() - 1) * step - glyph_size.x) * 0.5
	for i in value.length():
		var column := 10 if value[i] == "/" else value.unicode_at(i) - 48
		var cell := Rect2(Vector2(column * CELL.x, 0), CELL)
		var dest := Rect2(Vector2(left + i * step, 0), glyph_size)
		draw_texture_rect_region(ATLAS, dest, cell)
