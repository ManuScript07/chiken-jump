@tool
class_name PrimitivePiece
extends MeshInstance3D

const PAINT := preload("res://shaders/toy_paint.gdshader")
const PROFILES := ["box", "cylinder", "half_cylinder", "ramp", "hexagon", "prism"]
## The shader rounds so many edges of a prism.
const MOST_CORNERS := 8

@export_enum("box", "half_cylinder", "ramp", "hexagon", "cylinder", "prism") var primitive := "box":
	set(value):
		primitive = value
		_refresh()
@export var dimensions := Vector3.ONE:
	set(value):
		dimensions = value.max(Vector3.ONE * 0.01)
		_refresh()
## Corners of a prism: convex, counterclockwise, at most eight. Its depth is
## the Z of the dimensions.
@export var outline := PackedVector2Array([Vector2(-0.5, 0.0), Vector2(0.5, 0.0), Vector2(0.0, 1.0)]):
	set(value):
		outline = value
		_refresh()
@export_range(0.01,10.0,0.01) var radius := 0.37:
	set(value):
		radius = maxf(value,0.01)
		_refresh()
@export_range(0.01,10.0,0.01) var depth := 0.72:
	set(value):
		depth = maxf(value,0.01)
		_refresh()
@export var surface_color := Color("ded0a6"):
	set(value):
		surface_color = value
		_refresh()
@export var matte_finish := false:
	set(value):
		matte_finish = value
		_refresh()
@export var hazardous := false
## A trimming casts a shadow, but nobody can touch it. Keep it small.
@export var solid := true
## The top of a conveyor runs along the local X, in units per second.
@export_range(-3.0, 3.0, 0.05) var belt_speed := 0.0:
	set(value):
		belt_speed = value
		_refresh()
## The coat of the mode over the own colour, see the shader.
var veil := Color.TRANSPARENT:
	set(value):
		veil = value
		if material_override is ShaderMaterial:
			(material_override as ShaderMaterial).set_shader_parameter("veil", veil)

func _ready() -> void:
	_refresh()

func _refresh() -> void:
	if not is_inside_tree():
		return
	mesh = PrimitiveGeometry.mesh(_shape())
	var material := ShaderMaterial.new()
	material.resource_local_to_scene = true
	material.shader = PAINT
	var half_size := dimensions * 0.5
	if primitive in ["cylinder", "half_cylinder"]:
		half_size = Vector3(radius, radius, depth * 0.5)
	elif primitive == "prism":
		half_size = _paint_edges(material)
	material.set_shader_parameter("half_size", half_size)
	material.set_shader_parameter("profile_kind", PROFILES.find(primitive))
	material.set_shader_parameter("paint", surface_color)
	material.set_shader_parameter("matte", matte_finish)
	material.set_shader_parameter("veil", veil)
	material.set_shader_parameter("belt", belt_speed != 0.0)
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## Tells the shader where the edges of a prism are. Returns its half size.
func _paint_edges(material: ShaderMaterial) -> Vector3:
	var box := Rect2(outline[0], Vector2.ZERO)
	var edges := PackedVector3Array()
	for i in mini(outline.size(), MOST_CORNERS):
		var corner := outline[i]
		box = box.expand(corner)
		var side := outline[(i + 1) % outline.size()] - corner
		var out := Vector2(side.y, -side.x).normalized()
		edges.append(Vector3(out.x, out.y, out.dot(corner)))
	material.set_shader_parameter("edges", edges)
	material.set_shader_parameter("edge_count", edges.size())
	material.set_shader_parameter("middle", box.get_center().y)
	return Vector3(box.size.x, box.size.y, dimensions.z) * 0.5

## Moves the pattern of a conveyor.
func run_belt(seconds: float) -> void:
	(material_override as ShaderMaterial).set_shader_parameter("belt_shift", belt_speed * seconds)

func _shape() -> Dictionary:
	return {"id":str(name),"primitive":primitive,"center":Vector3.ZERO,"size":dimensions,"radius":radius,"depth":depth,"outline":outline,"color":surface_color,"hazard":hazardous,"solid":solid,"belt":belt_speed}

func definition(root: Node3D) -> Dictionary:
	var pose := transform
	var ancestor := get_parent()
	while ancestor != root and ancestor is Node3D:
		pose = ancestor.transform * pose
		ancestor = ancestor.get_parent()
	var result := _shape()
	result.center = pose.origin
	result.transform = pose
	return result

static func collect(root: Node) -> Array[PrimitivePiece]:
	var found: Array[PrimitivePiece] = []
	for child in root.get_children():
		if child is PrimitivePiece:
			found.append(child)
		found.append_array(collect(child))
	return found
