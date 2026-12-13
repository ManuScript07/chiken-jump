class_name RenderQualityTests
extends SceneTree

const DESIGN = preload("res://scripts/level_design.gd")
var failures := 0

func _initialize() -> void:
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
	var expected_msaa := quality.room_msaa(OS.has_feature("mobile"))
	check(viewport.msaa_3d == expected_msaa, "the room uses the platform's multisampling setting")
	check(quality.room_msaa(false) == Viewport.MSAA_4X, "desktop uses four coverage samples")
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
	print("RESULT: ",failures," failures")
	quit(0 if failures==0 else 1)
