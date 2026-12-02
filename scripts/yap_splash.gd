class_name YapSplash
extends ColorRect

signal prepare_reveal
signal finished

const SCENE_CLEAR_COLOR := Color("141824")

const PINK := Color("ff20a2")
const PORTRAIT_ASPECT := 9.0 / 16.0
const LOGO_WIDTH_RATIO := 0.63
const REVEAL_TIME := 0.24
const WAVE_TIME := 0.50
const FADE_TIME := 0.18
const LOGO_IMAGE := preload("res://assets/branding/yap.svg")
var logo := TextureRect.new()
var wave := ShaderMaterial.new()

func _ready() -> void:
	color = PINK
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	logo.texture = LOGO_IMAGE
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.modulate.a = 0.0
	wave.shader = preload("res://shaders/yap_wave.gdshader")
	logo.material = wave
	add_child(logo)
	resized.connect(_layout_logo)
	_layout_logo()
	var has_display := DisplayServer.get_name() != "headless"
	if has_display:
		# Present the pink background before preparing the 3D room for the fade.
		await RenderingServer.frame_post_draw
	prepare_reveal.emit()
	if has_display:
		await RenderingServer.frame_post_draw
	var motion := create_tween()
	motion.tween_method(_apply_wave, 0.0, 1.0, WAVE_TIME)
	motion.parallel().tween_property(logo, "modulate:a", 1.0, REVEAL_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(self, "modulate:a", 0.0, FADE_TIME).set_trans(Tween.TRANS_SINE)
	motion.tween_callback(_complete)
	motion.tween_callback(queue_free)

func _complete() -> void:
	RenderingServer.set_default_clear_color(SCENE_CLEAR_COLOR)
	finished.emit()

func _layout_logo() -> void:
	var width := minf(size.x, size.y * PORTRAIT_ASPECT) * LOGO_WIDTH_RATIO
	logo.size = LOGO_IMAGE.get_size() * (width / LOGO_IMAGE.get_width())
	logo.position = (size - logo.size) * 0.5

func _apply_wave(progress: float) -> void:
	wave.set_shader_parameter("phase", progress * TAU)
	wave.set_shader_parameter("strength", smoothstep(0.0, 0.15, progress) * (1.0 - smoothstep(0.75, 1.0, progress)))
