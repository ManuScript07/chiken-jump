class_name WallBomb
extends Node3D

const RADIUS := 18.0
const ARM_TIME := 0.44
const ARM_CLEARANCE := 10.0
const HOVER_PERIOD := 2.45
const HOVER_DISTANCE := Vector2(4.0, 5.0)
const MAX_YAW := deg_to_rad(20.0)
const WALL_DISTANCE := 0.34
const FADE_TIME := 0.22
const RENDER_LAYER := 8
const ENAMEL_FADE := preload("res://shaders/enamel_fade.gdshader")

@export var shell_finish: ShaderMaterial
@export var brass: StandardMaterial3D
@export var cord: StandardMaterial3D
@export var spark: QuadMesh

var anchor_point := Vector2.ZERO
var wall_point := Vector2.ZERO
var wall_camera: Camera3D
var trajectory: TimedSpawn
var lifetime := 0.0
var drop_delay := 0.0
var drop_speed := 0.0
var impact_point := Vector2.ZERO
var age := 0.0
var armed := false

@onready var model: Node3D = $Model
@onready var shell: MeshInstance3D = $"Model/Round body"
@onready var ember: MeshInstance3D = $"Model/Wick ember"
@onready var warning: MeshInstance3D = $Warning
@onready var model_size := model.scale
@onready var model_meshes := model.find_children("*", "MeshInstance3D", true, false)

func _ready() -> void:
	shell.material_override = shell_finish
	$"Model/Edge of collar".material_override = brass
	$"Model/Curved wick".material_override = cord
	# Reuse the authored tip transform and its draw call for a soft spark.
	ember.mesh = spark
	for mesh: MeshInstance3D in model_meshes:
		mesh.layers = RENDER_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.scale = model_size * 0.20
	wall_point = anchor_point
	_align_to_wall()

func _process(_delta: float) -> void:
	_align_to_wall()

func _align_to_wall() -> void:
	var on_wall := LevelDesign.canvas_to_wall(wall_point)
	var toward_camera := Vector3.BACK if wall_camera == null else wall_camera.global_position - on_wall
	global_position = on_wall + toward_camera * (WALL_DISTANCE / toward_camera.z)

func advance(delta: float, player: Rect2) -> bool:
	age += delta
	var phase := TAU * age / HOVER_PERIOD + anchor_point.x * 0.012
	if drop_speed > 0.0:
		var travel := (age - drop_delay) * drop_speed / (impact_point.y - anchor_point.y)
		wall_point = anchor_point.lerp(impact_point, clampf(travel, 0.0, 1.0))
	elif trajectory != null and trajectory.path != null:
		wall_point = trajectory.point_at(age)
	else:
		wall_point = anchor_point + Vector2(sin(phase), cos(phase)) * HOVER_DISTANCE
	model.rotation.y = sin(phase) * MAX_YAW
	if armed:
		return touches(player)
	var progress := smoothstep(0.0, ARM_TIME, age)
	model.scale = model_size * lerpf(0.20, 1.0, progress)
	warning.scale = Vector3.ONE * (0.90 + 0.12 * sin(TAU * age / ARM_TIME))
	armed = age >= maxf(ARM_TIME, drop_delay) and not touches(player.grow(ARM_CLEARANCE))
	warning.visible = not armed
	return false

func touches(player: Rect2) -> bool:
	var closest := wall_point.clamp(player.position, player.end)
	return wall_point.distance_squared_to(closest) <= RADIUS * RADIUS

# Retire the model in place during live play. Changing its material pass
# mid-frame stalls the Compatibility renderer on some GPUs.
func shrink_out() -> Tween:
	armed = false
	var motion := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(model, "scale", model.scale * 0.01, FADE_TIME)
	if warning.visible:
		motion.tween_property(warning, "scale", warning.scale * 0.01, FADE_TIME)
	return motion

func fade_out() -> Tween:
	armed = false
	var fade := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(model, "scale", model.scale * 0.72, FADE_TIME)
	for mesh: MeshInstance3D in model_meshes:
		_fade_mesh(mesh, fade)
	if warning.visible:
		_fade_mesh(warning, fade)
	return fade

func _fade_mesh(mesh: MeshInstance3D, fade: Tween) -> void:
	if mesh == shell or mesh == ember:
		var finish := mesh.get_active_material(0).duplicate() as ShaderMaterial
		if mesh == shell:
			finish.shader = ENAMEL_FADE
		finish.set_shader_parameter("opacity", 1.0)
		mesh.material_override = finish
		fade.tween_property(finish, "shader_parameter/opacity", 0.0, FADE_TIME)
		return
	for surface in mesh.mesh.get_surface_count():
		var original := mesh.get_active_material(surface) as StandardMaterial3D
		if original == null:
			continue
		# Compatibility blends material alpha instead of GeometryInstance3D transparency.
		var material := original.duplicate() as StandardMaterial3D
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material_override = null
		mesh.set_surface_override_material(surface, material)
		fade.tween_property(material, "albedo_color:a", 0.0, FADE_TIME)
