class_name RenderQualityTests
extends SceneTree

const DESIGN = preload("res://scripts/level_design.gd")
var failures := 0

func _initialize() -> void:
	# Pixel checks compare a buffer of the size of the window.
	ProjectSettings.set_setting("game/rendering/desktop_density", 1)
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ",message)
	else:
		failures += 1
		printerr("FAIL: ",message)

func _surface_normals_match(primitive: String, points: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array) -> bool:
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var b := points[indices[i + 1]]
		var c := points[indices[i + 2]]
		var face_normal := (c - a).cross(b - a).normalized()
		var curved := is_zero_approx(face_normal.z) and (primitive == "cylinder" or (primitive == "half_cylinder" and face_normal.y < 0.0))
		for j in range(i, i + 3):
			var index := indices[j]
			var point := points[index]
			var expected := -Vector3(point.x, point.y, 0.0).normalized() if curved else face_normal
			if normals[index].distance_to(expected) > 0.001:
				return false
	return true

func _face_luma(frame: Image, camera: Camera3D, cube: PrimitivePiece, axis: Vector3) -> float:
	var center := cube.to_global(axis * cube.dimensions * 0.5)
	var pixel := Vector2i(camera.unproject_position(center).floor())
	var total := 0.0
	for y in range(-1, 2):
		for x in range(-1, 2):
			total += frame.get_pixelv(pixel + Vector2i(x, y)).get_luminance()
	return total / 9.0

func _check_paint(view: DiskDiorama) -> void:
	# The reference cube at 45 degrees shows its top and two side faces.
	# Project their centers so the test excludes edge highlights and reflections.
	view.show_installation(DESIGN.INSTALLATION_SCENE)
	view.set_pose(PI / 4.0, Vector3.ZERO, true)
	for i in 6:
		await RenderingServer.frame_post_draw
	var frame := view.scene_viewport.get_texture().get_image()
	var cube := view.installation.get_node("BeigeCube") as PrimitivePiece
	var top := _face_luma(frame, view.camera, cube, Vector3.UP)
	var left := _face_luma(frame, view.camera, cube, Vector3.LEFT)
	var right := _face_luma(frame, view.camera, cube, Vector3.BACK)
	print("Paint luma top/left/right: ", Vector3(top, left, right))
	check(right - top > 0.14, "the bright side stays distinct from the top of the cube")
	check(right - left > 0.06, "side lighting separates the two vertical faces")
	check(right > 0.58 and top > 0.34, "paint stays bright without crushing the darker plane")

# Compare the material on visible pixels with a supersampled image of the
# same pose. Only the test allocates a larger room, once per sequence.
func _check_thin_bevels(view: DiskDiorama) -> void:
	var viewport := view.scene_viewport
	var native := viewport.size
	if OS.has_feature("mobile") or native != Vector2i(540, 960):
		return
	var piece := view.installation.get_node("WoodenStick") as PrimitivePiece
	var samples: Array[PackedVector2Array] = []
	var native_luma := PackedFloat32Array()
	var squared_error := 0.0
	var bias := 0.0
	var count := 0
	for scale_factor in [1, 2]:
		viewport.size = native * scale_factor
		for i in 12:
			view.set_pose(deg_to_rad(38.0 + i * 2.5), Vector3.ZERO, true)
			for tick in 4:
				await RenderingServer.frame_post_draw
			var frame := viewport.get_texture().get_image()
			if scale_factor == 1:
				samples.append(_beam_pixels(view.camera, piece))
			else:
				frame.shrink_x2()
			for pixel in samples[i]:
				var luma := frame.get_pixelv(pixel).get_luminance()
				if scale_factor == 1:
					native_luma.append(luma)
					continue
				var diff := native_luma[count] - luma
				squared_error += diff * diff
				bias += diff
				count += 1
	viewport.size = native
	var rms := sqrt(squared_error / maxf(count, 1))
	var drift := absf(bias / maxf(count, 1))
	print("Beam samples=", count, " rms=", rms, " bias=", drift)
	check(count > 2000 and rms < 0.04, "the moving stick tracks the supersampled reference")
	check(drift < 0.01, "antialiasing preserves mean stick brightness")

func _beam_pixels(camera: Camera3D, beam: PrimitivePiece) -> PackedVector2Array:
	var points := PackedVector2Array()
	var bounds := Rect2(camera.unproject_position(beam.global_position), Vector2.ZERO)
	var aabb := beam.mesh.get_aabb()
	for i in 8:
		var p := camera.unproject_position(beam.to_global(aabb.get_endpoint(i)))
		points.append(p)
		bounds = bounds.expand(p)
	var hull := Geometry2D.convex_hull(points)
	var pixels := PackedVector2Array()
	for y in range(floori(bounds.position.y), ceili(bounds.end.y)):
		for x in range(floori(bounds.position.x), ceili(bounds.end.x)):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), hull):
				pixels.append(Vector2(x, y))
	return pixels

func _run() -> void:
	var cylinder := preload("res://scenes/primitives/cylinder.tscn").instantiate() as PrimitivePiece
	root.add_child(cylinder)
	var surface := cylinder.mesh.surface_get_arrays(0)
	check(_surface_normals_match("cylinder", surface[Mesh.ARRAY_VERTEX], surface[Mesh.ARRAY_NORMAL], surface[Mesh.ARRAY_INDEX]), "cylinder caps stay flat and the closing segment is smooth")
	cylinder.free()
	var vertices := 0
	var triangles := 0
	var valid_meshes := true
	var valid_surface_normals := true
	for piece in DESIGN.pieces():
		var arrays := PrimitiveGeometry.mesh(piece).surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		vertices += points.size()
		triangles += indices.size()/3
		valid_meshes = valid_meshes and points.size()==normals.size() and not indices.is_empty()
		for normal in normals:
			valid_meshes = valid_meshes and normal.is_finite() and absf(normal.length()-1.0)<0.001
		for index in indices:
			valid_meshes = valid_meshes and index>=0 and index<points.size()
		if valid_meshes:
			valid_surface_normals = valid_surface_normals and _surface_normals_match(piece.primitive, points, normals, indices)
	check(valid_meshes,"indexed meshes retain valid normalized shading data")
	check(valid_meshes and valid_surface_normals, "planar faces have constant normals and the roof arc has radial normals")
	check(vertices<564 and triangles==188,"vertex deduplication adds no triangles")
	print("Reference installation: ",vertices," indexed vertices; ",triangles," triangles")
	var level: ChickenLevel = load("res://scenes/main.tscn").instantiate()
	root.add_child(level)
	await process_frame
	level.field.running = false
	level.player.enabled = false
	level.field.angle = PI/4.0
	level.field.update_projection(true)
	for i in 8:
		await RenderingServer.frame_post_draw
	var view := level.diorama
	var viewport := view.camera.get_viewport()
	var quality := root.get_node("RoomQuality") as RoomRenderController
	var expected_msaa := quality.room_msaa()
	check(viewport.msaa_3d == expected_msaa, "the room uses the platform's multisampling setting")
	check(quality.room_msaa() == Viewport.MSAA_4X, "desktop uses four coverage samples")
	check(view.floor_reflection.viewport.msaa_3d == Viewport.MSAA_DISABLED and view.disk_reflection.viewport.msaa_3d == Viewport.MSAA_DISABLED, "mirrors do not allocate MSAA buffers")
	check(viewport.positional_shadow_atlas_size==4096 and viewport.positional_shadow_atlas_16_bits,"shadow atlas retains the baseline memory budget")
	check(viewport.size==Vector2i(540,960) and view.floor_reflection.viewport.size==Vector2i(180,320),"render target sizes have not increased")
	var filter_setting := "rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality"
	for setting in [filter_setting, filter_setting + ".mobile"]:
		check(ProjectSettings.get_setting(setting) == RenderingServer.SHADOW_QUALITY_SOFT_LOW, "keep the original lamp shadow filter for " + setting)
	var frame := viewport.get_texture().get_image()
	var wall := frame.get_pixel(80,250)
	var palette := level.mode.card.wall_color
	check(wall.r > wall.g and wall.g > wall.b and wall.b > palette.b and wall.g > palette.g, "the lamp brightens the warm starting palette")
	# Keep the original lighting reference independent of the selected course.
	var reference := CourseCard.new()
	reference.wall_color = Color("cfc4b1")
	view.set_palette(reference)
	for i in 4:
		await RenderingServer.frame_post_draw
	wall = viewport.get_texture().get_image().get_pixel(80,250)
	check(wall.r > wall.g and wall.g > wall.b and wall.b > 0.72 and wall.r - wall.b < 0.24, "the reference wall stays light cream")
	await _check_paint(view)
	await _check_thin_bevels(view)
	print("RESULT: ",failures," failures")
	quit(0 if failures==0 else 1)
