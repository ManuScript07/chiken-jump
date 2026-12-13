class_name PickerLabel
extends MenuText

# One set of pre-rendered glyphs for every course, regardless of catalog size.
const TITLE := preload("res://assets/picker_title.png")
const HINT := preload("res://assets/picker_hint.png")
const RECORD := preload("res://assets/picker_record.png")
const FONT := SculptedLabel.LETTERING_FONT
var _sheet: Texture2D
var _positions := PackedVector2Array()
var _regions: Array[Rect2] = []
var _cell := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func configure(text_value: String, font_size: float, color: Color, _direction: int = 0) -> void:
	if value == text_value and is_equal_approx(point_size, font_size) and tint == color:
		return
	value = text_value
	point_size = font_size
	tint = color
	_sheet = TITLE if color == GameArt.PALETTE.accent else RECORD if color == GameArt.PALETTE.title else HINT
	var em := PickerGlyphs.TITLE_EM if _sheet == TITLE else PickerGlyphs.SMALL_EM
	var alphabet := PickerGlyphs.RECORD if _sheet == RECORD else PickerGlyphs.ALPHABET
	var side := PickerGlyphs.cell(em)
	_cell = Vector2.ONE * (side * font_size / em)
	_positions.clear()
	_regions.clear()
	# Retain the font's kerning and space widths at the TextMesh reference size.
	var scale_factor := font_size / 48.0
	var advance := 0.0
	for i in value.length():
		var glyph := value[i]
		advance = FONT.get_string_size(value.left(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
		if glyph == " ":
			continue
		var index := alphabet.find(glyph)
		if index < 0:
			push_warning("Missing picker glyph: " + glyph)
			continue
		var width := FONT.get_char_size(value.unicode_at(i), 48).x
		var x := (advance - width * 0.5) * scale_factor
		_positions.append(Vector2(5.0 + x, font_size * 0.8) - _cell * 0.5)
		_regions.append(Rect2(Vector2(PickerGlyphs.origin(index, side)), Vector2.ONE * side))
	size = Vector2(ceilf(advance * scale_factor + 10.0), ceilf(font_size * 1.6))
	queue_redraw()

func optical_center_y() -> float:
	return point_size * 0.8

func _draw() -> void:
	for i in _regions.size():
		draw_texture_rect_region(_sheet, Rect2(_positions[i], _cell), _regions[i])
