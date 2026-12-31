class_name SculptedLabel
extends MenuText

const LETTERING_FONT := preload("res://assets/fonts/Nunito.ttf")
const DEFAULT_DEPTH := 0.22
const TITLE_DEPTH := 0.29

var stable_baseline := false
var letter_depth := DEFAULT_DEPTH
## When positive, cache an uncolored relief at this point size. The canvas
## material supplies the color and bevel, even on the first frame of a press.
var relief_size := 0.0
var _cached_relief_size := 0.0
var viewport: SubViewport
var model: MeshInstance3D
var camera: Camera3D
var surface_material: ShaderMaterial
var arrow := 0
var raster_scale := 0.0
var render_dirty := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.positional_shadow_atlas_size = 0
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	get_viewport().size_changed.connect(_refresh_raster_if_needed)
	var world := Node3D.new()
	viewport.add_child(world)
	model = MeshInstance3D.new()
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface_material = ShaderMaterial.new()
	surface_material.shader = load("res://shaders/ui_solid.gdshader")
	surface_material.set_shader_parameter("face_highlight", GameArt.PALETTE.letter_highlight)
	surface_material.set_shader_parameter("side_dark", GameArt.PALETTE.letter_side_dark)
	surface_material.set_shader_parameter("side_light", GameArt.PALETTE.letter_side_light)
	model.material_override = surface_material
	world.add_child(model)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(0,-2.4,8)
	world.add_child(camera)
	camera.look_at(Vector3.ZERO,Vector3.UP)
	camera.current = true

func _label_size(bounds: AABB, em: float) -> Vector2:
	var pixel_scale := em / 0.48
	var height := em * 1.6
	if relief_size > 0.0:
		# The relief is centered on the mesh. Keep a small margin for the
		# outline instead of storing the unused font ascender/descender area.
		height = bounds.size.dot(camera.basis.y.abs()) * pixel_scale + 8.0
	return Vector2(ceilf(bounds.size.x * pixel_scale + 10.0), ceilf(height))

func configure(text_value: String, font_size: float, color: Color, direction: int = 0) -> void:
	var desired_raster_scale := _device_raster_scale()
	var relief := relief_size > 0.0
	var raster_changed := not is_equal_approx(raster_scale,desired_raster_scale) or not is_equal_approx(_cached_relief_size, relief_size)
	if value==text_value and is_equal_approx(point_size,font_size) and tint==color and arrow==direction and not raster_changed:
		return
	var new_mesh := model.mesh==null or value!=text_value or arrow!=direction or relief != (_cached_relief_size > 0.0)
	value = text_value
	point_size = font_size
	tint = color
	arrow = direction
	if relief and not new_mesh and not raster_changed:
		size = _label_size(model.mesh.get_aabb(), font_size)
		return
	_cached_relief_size = relief_size
	var em := relief_size if relief else font_size
	if new_mesh:
		if direction==0:
			var letters := TextMesh.new()
			letters.font = LETTERING_FONT
			letters.font_size = 48
			# Limit tessellation for small labels. Large display type retains
			# the fine contours used on the title screen.
			letters.curve_step = 2.0 if em <= 56.0 else 0.8
			letters.pixel_size = 0.01
			letters.depth = TITLE_DEPTH if relief else letter_depth
			letters.text = text_value
			model.mesh = letters
		else:
			model.mesh = _arrow_mesh(direction)
	var bounds := model.mesh.get_aabb()
	model.position = -bounds.get_center()
	size = _label_size(bounds, font_size)
	var raster_size := _label_size(bounds, em) if relief else size
	if stable_baseline:
		# TextMesh uses the same baseline across glyphs. Keep it fixed as digits change.
		model.position.y = 0.0
	raster_scale = desired_raster_scale
	var resolution := minf(raster_scale,minf(1536.0/raster_size.x,384.0/raster_size.y))
	viewport.size = Vector2i((raster_size*resolution).ceil())
	camera.size = raster_size.y / (em / 0.48)
	surface_material.set_shader_parameter("face_color",color)
	surface_material.set_shader_parameter("relief_depth", bounds.size.z if relief else 0.0)
	surface_material.set_shader_parameter("vertical_range", Vector2(bounds.position.y, bounds.end.y))
	_refresh_render_target()

func optical_center_y() -> float:
	# The center of the lowercase body excludes the descenders, e.g. in «время».
	# It lies halfway into the letter, so the visible side counts as well.
	var lowercase_center := model.to_global(Vector3(0, -0.042, 0))
	return camera.unproject_position(lowercase_center).y / viewport.size.y * size.y

func ink_height() -> float:
	# The orthographic label texture includes generous padding. Project
	# the mesh bounds, including the visible side, for optical spacing.
	return model.mesh.get_aabb().size.dot(camera.basis.y.abs()) * size.y / camera.size

func _device_raster_scale() -> float:
	if not OS.has_feature("mobile"):
		return 2.0
	var screen_scale := get_viewport().get_screen_transform().get_scale().x
	return clampf(screen_scale*1.25,2.0,3.0)

func _refresh_raster_if_needed() -> void:
	if model==null or model.mesh==null:
		return
	if not is_equal_approx(raster_scale,_device_raster_scale()):
		configure(value,point_size,tint,arrow)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			if is_node_ready():
				_refresh_render_target()
		NOTIFICATION_VISIBILITY_CHANGED:
			if is_visible_in_tree():
				_render_if_visible()
			elif viewport != null:
				viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _refresh_render_target() -> void:
	render_dirty = arrow != 0 or not value.is_empty()
	if not render_dirty:
		texture = null
	_render_if_visible()

func _render_if_visible() -> void:
	if not render_dirty or model == null or not is_visible_in_tree():
		return
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if DisplayServer.get_name() != "headless" and not RenderingServer.frame_post_draw.is_connected(_store_render):
		RenderingServer.frame_post_draw.connect(_store_render, CONNECT_ONE_SHOT)

func _store_render() -> void:
	if not render_dirty or not is_visible_in_tree():
		return
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty() or not image.get_used_rect().has_area():
		return
	# Keep displaying the last complete render if the driver clears the SubViewport.
	var cached := texture as ImageTexture
	if cached != null and cached.get_size() == Vector2(image.get_size()) and cached.get_format() == image.get_format():
		cached.update(image)
	else:
		texture = ImageTexture.create_from_image(image)
	render_dirty = false

func _arrow_mesh(direction: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := [Vector2(0.16*direction,0),Vector2(-0.16*direction,0.22),Vector2(-0.16*direction,-0.22)]
	var front: Array[Vector3] = []
	var back: Array[Vector3] = []
	for point: Vector2 in points:
		front.append(Vector3(point.x,point.y,0.11))
		back.append(Vector3(point.x,point.y,-0.11))
	_face(surface,front[0],front[1],front[2],Vector3.FORWARD*-1)
	_face(surface,back[2],back[1],back[0],Vector3.FORWARD)
	for i in 3:
		var next := (i+1)%3
		var middle: Vector2 = (points[i]+points[next])*0.5
		var normal := Vector3(middle.x,middle.y,0).normalized()
		_face(surface,front[i],back[i],back[next],normal)
		_face(surface,front[i],back[next],front[next],normal)
	surface.index()
	return surface.commit()

func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	var vertices := [a,b,c] if (b-a).cross(c-a).dot(normal)<0 else [a,c,b]
	for vertex: Vector3 in vertices:
		surface.set_normal(normal)
		surface.add_vertex(vertex)
