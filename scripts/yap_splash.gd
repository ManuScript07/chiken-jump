class_name YapSplash
extends ColorRect

signal prepare_reveal
signal finished

const SCENE_CLEAR_COLOR := Color("141824")

const PINK := Color("ff20a2")
const WAVE_TIME := 0.50
const FADE_TIME := 0.18
const BOOT_IMAGE := preload("res://assets/branding/yap_boot.png")
var logo := TextureRect.new()
var wave := ShaderMaterial.new()

func _ready() -> void:
	color = PINK
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	logo.texture = BOOT_IMAGE
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave.shader = preload("res://shaders/yap_wave.gdshader")
	logo.material = wave
	add_child(logo)
	resized.connect(_layout_logo)
	_layout_logo()
	var has_display := DisplayServer.get_name() != "headless"
	if has_display:
		# Draw the neutral mark before creating the first 3D viewport.
		await RenderingServer.frame_post_draw
	prepare_reveal.emit()
	if has_display:
		await RenderingServer.frame_post_draw
	var motion := create_tween()
	motion.tween_method(_apply_wave, 0.0, 1.0, WAVE_TIME)
	motion.tween_property(self, "modulate:a", 0.0, FADE_TIME).set_trans(Tween.TRANS_SINE)
	motion.tween_callback(_complete)
	motion.tween_callback(queue_free)

func _complete() -> void:
	RenderingServer.set_default_clear_color(SCENE_CLEAR_COLOR)
	finished.emit()

func _layout_logo() -> void:
	var source := BOOT_IMAGE.get_size()
	logo.size = source * minf(size.x / source.x, size.y / source.y)
	logo.position = (size - logo.size) * 0.5

func _apply_wave(progress: float) -> void:
	wave.set_shader_parameter("phase", progress * TAU)
	wave.set_shader_parameter("strength", smoothstep(0.0, 0.15, progress) * (1.0 - smoothstep(0.75, 1.0, progress)))
