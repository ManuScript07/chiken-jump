class_name PickerLabel
extends MenuText

# One set of pre-rendered glyphs for every course, regardless of catalog size.
enum Style { TITLE, DETAIL }
const TITLE := preload("res://assets/picker_title.png")
const HINT := preload("res://assets/picker_hint.png")
const FONT := SculptedLabel.LETTERING_FONT
var _sheet: Texture2D
var _em: int
var _ink: Color
var _positions := PackedVector2Array()
var _regions: Array[Rect2] = []
var _cell := Vector2.ZERO

func _init(style := Style.DETAIL) -> void:
	# The baked face determines both glyph size and the matching live arrows.
	_sheet = TITLE if style == Style.TITLE else HINT
	_em = PickerGlyphs.TITLE_EM if style == Style.TITLE else PickerGlyphs.SMALL_EM
	_ink = GameArt.PALETTE.text

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func place(text_value: String, center: Vector2, font_size: float, max_width: float) -> void:
	MenuLettering.place(self, text_value, center, font_size, _ink, max_width)

func configure(text_value: String, font_size: float, color: Color, _direction: int = 0) -> void:
	if value == text_value and is_equal_approx(point_size, font_size) and tint == color:
		return
	value = text_value
	point_size = font_size
	tint = color
	# The glyphs are baked in the ink of the sheet, other inks tint them.
	self_modulate = Color(color.r / _ink.r, color.g / _ink.g, color.b / _ink.b) if _sheet == HINT else Color.WHITE
	var side := PickerGlyphs.cell(_em)
	_cell = Vector2.ONE * (side * font_size / _em)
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
		var index := PickerGlyphs.ALPHABET.find(glyph)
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
