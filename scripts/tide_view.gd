class_name TideView
extends MeshInstance3D
## Paper water on the wall. It rises from the corner where the wall meets the
## floor and is wider than any screen.

const WIDTH := 60.0
const CREST := 0.3
const RIPPLE := 0.16
## In front of the layer with the hero and the stars.
const OFFSET := 0.01
const ENTER_TIME := 0.5
const LEAVE_TIME := 0.55
## Hard mode moves the clock from the flood to the ebb. Show no water in between.
const SEEK := 0.1

## The same water around the toys.
var sea := DiskSea.new()
var pattern: TidePattern
var time := 0.0
var _previous := 0.0
var _exit: Tween
## Standing water runs in when the stage opens.
var _entry := 1.0
var _paint := ShaderMaterial.new()

func _ready() -> void:
	_paint.shader = preload("res://shaders/paper_water.gdshader")
	_paint.render_priority = 1
	material_override = _paint
	mesh = QuadMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = pattern != null

## Draws the water once, for example behind the splash. Its shaders would hold
## the first flood otherwise.
func prepare_rendering() -> void:
	show()
	sea.fill(0.1, 1.0, 0.0)
	await RenderingServer.frame_post_draw
	if pattern == null:
		hide()
		sea.fill(0.0, 0.0, 0.0)

func open(value: TidePattern) -> void:
	if _exit != null:
		_exit.kill()
		_exit = null
	elif value == pattern:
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
	_entry = 0.0 if pattern.low > 0.0 else 1.0
	_show(0.0, _entry)

func advance(seconds: float) -> void:
	_previous = time if seconds >= time and seconds < time + SEEK else seconds
	time = seconds

## The stage is over. The water goes back from the level it has reached.
func leave() -> void:
	if pattern == null or _exit != null:
		return
	set_process(false)
	_exit = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_exit.tween_method(func(share: float) -> void: _show(time, share), _entry, 0.0, LEAVE_TIME)
	_exit.tween_callback(open.bind(null))

func _process(delta: float) -> void:
	if pattern != null and can_process():
		_entry = minf(1.0, _entry + delta / ENTER_TIME)
		_show(lerpf(_previous, time, Engine.get_physics_interpolation_fraction()), smoothstep(0.0, 1.0, _entry))

func _show(seconds: float, share := 1.0) -> void:
	var depth := pattern.depth_at(seconds) * share
	var level := depth / pattern.height
	var ripple := smoothstep(0.0, 1.0, pattern.warning_at(seconds)) * share
	# Harmless ripples lie in the corner first, then the whole water follows.
	var surface := maxf(depth / LevelDesign.SCALE - LevelDesign.FLOOR_Y * minf(1.0, level * 8.0), RIPPLE * ripple)
	_paint.set_shader_parameter("surface", LevelDesign.FLOOR_Y + surface)
	var swell := maxf(ripple, smoothstep(0.0, 0.2, level))
	_paint.set_shader_parameter("swell", swell)
	_paint.set_shader_parameter("clock", seconds)
	sea.fill(depth / LevelDesign.UNIT, swell, seconds)
