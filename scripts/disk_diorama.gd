class_name DiskDiorama
extends Control

const DESIGN = preload("res://scripts/level_design.gd")
const ROOM_FOV := 38.0
const CAMERA_REST_Y := 4.0
const CAMERA_FOLLOW_Y := 205.0
const RENDER_PROFILE := RoomRenderController.PROFILE
const SLIDE_DURATION := 0.44
const SLIDE_TRAVEL := 4.6
const NO_MOTION_TICK := -1
var _slide_progress := 0.0
var scene_viewport: SubViewport
var scene_container: TextureRect
var _junction := ShaderMaterial.new()
var rotor: Node3D
var wall_viewport: SubViewport
var projection_canvas: ProjectionCanvas
var tide := TideView.new()
var camera: Camera3D
var key_light: SpotLight3D
var room_wall: MeshInstance3D
var room_floor: MeshInstance3D
var piece_nodes: Array[MeshInstance3D] = []
var arcade_rig: ArcadeRig
var part_motion: InstallationMotion
var floor_reflection: PlanarReflection
var disk_reflection: PlanarReflection
var disk_surface: MeshInstance3D
## The coat of the current mode for every toy that comes to the disk.
var toy_veil := Color.TRANSPARENT
var installation: Node3D
var assembly: Tween
var palette_motion: Tween
var wall_player: SquarePlayer
var simulation_paused := false
var _room_effect_active := false
var _refresh_frozen_captures := false
var _previous_motion_angle := 0.0
var _motion_angle := 0.0
var _previous_motion_position := Vector3.ZERO
var _motion_position := Vector3.ZERO
var _motion_tick := NO_MOTION_TICK
@onready var _room_quality := get_node("/root/RoomQuality") as RoomRenderController

func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(RENDER_PROFILE.reference_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var container := TextureRect.new()
	scene_container = container
	_junction.shader = preload("res://shaders/room_junction.gdshader")
	container.material = _junction
	container.size = size
	container.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	container.stretch_mode = TextureRect.STRETCH_SCALE
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	var viewport := SubViewport.new()
	scene_viewport = viewport
	viewport.size = RENDER_PROFILE.reference_size
	viewport.own_world_3d = true
	viewport.positional_shadow_atlas_size = 4096
	viewport.positional_shadow_atlas_16_bits = true
	viewport.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	viewport.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	viewport.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)
	container.texture = viewport.get_texture()
	wall_viewport = SubViewport.new()
	wall_viewport.size = DESIGN.WALL_TEXTURE_SIZE
	wall_viewport.world_2d = World2D.new()
	wall_viewport.transparent_bg = true
	wall_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	scene_viewport.add_child(wall_viewport)
	projection_canvas = ProjectionCanvas.new()
	projection_canvas.position = -Vector2(DESIGN.WALL_CROP_X,DESIGN.WALL_CROP_Y)
	wall_viewport.add_child(projection_canvas)
	var world := Node3D.new()
	world.name = "Room"
	viewport.add_child(world)
	_build_environment(world)
	_build_room(world)
	_build_installation(world)
	_build_lighting(world)
	_build_reflections()
	get_viewport().size_changed.connect(_resize_view)
	_room_quality.memory_budget_reduced.connect(_resize_view)
	_resize_view()
	_sync_viewport_updates()
	RenderingServer.frame_pre_draw.connect(_prepare_render)

func _build_environment(world: Node3D) -> void:
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("252333")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("455fae")
	env.ambient_light_energy = 0.28
	env.ssao_enabled = true
	env.ssao_radius = 0.35
	env.ssao_intensity = 1.1
	env.ssao_light_affect = 0.15
	environment.environment = env
	world.add_child(environment)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-45,-35,0)
	fill.light_color = Color("9aaccf")
	fill.light_cull_mask = 3 | PrimitivePiece.SCENERY_LAYER
	fill.light_energy = 0.12
	world.add_child(fill)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = ROOM_FOV
	camera.position = Vector3(0.8,CAMERA_REST_Y,19.0)
	world.add_child(camera)
	camera.look_at(Vector3(0,1.3,-0.5),Vector3.UP)
	camera.current = true

func _build_room(world: Node3D) -> void:
	# The wall and floor share a real junction, rather than a framed screen.
	room_floor = _box(world,Vector3(0,DESIGN.FLOOR_Y-0.08,16),Vector3(80,0.16,40),_room_material(Color("8b7c88"),0.52,true))
	room_floor.name = "Floor"
	room_floor.layers = 2
	room_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room_wall = _box(world,Vector3(0,DESIGN.FLOOR_Y+12,DESIGN.WALL_Z-0.1),Vector3(80,24,0.2),_room_material(Color("cfc4b1"),0.92,false))
	room_wall.name = "Wall"
	room_wall.layers = 4
	room_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Only the avatar and collectibles are composited on the lit physical wall.
	# All silhouettes are real shadows cast by the meshes in the installation.
	var overlay := MeshInstance3D.new()
	overlay.name = "WallGameplay"
	var quad := QuadMesh.new()
	var dimensions := Vector2(DESIGN.WALL_TEXTURE_SIZE)
	quad.size = dimensions / DESIGN.SCALE
	overlay.mesh = quad
	var crop_start := Vector2(DESIGN.WALL_CROP_X,DESIGN.WALL_CROP_Y)
	overlay.position = DESIGN.canvas_to_wall(crop_start+dimensions*0.5)+Vector3(0,0,0.003)
	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# A transparent viewport holds colors that are multiplied by their alpha.
	# Plain mixing would multiply them again and turn soft trails gray.
	surface.blend_mode = BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA
	surface.albedo_texture = wall_viewport.get_texture()
	surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	overlay.material_override = surface
	overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(overlay)
	world.add_child(tide)
	world.add_child(tide.sea)

func _build_installation(world: Node3D) -> void:
	rotor = _new_rotor(world)
	disk_surface = rotor.get_child(0) as MeshInstance3D
	_set_installation(DESIGN.INSTALLATION_SCENE)

func _new_rotor(world: Node) -> Node3D:
	var turntable := Node3D.new()
	turntable.name = "Turntable"
	turntable.position = DESIGN.RIG_CENTER
	turntable.scale = Vector3.ONE * DESIGN.MODEL_SCALE
	world.add_child(turntable)
	var disk := MeshInstance3D.new()
	disk.name = "Disk"
	disk.mesh = DESIGN.disk_mesh()
	disk.position.y = -DESIGN.DISK_HEIGHT / 2.0
	var lacquer := _room_material(Color("44384a"),0.32,true)
	lacquer.set_shader_parameter("platter_radius", DESIGN.DISK_RADIUS)
	lacquer.set_shader_parameter("platter_height", DESIGN.DISK_HEIGHT)
	disk.material_override = lacquer
	turntable.add_child(disk)
	return turntable

func blend_palette(mode: CourseCard) -> void:
	toy_veil = mode.toy_veil
	blend_room_colors(mode.wall_color, mode.floor_color, 0.42)

func blend_room_colors(wall_color: Color, floor_color: Color, duration: float) -> void:
	if palette_motion:
		palette_motion.kill()
	var wall := room_wall.material_override as ShaderMaterial
	var ground := room_floor.material_override as ShaderMaterial
	var from_wall: Color = wall.get_shader_parameter("base_color")
	var from_ground: Color = ground.get_shader_parameter("base_color")
	palette_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var apply := func(t: float) -> void:
		_apply_palette(from_wall.lerp(wall_color, t), from_ground.lerp(floor_color, t))
	palette_motion.tween_method(apply, 0.0, 1.0, duration)

## A stage can have an evening of its own. Zero seconds change the room at once.
func paint_stage(mode: CourseCard, stage: CourseStage, duration: float) -> void:
	var wall := stage.wall_color if stage.wall_color.a > 0.0 else mode.wall_color
	var ground := stage.floor_color if stage.floor_color.a > 0.0 else mode.floor_color
	if duration > 0.0:
		blend_room_colors(wall, ground, duration)
		return
	if palette_motion:
		palette_motion.kill()
	_apply_palette(wall, ground)

func set_palette(mode: CourseCard) -> void:
	if palette_motion:
		palette_motion.kill()
	if toy_veil != mode.toy_veil:
		toy_veil = mode.toy_veil
		if installation != null:
			_collect_toys(installation)
	_apply_palette(mode.wall_color, mode.floor_color)

func _apply_palette(wall_color: Color, floor_color: Color) -> void:
	var wall := room_wall.material_override as ShaderMaterial
	var floor_surface := room_floor.material_override as ShaderMaterial
	wall.set_shader_parameter("base_color", wall_color)
	floor_surface.set_shader_parameter("base_color", floor_color)
	floor_surface.set_shader_parameter("wall_bounce_color", key_light.light_color * wall_color / Color("cfc4b1"))

func slide_installation(scene: PackedScene, direction: int) -> Tween:
	_motion_tick = NO_MOTION_TICK
	var travel := SLIDE_TRAVEL * direction
	if scene == null:
		var reveal := _slide_tween()
		reveal.tween_property(rotor, "position:x", DESIGN.RIG_CENTER.x - travel, SLIDE_DURATION)
		reveal.chain().tween_callback(_hide_preview)
		return reveal
	if not rotor.visible:
		show_installation(scene)
		rotor.position.x = DESIGN.RIG_CENTER.x + travel
		rotor.show()
		var reveal := _slide_tween()
		reveal.tween_property(rotor, "position:x", DESIGN.RIG_CENTER.x, SLIDE_DURATION)
		return reveal
	var incoming := _new_rotor(rotor.get_parent())
	incoming.position.x += travel
	incoming.rotation.y = -0.22 * direction
	var new_disk := incoming.get_child(0) as MeshInstance3D
	new_disk.material_override = disk_surface.material_override
	var new_installation := scene.instantiate() as Node3D
	incoming.add_child(new_installation)
	var incoming_pieces: Array[MeshInstance3D] = []
	incoming_pieces.assign(_collect_toys(new_installation))
	var incoming_motion := _bind_motion(new_installation, incoming_pieces)
	var mirrors := _disk_sources()
	mirrors.append_array(incoming_pieces)
	disk_reflection.set_sources(mirrors)
	mirrors = mirrors.duplicate()
	mirrors.append_array([disk_surface, new_disk])
	floor_reflection.extra_plain_disk = new_disk
	floor_reflection.set_sources(mirrors)
	_slide_progress = 0.0
	var slide := create_tween()
	slide.tween_method(_move_pair.bind(incoming, travel), 0.0, 1.0, SLIDE_DURATION)
	slide.tween_callback(_finish_slide.bind(incoming, new_disk, new_installation, incoming_pieces, incoming_motion))
	return slide

func _move_pair(t: float, incoming: Node3D, travel: float) -> void:
	# Seventh-order smoothstep also zeros jerk at both reflection handoffs.
	_slide_progress = t
	var offset := t * t * t * t * (35.0 + t * (-84.0 + t * (70.0 - 20.0 * t)))
	rotor.position.x = DESIGN.RIG_CENTER.x - travel * offset
	incoming.position.x = rotor.position.x + travel
	incoming.rotation.y = -0.22 * signf(travel) * (1.0 - offset)

func _slide_tween() -> Tween:
	return create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

## The original rotor still owns the room. Reverse both disks along their
## shared track, keeping their reflection proxies until the second one exits.
func return_installation(rate: float) -> Tween:
	var other := floor_reflection.extra_plain_disk.get_parent() as Node3D
	var distance := other.position.x - rotor.position.x
	var fraction := clampf((DESIGN.RIG_CENTER.x - rotor.position.x) / distance, 0.0, 1.0)
	var slope := _slide_progress * (1.0 - _slide_progress)
	var speed := 140.0 * slope * slope * slope * rate / SLIDE_DURATION
	var duration := lerpf(0.10, 0.26, sqrt(fraction))
	var tangent := minf(speed * duration, 3.0 * (1.0 - fraction))
	var move := func(t: float) -> void:
		var offset := fraction * (1.0 - smoothstep(0.0, 1.0, t)) + tangent * t * (1.0 - t) * (1.0 - t)
		rotor.position.x = DESIGN.RIG_CENTER.x - distance * offset
		other.position.x = rotor.position.x + distance
		other.rotation.y = -0.22 * signf(distance) * (1.0 - offset)
	var back := create_tween()
	back.tween_method(move, 0.0, 1.0, duration)
	back.tween_callback(_discard_incoming.bind(other))
	return back

func _discard_incoming(other: Node3D) -> void:
	other.queue_free()
	floor_reflection.extra_plain_disk = null
	floor_reflection.set_sources(_floor_sources())
	disk_reflection.set_sources(_disk_sources())

func _hide_preview() -> void:
	rotor.hide()
	_set_installation(null)
	rotor.position.x = DESIGN.RIG_CENTER.x

func _finish_slide(incoming: Node3D, disk: MeshInstance3D, body: Node3D, pieces: Array[MeshInstance3D], motion: InstallationMotion) -> void:
	rotor.queue_free()
	rotor = incoming
	disk_surface = disk
	installation = body
	piece_nodes = pieces
	part_motion = motion
	floor_reflection.plain_disk = disk
	floor_reflection.extra_plain_disk = null
	floor_reflection.set_sources(_floor_sources())
	disk_reflection.set_sources(_disk_sources())

func _set_installation(scene: PackedScene) -> void:
	if is_instance_valid(installation):
		rotor.remove_child(installation)
		installation.queue_free()
	installation = null
	part_motion = null
	piece_nodes.clear()
	if scene:
		installation = scene.instantiate()
		rotor.add_child(installation)
		piece_nodes.assign(_collect_toys(installation))
		part_motion = _bind_motion(installation, piece_nodes)
	if floor_reflection!=null:
		floor_reflection.set_sources(_floor_sources())
		disk_reflection.set_sources(_disk_sources())

## Parts take their first pose at once, so nothing jumps when they start to move.
func _bind_motion(body: Node3D, pieces: Array[MeshInstance3D]) -> InstallationMotion:
	var motion := InstallationMotion.bind_scene(body, pieces)
	if motion != null:
		motion.preview(0.0)
	return motion

func _collect_toys(body: Node3D) -> Array[PrimitivePiece]:
	var toys := PrimitivePiece.collect(body)
	for toy in toys:
		toy.veil = toy_veil
	return toys

func show_installation(scene: PackedScene) -> void:
	if assembly!=null and assembly.is_valid():
		assembly.kill()
	_set_installation(scene)

## Without a stage the parts keep the pose of the preview.
func rebuild_installation(scene: PackedScene, initial_angle: float, duration: float, finished: Callable, stage: CourseStage = null) -> void:
	_motion_tick = NO_MOTION_TICK
	assembly = create_tween().set_parallel()
	var destination := rotor.rotation.y+angle_difference(rotor.rotation.y,initial_angle)
	assembly.tween_method(set_angle,rotor.rotation.y,destination,duration*0.45).set_trans(Tween.TRANS_SINE)
	assembly.tween_property(rotor,"position",DESIGN.RIG_CENTER,duration*0.45).set_trans(Tween.TRANS_SINE)
	for i in piece_nodes.size():
		var piece := piece_nodes[i]
		var delay := duration * i * minf(0.018, 0.10 / maxi(1, piece_nodes.size() - 1))
		var raised := piece.position + Vector3(piece.position.x*0.2,1.8+i*0.18,0.0)
		assembly.tween_property(piece,"position",raised,duration*0.35).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		assembly.tween_property(piece,"scale",piece.scale*0.02,duration*0.25).set_delay(delay+duration*0.10).set_ease(Tween.EASE_IN)
	assembly.chain().tween_callback(_assemble_installation.bind(scene,initial_angle,duration*0.55,finished,stage))

func _assemble_installation(scene: PackedScene, initial_angle: float, duration: float, finished: Callable, stage: CourseStage) -> void:
	_set_installation(scene)
	if stage != null and part_motion != null:
		part_motion.open(stage)
	set_angle(initial_angle)
	assembly = create_tween().set_parallel()
	for i in piece_nodes.size():
		var piece := piece_nodes[i]
		var rest := piece.position
		var rest_scale := piece.scale
		var delay := duration * i * minf(0.04, 0.20 / maxi(1, piece_nodes.size() - 1))
		piece.position += Vector3(rest.x*0.2,1.8+i*0.18,0.0)
		piece.scale *= 0.02
		assembly.tween_property(piece,"position",rest,duration*0.8).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		assembly.tween_property(piece,"scale",rest_scale,duration*0.65).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	assembly.chain().tween_callback(finished)

func _build_lighting(world: Node3D) -> void:
	key_light = SpotLight3D.new()
	key_light.name = "SideLight"
	key_light.position = DESIGN.LIGHT_POSITION
	key_light.light_color = Color("fff0dc")
	key_light.light_energy = 1.2
	key_light.light_cull_mask = 7 | PrimitivePiece.SCENERY_LAYER
	key_light.shadow_caster_mask = 1
	key_light.light_specular = 0.0
	key_light.spot_range = 35.0
	# Spend existing atlas texels on the visible wall instead of the unused outer cone.
	# Matched falloff preserves the broad room lighting; the filter width is unchanged.
	key_light.spot_attenuation = 0.08
	key_light.spot_angle = 32.0
	key_light.shadow_enabled = true
	key_light.shadow_bias = 0.015
	key_light.shadow_normal_bias = 0.02
	key_light.shadow_blur = 0.5
	world.add_child(key_light)
	key_light.look_at(DESIGN.canvas_to_wall(Vector2(270,450)),Vector3.UP)
	# A broad downward spot lets Compatibility filter the floor shadow with one shadow map.
	var floor_light := SpotLight3D.new()
	floor_light.name = "FloorBounce"
	floor_light.position = Vector3(0,5,1.5)
	floor_light.light_color = Color("d3ccda")
	floor_light.light_energy = 0.85
	floor_light.spot_range = 24.0
	floor_light.spot_attenuation = 0.7
	floor_light.spot_angle = 66.0
	floor_light.spot_angle_attenuation = 0.035
	floor_light.light_cull_mask = 3 | PrimitivePiece.SCENERY_LAYER
	floor_light.shadow_caster_mask = 1 | PrimitivePiece.SCENERY_LAYER
	floor_light.shadow_enabled = true
	floor_light.shadow_bias = 0.012
	floor_light.shadow_normal_bias = 0.01
	floor_light.shadow_blur = 0.7
	world.add_child(floor_light)
	floor_light.look_at(floor_light.position + Vector3(0.0, -1.0, 0.18), Vector3.FORWARD)

func _build_reflections() -> void:
	# Nested viewports render before the room that samples their textures.
	floor_reflection = PlanarReflection.new()
	floor_reflection.name = "FloorReflection"
	scene_viewport.add_child(floor_reflection)
	var floor_texture := floor_reflection.setup(camera,DESIGN.FLOOR_Y,_floor_sources(),disk_surface,key_light)
	var floor_material := room_floor.material_override as ShaderMaterial
	floor_material.set_shader_parameter("reflection_texture",floor_texture)
	floor_material.set_shader_parameter("reflection_strength",0.3)
	floor_material.set_shader_parameter("reflection_blur",2.4)
	floor_material.set_shader_parameter("reflection_fade_distance",3.5)
	# A low-cost diffuse approximation complements the physically mirrored wall.
	floor_material.set_shader_parameter("wall_bounce_color",key_light.light_color)
	floor_material.set_shader_parameter("wall_bounce_strength",key_light.light_energy*1.5)
	floor_material.set_shader_parameter("wall_bounce_height",4.5)
	floor_material.set_shader_parameter("wall_bounce_width",7.0)
	disk_reflection = PlanarReflection.new()
	disk_reflection.name = "DiskReflection"
	scene_viewport.add_child(disk_reflection)
	var disk_texture := disk_reflection.setup(camera,DESIGN.RIG_CENTER.y,_disk_sources())
	var disk_material := disk_surface.material_override as ShaderMaterial
	disk_material.set_shader_parameter("reflection_texture",disk_texture)
	disk_material.set_shader_parameter("reflection_strength",0.4)
	disk_material.set_shader_parameter("reflection_blur",0.7)
	disk_reflection.focus_on_disk(disk_material, DESIGN.DISK_RADIUS * DESIGN.MODEL_SCALE)

func _prepare_render() -> void:
	if not is_inside_tree() or scene_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	if simulation_paused and not _refresh_frozen_captures:
		return
	_refresh_frozen_captures = false
	if _motion_tick != NO_MOTION_TICK and not simulation_paused:
		var has_current_sample := _motion_tick == Engine.get_physics_frames()
		var weight := Engine.get_physics_interpolation_fraction() if has_current_sample else 1.0
		if is_instance_valid(wall_player):
			wall_player.avatar.display_contact(weight)
		rotor.rotation.y = lerp_angle(_previous_motion_angle, _motion_angle, weight)
		rotor.position = _previous_motion_position.lerp(_motion_position, weight)
		if arcade_rig != null:
			arcade_rig.display(piece_nodes, weight)
		if part_motion != null:
			part_motion.display(weight)
		# Interpolation runs after the scene tree's normal transform flush.
		# Submit the exact pose sampled by both mirrors to the main pass too.
		disk_surface.force_update_transform()
		for piece in piece_nodes:
			piece.force_update_transform()
		if not has_current_sample:
			_motion_tick = NO_MOTION_TICK
	# Idle processing and tweens have finished, so both captures use the drawn pose.
	tide.sea.follow(rotor.position)
	disk_reflection.plane_height = rotor.position.y
	floor_reflection.sync_capture()
	disk_reflection.sync_capture(rotor.global_position, floor_reflection.extra_plain_disk != null)

func _disk_sources() -> Array[MeshInstance3D]:
	var objects := piece_nodes.duplicate()
	objects.append(room_wall)
	return objects

func _floor_sources() -> Array[MeshInstance3D]:
	var objects := _disk_sources()
	objects.append(disk_surface)
	return objects

func mount_gameplay(field: ShadowField, player: SquarePlayer, session: RunSession) -> void:
	wall_player = player
	projection_canvas.session = session
	field.reparent(projection_canvas,false)
	field.visible = false
	player.reparent(projection_canvas,false)
	projection_canvas.queue_redraw()

func camera_height_for(canvas_y: float) -> float:
	return CAMERA_REST_Y+maxf(0.0,CAMERA_FOLLOW_Y-canvas_y)*0.72/DESIGN.SCALE

func _process(delta: float) -> void:
	if not simulation_paused and is_visible_in_tree() and get_window().has_focus():
		if _room_quality.observe_frame(get_instance_id(), delta):
			_resize_room_buffer()
			_update_junction()
	if not is_instance_valid(wall_player):
		return
	var goal := camera_height_for(wall_player.position.y) if wall_player.visible else CAMERA_REST_Y
	# Rise with the jump and settle back more slowly as the player descends.
	var height := maxf(goal,move_toward(camera.position.y,goal,delta*5.0))
	if camera.position.y != height:
		camera.position.y = height
		_update_junction()

func _update_junction() -> void:
	var center := Vector3(0, DESIGN.FLOOR_Y, DESIGN.WALL_Z)
	var buffer := Vector2(scene_viewport.size)
	var a := camera.unproject_position(center + Vector3.LEFT) / buffer
	var b := camera.unproject_position(center + Vector3.RIGHT) / buffer
	var slope := (b.y - a.y) / (b.x - a.x)
	var left := a.y - slope * a.x
	_junction.set_shader_parameter("junction_y", Vector2(left, left + slope))

# Preserve the original composition and perspective, extending the room on taller
# or wider displays. Rendering is bounded independently of the device pixel count.
func _resize_view() -> void:
	size = get_viewport_rect().size
	var aspect := size.x/maxf(size.y,1.0)
	var reference_aspect: float = RENDER_PROFILE.reference_aspect()
	scene_container.size = size
	_resize_room_buffer()
	if aspect <= reference_aspect:
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(ROOM_FOV) * 0.5) * reference_aspect))
	else:
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.fov = ROOM_FOV
	floor_reflection.refresh_size()
	disk_reflection.refresh_size()
	_update_junction()
	if simulation_paused:
		_sync_viewport_updates()

func _resize_room_buffer() -> void:
	var samples := _room_quality.room_msaa()
	_junction.set_shader_parameter("smooth_shadows", samples == Viewport.MSAA_4X)
	if scene_viewport.msaa_3d != samples:
		scene_viewport.msaa_3d = samples
	var window := get_viewport() as Window
	var surface := window.size if window != null and window.size.x > 0 and window.size.y > 0 else Vector2i(size)
	var target := _room_quality.render_size(size, surface * RoomRenderController.surface_density())
	if scene_viewport.size != target:
		scene_viewport.size = target
	# Match projected markings to the room density without changing wall
	# coordinates, camera framing, colliders or the 3D multisample budget.
	var layer_size := Vector2i((Vector2(DESIGN.WALL_TEXTURE_SIZE) * RENDER_PROFILE.wall_scale(target)).round())
	if wall_viewport.size != layer_size:
		wall_viewport.size = layer_size
		var density := Vector2(layer_size) / Vector2(DESIGN.WALL_TEXTURE_SIZE)
		wall_viewport.canvas_transform = Transform2D.IDENTITY.scaled(density)

func set_simulation_paused(value: bool) -> void:
	simulation_paused = value
	if value:
		_motion_tick = NO_MOTION_TICK
		_room_quality.stop_observing(get_instance_id())
	_sync_viewport_updates()

func set_room_effect_active(value: bool) -> void:
	_room_effect_active = value
	_sync_viewport_updates()

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	match what:
		NOTIFICATION_VISIBILITY_CHANGED:
			if not is_visible_in_tree():
				_room_quality.stop_observing(get_instance_id())
			_sync_viewport_updates()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			_room_quality.stop_observing(get_instance_id())
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			if simulation_paused:
				_sync_viewport_updates()

func _sync_viewport_updates() -> void:
	var mode := SubViewport.UPDATE_DISABLED
	if is_visible_in_tree():
		mode = SubViewport.UPDATE_ONCE if simulation_paused else SubViewport.UPDATE_ALWAYS
	_refresh_frozen_captures = mode == SubViewport.UPDATE_ONCE
	for viewport: SubViewport in [scene_viewport,wall_viewport,floor_reflection.viewport,disk_reflection.viewport]:
		viewport.render_target_update_mode = mode
	if mode == SubViewport.UPDATE_ONCE and _room_effect_active:
		scene_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func set_angle(value: float) -> void:
	_motion_tick = NO_MOTION_TICK
	if rotor != null:
		rotor.rotation.y = value

func set_pose(angle: float, offset: Vector3, reset_motion: bool) -> void:
	# Keep physics at its existing tick rate. Only the displayed rig is interpolated.
	var target := DESIGN.RIG_CENTER + offset
	_motion_tick = NO_MOTION_TICK if reset_motion else Engine.get_physics_frames()
	_previous_motion_angle = angle if reset_motion else _motion_angle
	_previous_motion_position = target if reset_motion else _motion_position
	_motion_angle = angle
	_motion_position = target
	rotor.rotation.y = angle
	rotor.position = target
	if arcade_rig != null:
		arcade_rig.display(piece_nodes, 1.0)
	if part_motion != null:
		part_motion.display(1.0)
	disk_reflection.plane_height = rotor.position.y

func _box(parent: Node3D, location: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var object := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	object.mesh = mesh
	object.position = location
	object.material_override = material
	parent.add_child(object)
	return object

func _room_material(color: Color, roughness: float, is_floor: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/room_surface.gdshader")
	material.set_shader_parameter("base_color",color)
	material.set_shader_parameter("surface_roughness",roughness)
	material.set_shader_parameter("floor_surface",is_floor)
	material.set_shader_parameter("floor_height",DESIGN.FLOOR_Y)
	material.set_shader_parameter("wall_depth",DESIGN.WALL_Z)
	return material
