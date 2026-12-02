class_name YapSplash
extends ColorRect

signal finished

const PINK := Color("ff20a2")
const WAVE_TIME := 0.50
const FADE_TIME := 0.18
const LOGO := preload("res://assets/branding/yap.svg")
var logo := TextureRect.new()
var wave := ShaderMaterial.new()

func _ready() -> void:
	color = PINK
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave.shader = preload("res://shaders/yap_wave.gdshader")
	logo.material = wave
	add_child(logo)
	resized.connect(_layout_logo)
	_layout_logo()
	var motion := create_tween()
	motion.tween_method(_apply_wave, 0.0, 1.0, WAVE_TIME)
	motion.tween_property(self, "modulate:a", 0.0, FADE_TIME).set_trans(Tween.TRANS_SINE)
	motion.tween_callback(finished.emit)
	motion.tween_callback(queue_free)

func _layout_logo() -> void:
	var width := 340.0 * minf(size.x / 540.0, size.y / 960.0)
	logo.size = Vector2(width, width * 242.0 / 520.0)
	logo.position = (size - logo.size) * 0.5

func _apply_wave(progress: float) -> void:
	wave.set_shader_parameter("phase", progress * TAU)
	wave.set_shader_parameter("strength", smoothstep(0.0, 0.15, progress) * (1.0 - smoothstep(0.75, 1.0, progress)))
