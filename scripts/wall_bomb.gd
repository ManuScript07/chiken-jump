class_name WallBomb
extends Node3D

const RADIUS := 18.0
const ARM_TIME := 0.44
const ARM_CLEARANCE := 10.0
const RENDER_LAYER := 8

var wall_point := Vector2.ZERO
var age := 0.0
var armed := false

@onready var model: Node3D = $Model
@onready var warning: MeshInstance3D = $Warning
@onready var model_size := model.scale

func _ready() -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = RENDER_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.scale = model_size * 0.20

func advance(delta: float, player: Rect2) -> bool:
	if armed:
		return touches(player)
	age += delta
	var progress := smoothstep(0.0, ARM_TIME, age)
	model.scale = model_size * lerpf(0.20, 1.0, progress)
	warning.scale = Vector3.ONE * (0.90 + 0.12 * sin(TAU * age / ARM_TIME))
	armed = age >= ARM_TIME and not touches(player.grow(ARM_CLEARANCE))
	warning.visible = not armed
	return false

func touches(player: Rect2) -> bool:
	var closest := wall_point.clamp(player.position, player.end)
	return wall_point.distance_squared_to(closest) <= RADIUS * RADIUS
