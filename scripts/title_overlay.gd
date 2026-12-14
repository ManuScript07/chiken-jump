class_name TitleOverlay
extends Control

var heading: SculptedLabel
var hint: SculptedLabel
var hint_fade: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := MenuLettering.material()
	heading = MenuLettering.label(self, ink, SculptedLabel.TITLE_DEPTH)
	heading.surface_material.set_shader_parameter("side_dark", GameArt.PALETTE.title_side_dark)
	heading.surface_material.set_shader_parameter("side_light", GameArt.PALETTE.title_side_light)
	hint = MenuLettering.label(self, ink, 0.16)
	hint.modulate.a = 0.0

func layout(safe: Rect2, factor: float) -> void:
	var center_x := safe.get_center().x
	var heading_center := Vector2(center_x, safe.position.y + safe.size.y * 0.215)
	var hint_center := Vector2(center_x, safe.position.y + safe.size.y * 0.895)
	var colors := GameArt.PALETTE
	MenuLettering.place(heading, tr(&"GAME_TITLE"), heading_center, safe.size.x * 0.1625, colors.title, safe.size.x * 0.86)
	MenuLettering.place(hint, tr(&"TAP_TO_CONTINUE"), hint_center, 23.0 * factor, colors.text, safe.size.x * 0.86)

func reveal_prompt() -> void:
	hint_fade = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	hint_fade.tween_property(hint, "modulate:a", 1.0, 0.50).set_delay(0.28)

func dismiss_prompt() -> void:
	if hint_fade:
		hint_fade.kill()
	hint_fade = create_tween().set_trans(Tween.TRANS_SINE)
	hint_fade.tween_property(hint, "modulate:a", 0.0, 0.16)

func pulse(beats: float, accent: float) -> void:
	heading.scale = Vector2.ONE * (1.0 + 0.045 * accent)
	hint.scale = Vector2.ONE * (1.0 + 0.026 * sin(beats * TAU / 4.0))
