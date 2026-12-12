class_name DiskDiorama
extends Control

const DESIGN = preload("res://scripts/level_design.gd")
const ROOM_FOV := 38.0
const CAMERA_REST_Y := 4.0
const CAMERA_FOLLOW_Y := 205.0
const ROOM_MSAA_SETTING := "game/rendering/room_msaa"
var scene_viewport: SubViewport
var scene_container: TextureRect
var rotor: Node3D
var wall_viewport: SubViewport
var projection_canvas: ProjectionCanvas
var camera: Camera3D
var key_light: SpotLight3D
var room_wall: MeshInstance3D
var room_floor: MeshInstance3D
var piece_nodes: Array[MeshInstance3D] = []
var floor_reflection: PlanarReflection
var disk_reflection: PlanarReflection
var disk_surface: MeshInstance3D
var installation: Node3D
var assembly: Tween
var palette_motion: Tween
var wall_player: SquarePlayer
var simulation_paused := false
var _room_effect_active := false

func _ready() -> void:
	# Move the camera before the planar captures copy its transform.
	process_priority = -110
	position = Vector2.ZERO
	size = Vector2(540,960)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	wall_viewport = SubViewport.new()
	wall_viewport.size = DESIGN.WALL_TEXTURE_SIZE
	wall_viewport.world_2d = World2D.new()
	wall_viewport.transparent_bg = true
	wall_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(wall_viewport)
	projection_canvas = ProjectionCanvas.new()
	projection_canvas.position = -Vector2(DESIGN.WALL_CROP_X,DESIGN.WALL_CROP_Y)
	wall_viewport.add_child(projection_canvas)
	var container := TextureRect.new()
	scene_container = container
	container.size = size
	container.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	container.stretch_mode = TextureRect.STRETCH_SCALE
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	var viewport := SubViewport.new()
	scene_viewport = viewport
	viewport.size = Vector2i(540,960)
	viewport.own_world_3d = true
	# Godot 4.7.2 leaks framebuffers with tiled MSAA and SSAO (godotengine/godot#124643).
	viewport.msaa_3d = ProjectSettings.get_setting_with_override(ROOM_MSAA_SETTING) as Viewport.MSAA
	viewport.positional_shadow_atlas_size = 4096
	viewport.positional_shadow_atlas_16_bits = true
	viewport.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	viewport.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	viewport.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)
	container.texture = viewport.get_texture()
	var world := Node3D.new()
	world.name = "Room"
	viewport.add_child(world)
	_build_environment(world)
	_build_room(world)
	_build_installation(world)
	_build_lighting(world)
	_build_reflections()
	get_viewport().size_changed.connect(_resize_view)
	_resize_view()
	_sync_viewport_updates()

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
	fill.light_cull_mask = 3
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
	surface.albedo_texture = wall_viewport.get_texture()
	surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	overlay.material_override = surface
	overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(overlay)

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
	disk.material_override = _room_material(Color("44384a"),0.32,true)
	turntable.add_child(disk)
	return turntable

func blend_palette(mode: RunMode) -> void:
	if palette_motion:
		palette_motion.kill()
	var wall := room_wall.material_override as ShaderMaterial
	var ground := room_floor.material_override as ShaderMaterial
	var from_wall: Color = wall.get_shader_parameter("base_color")
	var from_ground: Color = ground.get_shader_parameter("base_color")
	palette_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var apply := func(t: float) -> void:
		_apply_palette(from_wall.lerp(mode.wall_color, t), from_ground.lerp(mode.floor_color, t))
	palette_motion.tween_method(apply, 0.0, 1.0, 0.42)

func set_palette(mode: RunMode) -> void:
	if palette_motion:
		palette_motion.kill()
	_apply_palette(mode.wall_color, mode.floor_color)

func _apply_palette(wall_color: Color, floor_color: Color) -> void:
	var wall := room_wall.material_override as ShaderMaterial
	var floor_surface := room_floor.material_override as ShaderMaterial
	wall.set_shader_parameter("base_color", wall_color)
	floor_surface.set_shader_parameter("base_color", floor_color)
	floor_surface.set_shader_parameter("wall_bounce_color", key_light.light_color * wall_color / Color("cfc4b1"))

func slide_installation(scene: PackedScene, direction: int) -> Tween:
	var travel := 4.6 * direction
	if scene == null:
		var reveal := _slide_tween()
		reveal.tween_property(rotor, "position:x", DESIGN.RIG_CENTER.x - travel, 0.44)
		reveal.chain().tween_callback(_hide_preview)
		return reveal
	if not rotor.visible:
		show_installation(scene)
		rotor.position.x = DESIGN.RIG_CENTER.x + travel
		rotor.show()
		var reveal := _slide_tween()
		reveal.tween_property(rotor, "position:x", DESIGN.RIG_CENTER.x, 0.44)
		return reveal
	var incoming := _new_rotor(rotor.get_parent())
	var new_disk := incoming.get_child(0) as MeshInstance3D
	new_disk.material_override = disk_surface.material_override
	var new_installation := scene.instantiate() as Node3D
	incoming.add_child(new_installation)
	var incoming_pieces: Array[MeshInstance3D] = []
	incoming_pieces.assign(PrimitivePiece.collect(new_installation))
	var mirrors := _disk_sources()
	mirrors.append_array(incoming_pieces)
	disk_reflection.set_sources(mirrors)
	mirrors = mirrors.duplicate()
	mirrors.append_array([disk_surface, new_disk])
	floor_reflection.extra_plain_disk = new_disk
	floor_reflection.set_sources(mirrors)
	incoming.position.x += travel
	incoming.rotation.y = -0.22 * direction
	var slide := _slide_tween()
	slide.tween_property(rotor, "position:x", DESIGN.RIG_CENTER.x - travel, 0.44)
	slide.tween_property(incoming, "position:x", DESIGN.RIG_CENTER.x, 0.44)
	slide.tween_property(incoming, "rotation:y", 0.0, 0.44).set_trans(Tween.TRANS_SINE)
	slide.chain().tween_callback(_finish_slide.bind(incoming, new_disk, new_installation, incoming_pieces))
	return slide

func _slide_tween() -> Tween:
	return create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

func _hide_preview() -> void:
	rotor.hide()
	rotor.position.x = DESIGN.RIG_CENTER.x

func _finish_slide(incoming: Node3D, disk: MeshInstance3D, body: Node3D, pieces: Array[MeshInstance3D]) -> void:
	rotor.queue_free()
	rotor = incoming
	disk_surface = disk
	installation = body
	piece_nodes = pieces
	floor_reflection.plain_disk = disk
	floor_reflection.extra_plain_disk = null
	floor_reflection.set_sources(_floor_sources())
	disk_reflection.set_sources(_disk_sources())

func _set_installation(scene: PackedScene) -> void:
	if is_instance_valid(installation):
		rotor.remove_child(installation)
		installation.queue_free()
	installation = scene.instantiate()
	rotor.add_child(installation)
	piece_nodes.clear()
	for object in PrimitivePiece.collect(installation):
		piece_nodes.append(object)
	if floor_reflection!=null:
		floor_reflection.set_sources(_floor_sources())
		disk_reflection.set_sources(_disk_sources())

func show_installation(scene: PackedScene) -> void:
	if assembly!=null and assembly.is_valid():
		assembly.kill()
	_set_installation(scene)

func rebuild_installation(scene: PackedScene, initial_angle: float, duration: float, finished: Callable) -> void:
	assembly = create_tween().set_parallel()
	var destination := rotor.rotation.y+angle_difference(rotor.rotation.y,initial_angle)
	assembly.tween_method(set_angle,rotor.rotation.y,destination,duration*0.45).set_trans(Tween.TRANS_SINE)
	assembly.tween_property(rotor,"position",DESIGN.RIG_CENTER,duration*0.45).set_trans(Tween.TRANS_SINE)
	for i in piece_nodes.size():
		var piece := piece_nodes[i]
		var delay := float(i)*duration*0.018
		var raised := piece.position + Vector3(piece.position.x*0.2,1.8+i*0.18,0.0)
		assembly.tween_property(piece,"position",raised,duration*0.35).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		assembly.tween_property(piece,"scale",piece.scale*0.02,duration*0.25).set_delay(delay+duration*0.10).set_ease(Tween.EASE_IN)
	assembly.chain().tween_callback(_assemble_installation.bind(scene,initial_angle,duration*0.55,finished))

func _assemble_installation(scene: PackedScene, initial_angle: float, duration: float, finished: Callable) -> void:
	_set_installation(scene)
	set_angle(initial_angle)
	assembly = create_tween().set_parallel()
	for i in piece_nodes.size():
		var piece := piece_nodes[i]
		var rest := piece.position
		var rest_scale := piece.scale
		piece.position += Vector3(rest.x*0.2,1.8+i*0.18,0.0)
		piece.scale *= 0.02
		assembly.tween_property(piece,"position",rest,duration*0.8).set_delay(float(i)*duration*0.04).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		assembly.tween_property(piece,"scale",rest_scale,duration*0.65).set_delay(float(i)*duration*0.04).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	assembly.chain().tween_callback(finished)

func _build_lighting(world: Node3D) -> void:
	key_light = SpotLight3D.new()
	key_light.name = "SideLight"
	key_light.position = DESIGN.LIGHT_POSITION
	key_light.light_color = Color("fff0dc")
	key_light.light_energy = 1.2
	key_light.light_cull_mask = 7
	key_light.light_specular = 0.0
	key_light.spot_range = 35.0
	# Spend existing atlas texels on the visible wall instead of the unused outer cone.
	# Matched falloff preserves the broad room lighting; the filter width is unchanged.
	key_light.spot_attenuation = 0.095
	key_light.spot_angle = 34.0
	key_light.shadow_enabled = true
	key_light.shadow_bias = 0.015
	key_light.shadow_normal_bias = 0.02
	key_light.shadow_blur = 0.5
	world.add_child(key_light)
	key_light.look_at(DESIGN.canvas_to_wall(Vector2(270,450)),Vector3.UP)
	# Broad bounced room light illuminates the floor without exposing a spotlight cone.
	var floor_light := OmniLight3D.new()
	floor_light.name = "FloorBounce"
	floor_light.position = Vector3(0,5,1.5)
	floor_light.light_color = Color("d3ccda")
	floor_light.light_energy = 0.85
	floor_light.omni_range = 24.0
	floor_light.omni_attenuation = 0.7
	floor_light.light_cull_mask = 3
	floor_light.shadow_caster_mask = 1
	floor_light.shadow_enabled = true
	floor_light.shadow_bias = 0.005
	floor_light.shadow_normal_bias = 0.01
	floor_light.shadow_blur = 0.7
	world.add_child(floor_light)

func _build_reflections() -> void:
	floor_reflection = PlanarReflection.new()
	floor_reflection.name = "FloorReflection"
	add_child(floor_reflection)
	var floor_texture := floor_reflection.setup(camera,DESIGN.FLOOR_Y,_floor_sources(),disk_surface,true)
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
	add_child(disk_reflection)
	var disk_texture := disk_reflection.setup(camera,DESIGN.RIG_CENTER.y,_disk_sources())
	var disk_material := disk_surface.material_override as ShaderMaterial
	disk_material.set_shader_parameter("reflection_texture",disk_texture)
	disk_material.set_shader_parameter("reflection_strength",0.4)
	disk_material.set_shader_parameter("reflection_blur",0.7)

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
	if not is_instance_valid(wall_player):
		return
	var goal := camera_height_for(wall_player.position.y) if wall_player.visible else CAMERA_REST_Y
	# Rise with the jump and settle back more slowly as the player descends.
	camera.position.y = maxf(goal,move_toward(camera.position.y,goal,delta*5.0))

# Preserve the original composition and perspective, extending the room on taller
# or wider displays. Rendering is bounded independently of the device pixel count.
func _resize_view() -> void:
	size = get_viewport_rect().size
	var aspect := size.x/maxf(size.y,1.0)
	var target := Vector2(540,540/aspect) if aspect<=0.5625 else Vector2(960*aspect,960)
	target *= minf(1.0,sqrt(800000.0/(target.x*target.y)))
	scene_container.size = size
	scene_viewport.size = Vector2i(target.round())
	if aspect<=0.5625:
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.fov = rad_to_deg(2.0*atan(tan(deg_to_rad(ROOM_FOV)*0.5)*0.5625))
	else:
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.fov = ROOM_FOV
	floor_reflection.refresh_size()
	disk_reflection.refresh_size()
	if simulation_paused:
		_sync_viewport_updates()

func set_simulation_paused(value: bool) -> void:
	simulation_paused = value
	_sync_viewport_updates()

func set_room_effect_active(value: bool) -> void:
	_room_effect_active = value
	_sync_viewport_updates()

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	match what:
		NOTIFICATION_VISIBILITY_CHANGED:
			_sync_viewport_updates()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			if simulation_paused:
				_sync_viewport_updates()

func _sync_viewport_updates() -> void:
	var mode := SubViewport.UPDATE_DISABLED
	if is_visible_in_tree():
		mode = SubViewport.UPDATE_ONCE if simulation_paused else SubViewport.UPDATE_ALWAYS
	for viewport: SubViewport in [scene_viewport,wall_viewport,floor_reflection.viewport,disk_reflection.viewport]:
		viewport.render_target_update_mode = mode
	if mode == SubViewport.UPDATE_ONCE and _room_effect_active:
		scene_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func set_angle(value: float) -> void:
	if rotor != null:
		rotor.rotation.y = value

func set_pose(angle: float, offset: Vector3) -> void:
	set_angle(angle)
	rotor.position = DESIGN.RIG_CENTER + offset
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
