class_name TitleOverlay
extends Control

var heading: SculptedLabel
var hint := Label.new()
var hint_fade: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading = MenuLettering.label(self, MenuLettering.material())
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font", SculptedLabel.LETTERING_FONT)
	hint.add_theme_color_override("font_color", Color.WHITE)
	hint.add_theme_color_override("font_outline_color", Color("292239"))
	hint.modulate.a = 0.0
	add_child(hint)

func layout(safe: Rect2, factor: float) -> void:
	var center_x := safe.get_center().x
	var heading_center := Vector2(center_x, safe.position.y + safe.size.y * 0.215)
	MenuLettering.place(heading, tr(&"GAME_TITLE"), heading_center, safe.size.x * 0.1625, MenuLettering.TITLE_INK, safe.size.x * 0.86)
	hint.text = tr(&"TAP_TO_CONTINUE")
	hint.add_theme_font_size_override("font_size", roundi(23.0 * factor))
	hint.add_theme_constant_override("outline_size", maxi(1, roundi(2.0 * factor)))
	hint.size = Vector2(safe.size.x * 0.90, 38.0 * factor)
	hint.pivot_offset = hint.size * 0.5
	hint.position = Vector2(center_x, safe.position.y + safe.size.y * 0.872) - hint.pivot_offset

func reveal_prompt() -> void:
	hint_fade = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	hint_fade.tween_property(hint, "modulate:a", 1.0, 0.50).set_delay(0.28)

func dismiss_prompt() -> void:
	if hint_fade:
		hint_fade.kill()
	hint_fade = create_tween().set_trans(Tween.TRANS_SINE)
	hint_fade.tween_property(hint, "modulate:a", 0.0, 0.16)

func pulse(beats: float, accent: float) -> void:
	heading.scale = Vector2.ONE * (1.0 + 0.073 * accent)
	hint.scale = Vector2.ONE * (1.0 + 0.026 * sin(beats * TAU / 4.0))
