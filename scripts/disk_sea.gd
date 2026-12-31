class_name DiskSea
extends MeshInstance3D
## The tide around the toys on the disk. It rises together with the water on the
## wall, so a raft has something to swim in. It casts no shadow.

const RADIUS := LevelDesign.DISK_RADIUS - 0.03
## The ripples that announce the water.
const FILM := 0.05

var _paint := ShaderMaterial.new()
var _depth := 0.0

func _ready() -> void:
	var body := CylinderMesh.new()
	body.top_radius = RADIUS
	body.bottom_radius = RADIUS
	body.height = 1.0
	body.radial_segments = 64
	body.rings = 0
	body.cap_bottom = false
	mesh = body
	_paint.shader = preload("res://shaders/disk_sea.gdshader")
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()

## The depth is in the units of the installation.
func fill(depth: float, swell: float, seconds: float) -> void:
	_depth = maxf(depth, FILM * swell)
	visible = _depth > 0.004
	_paint.set_shader_parameter("depth", _depth)
	_paint.set_shader_parameter("swell", swell)
	_paint.set_shader_parameter("clock", seconds)

## The water stays on the disk, wherever the disk goes.
func follow(center: Vector3) -> void:
	scale = Vector3(1.0, maxf(_depth, 0.001), 1.0) * LevelDesign.MODEL_SCALE
	position = center + Vector3.UP * _depth * 0.5 * LevelDesign.MODEL_SCALE
