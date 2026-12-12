class_name PlanarReflection
extends Node

const CAPTURE_SIZE := Vector2i(180,320)
var viewport: SubViewport
var mirror_camera: Camera3D
var source_camera: Camera3D
var plane_height := 0.0
var sources: Array[MeshInstance3D] = []
var proxies: Array[MeshInstance3D] = []
var plain_disk: MeshInstance3D
var extra_plain_disk: MeshInstance3D
var captures_shadows := false

# An isolated capture world prevents reflective surfaces from sampling themselves.
# Meshes and materials are shared; only instance transforms are copied each frame.
func setup(source: Camera3D, height: float, captured: Array[MeshInstance3D], disk: MeshInstance3D = null, shadow_source: Light3D = null) -> ViewportTexture:
	source_camera = source
	plane_height = height
	sources = captured
	plain_disk = disk
	captures_shadows = shadow_source != null and shadow_source.shadow_enabled
	viewport = SubViewport.new()
	viewport.name = "Capture"
	viewport.size = CAPTURE_SIZE
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	# Only the floor capture needs the wall silhouette; its atlas is deliberately small.
	viewport.positional_shadow_atlas_size = 1024 if captures_shadows else 0
	viewport.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	var environment := WorldEnvironment.new()
	environment.environment = source.get_world_3d().environment.duplicate()
	environment.environment.ssao_enabled = false
	world.add_child(environment)
	for child in source.get_parent().get_children():
		if child is Light3D:
			var light := child.duplicate() as Light3D
			light.shadow_enabled = captures_shadows and child == shadow_source
			world.add_child(light)
	_build_proxies(world)
	mirror_camera = Camera3D.new()
	mirror_camera.name = "MirrorCamera"
	world.add_child(mirror_camera)
	mirror_camera.current = true
	sync_capture()
	return viewport.get_texture()

func set_sources(captured: Array[MeshInstance3D]) -> void:
	var world := mirror_camera.get_parent()
	var previous: Dictionary[MeshInstance3D, MeshInstance3D] = {}
	for i in sources.size():
		previous[sources[i]] = proxies[i]
	sources = captured
	proxies.clear()
	for object in sources:
		if previous.has(object):
			proxies.append(previous[object])
			previous.erase(object)
		else:
			_add_proxy(world, object)
	for proxy in previous.values():
		world.remove_child(proxy)
		proxy.queue_free()

func _build_proxies(world: Node) -> void:
	for object in sources:
		_add_proxy(world, object)

func _add_proxy(world: Node, object: MeshInstance3D) -> void:
	var proxy := MeshInstance3D.new()
	proxy.mesh = object.mesh
	proxy.layers = object.layers
	proxy.cast_shadow = object.cast_shadow
	proxy.material_override = object.material_override
	if object == plain_disk or object == extra_plain_disk:
		var matte := StandardMaterial3D.new()
		var surface := object.material_override as ShaderMaterial
		matte.albedo_color = surface.get_shader_parameter("base_color")
		matte.roughness = surface.get_shader_parameter("surface_roughness")
		proxy.material_override = matte
	# Capture worlds have an identity root. Never render a new proxy at the origin.
	proxy.transform = object.global_transform
	proxy.visible = object.is_visible_in_tree()
	world.add_child(proxy)
	proxies.append(proxy)

func refresh_size() -> void:
	if not is_instance_valid(source_camera):
		return
	var source_size := source_camera.get_viewport().get_visible_rect().size
	var ratio := source_size.x/maxf(1.0,source_size.y)
	var target := Vector2(180,180/ratio) if ratio<=0.5625 else Vector2(320*ratio,320)
	target *= minf(1.0,sqrt(90000.0/(target.x*target.y)))
	viewport.size = Vector2i(target.round())

func sync_capture() -> void:
	if viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	for i in sources.size():
		if not is_instance_valid(sources[i]):
			proxies[i].visible = false
			continue
		proxies[i].global_transform = sources[i].global_transform
		# frame_pre_draw runs after the scene tree flushes deferred transforms.
		proxies[i].force_update_transform()
		proxies[i].visible = sources[i].is_visible_in_tree()
		proxies[i].cast_shadow = sources[i].cast_shadow
		if proxies[i].mesh != sources[i].mesh:
			proxies[i].mesh = sources[i].mesh
		if sources[i] != plain_disk and sources[i] != extra_plain_disk and proxies[i].material_override != sources[i].material_override:
			proxies[i].material_override = sources[i].material_override
	var eye := source_camera.global_position
	var target := eye-source_camera.global_basis.z*10.0
	eye.y = plane_height*2.0-eye.y
	target.y = plane_height*2.0-target.y
	mirror_camera.global_position = eye
	mirror_camera.look_at(target,Vector3.UP)
	mirror_camera.force_update_transform()
	mirror_camera.fov = source_camera.fov
	mirror_camera.keep_aspect = source_camera.keep_aspect
	mirror_camera.near = source_camera.near
	mirror_camera.far = source_camera.far
