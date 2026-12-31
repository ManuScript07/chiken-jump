class_name TideView
extends MeshInstance3D
## Paper water on the wall. It rises from the corner where the wall meets the
## floor and is wider than any screen.

const WIDTH := 60.0
const CREST := 0.3
const RIPPLE := 0.16
## In front of the layer with the hero and the stars.
const OFFSET := 0.01

## The same water around the toys.
var sea := DiskSea.new()
var pattern: TidePattern
var time := 0.0
var _previous := 0.0
var _paint := ShaderMaterial.new()

func _ready() -> void:
	_paint.shader = preload("res://shaders/paper_water.gdshader")
	_paint.render_priority = 1
	material_override = _paint
	mesh = QuadMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = pattern != null

func open(value: TidePattern) -> void:
	if value == pattern:
		return
	pattern = value
	time = 0.0
	_previous = 0.0
	visible = pattern != null
	set_process(visible)
	if pattern == null:
		sea.fill(0.0, 0.0, 0.0)
		return
	# The lower edge hides behind the floor, so no gap can open at the corner.
	var height := pattern.height / LevelDesign.SCALE - LevelDesign.FLOOR_Y + CREST
	(mesh as QuadMesh).size = Vector2(WIDTH, height + 0.1)
	position = Vector3(0.0, LevelDesign.FLOOR_Y + (height - 0.1) * 0.5, LevelDesign.WALL_Z + OFFSET)
	_show(0.0)

func advance(seconds: float) -> void:
	_previous = time if seconds >= time else seconds
	time = seconds

func _process(_delta: float) -> void:
	if pattern != null and can_process():
		_show(lerpf(_previous, time, Engine.get_physics_interpolation_fraction()))

func _show(seconds: float) -> void:
	var level := pattern.level_at(seconds)
	var ripple := smoothstep(0.0, 1.0, pattern.warning_at(seconds))
	# Harmless ripples lie in the corner first, then the whole water follows.
	var surface := maxf((pattern.height * level) / LevelDesign.SCALE - LevelDesign.FLOOR_Y * minf(1.0, level * 8.0), RIPPLE * ripple)
	_paint.set_shader_parameter("surface", LevelDesign.FLOOR_Y + surface)
	var swell := maxf(ripple, smoothstep(0.0, 0.2, level))
	_paint.set_shader_parameter("swell", swell)
	_paint.set_shader_parameter("clock", seconds)
	sea.fill(pattern.height * level / LevelDesign.UNIT, swell, seconds)
