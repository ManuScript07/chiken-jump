class_name RoomSurfaceTests
extends SceneTree

const DESIGN = preload("res://scripts/level_design.gd")
var failures := 0
var level: ChickenLevel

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

func luminance(color: Color) -> float:
	return color.r*0.2126+color.g*0.7152+color.b*0.0722

func settle() -> void:
	for i in 8:
		await RenderingServer.frame_post_draw

func changed_pixels(first: Image, second: Image, area: Rect2i) -> int:
	var changed := 0
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			if absf(luminance(first.get_pixel(x,y))-luminance(second.get_pixel(x,y)))>0.006:
				changed += 1
	return changed

func check_reflection_frame(capture: PlanarReflection) -> void:
	var marker := ColorRect.new()
	marker.size = Vector2(capture.viewport.size)
	marker.color = Color("e61924")
	capture.viewport.add_child(marker)
	await settle()
	var room_texture := level.diorama.scene_viewport.get_texture()
	var room_floor := Rect2i(0, 533, 540, 403)
	var initial := room_texture.get_image().get_region(room_floor).get_data()
	await process_frame
	marker.color = Color("21b8d1")
	await RenderingServer.frame_post_draw
	var first := room_texture.get_image().get_region(room_floor).get_data()
	await settle()
	var final := room_texture.get_image().get_region(room_floor).get_data()
	check(initial != final and first == final, "%s appears in the room on the frame it changes" % capture.name)
	marker.queue_free()

# Measure the rendered reflection, including projection and texture sampling.
# Transform equality alone cannot catch a low-resolution mirror holding a pose.
func check_disk_motion() -> void:
	var view := level.diorama
	var mirror := view.disk_reflection
	check(mirror.viewport.size.x * mirror.viewport.size.y <= PlanarReflection.CAPTURE_SIZE.x * PlanarReflection.CAPTURE_SIZE.y, "disk fits the original pixel budget")
	var marker := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.16, 0.18, 0.08)
	marker.mesh = box
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color.RED
	marker.material_override = paint
	root.add_child(marker)
	for piece in view.piece_nodes:
		piece.hide()
	mirror.set_sources([marker])
	var previous := 0.0
	var stalls := 0
	var worst_error := 0.0
	var largest_step := 0.0
	for tick in 75:
		await process_frame
		if tick == 50:
			view.set_process(false)
			view.camera.position.y += 0.6
		var offset := Vector3(0.32, 0.0, 0.25) if tick >= 25 else Vector3.ZERO
		view.set_pose(0.0, offset, true)
		marker.position = view.rotor.position + Vector3((tick % 25 - 12) * 0.004, 0.11, 0.0)
		await RenderingServer.frame_post_draw
		var expected := view.camera.unproject_position(marker.position - Vector3.UP * 0.22)
		var image := view.scene_viewport.get_texture().get_image()
		var weight := 0.0
		var center := Vector2.ZERO
		for y in range(int(expected.y) - 16, int(expected.y) + 17):
			for x in range(int(expected.x) - 16, int(expected.x) + 17):
				var color := image.get_pixel(x, y)
				var red := maxf(0.0, color.r - maxf(color.g, color.b) - 0.05)
				center += Vector2(x + 0.5, y + 0.5) * red
				weight += red
		center /= maxf(weight, 0.001)
		worst_error = maxf(worst_error, expected.distance_to(center))
		if tick % 25 != 0:
			stalls += int(center.x - previous < 0.05)
			largest_step = maxf(largest_step, center.x - previous)
		previous = center.x
	check(worst_error < 1.0, "disk tracks a moving marker on the same frame, error %.2f px" % worst_error)
	check(stalls < 3 and largest_step < 1.0, "subpixel motion on disk, %d stalls, largest step %.2f px" % [stalls, largest_step])
	marker.free()

func _run() -> void:
	level = load("res://scenes/main.tscn").instantiate()
	root.add_child(level)
	await process_frame
	level.field.running = false
	level.player.enabled = false
	var floor_material := level.diorama.room_floor.material_override as ShaderMaterial
	var wall_material := level.diorama.room_wall.material_override as ShaderMaterial
	var disk_material := level.diorama.disk_surface.material_override as ShaderMaterial
	var floor_reflection_strength: float = floor_material.get_shader_parameter("reflection_strength")
	check((level.diorama.key_light.light_cull_mask & level.diorama.room_floor.layers)!=0 and (level.diorama.key_light.light_cull_mask & level.diorama.room_wall.layers)!=0,"one key source illuminates both the floor and wall")
	var previous := PackedByteArray()
	for angle in [0.0,PI/4.0,PI/2.0]:
		level.field.angle = angle
		level.field.update_projection(true)
		await settle()
		for capture: PlanarReflection in [level.diorama.floor_reflection,level.diorama.disk_reflection]:
			check(absf(capture.mirror_camera.global_position.y-(capture.plane_height*2.0-level.diorama.camera.global_position.y))<0.001,"reflection camera mirrors its physical plane")
			var sample_point := Vector3(DESIGN.RIG_CENTER.x,capture.plane_height,DESIGN.RIG_CENTER.z+0.4)
			var main_uv := level.diorama.camera.unproject_position(sample_point)/Vector2(level.diorama.scene_viewport.size)
			var reflected_uv := capture.mirror_camera.unproject_position(sample_point)/Vector2(capture.viewport.size)
			var mapping := Vector4(1, 1, 0, 0)
			if capture == level.diorama.disk_reflection:
				mapping = disk_material.get_shader_parameter("reflection_uv")
			var sampled := Vector2(main_uv.x, 1.0 - main_uv.y) * Vector2(mapping.x, mapping.y) + Vector2(mapping.z, mapping.w)
			check(sampled.distance_to(reflected_uv)<0.001,"reflection texture registers with the real surface")
			var image := capture.viewport.get_texture().get_image()
			var red := 0
			var blue := 0
			for y in image.get_height():
				for x in image.get_width():
					var color := image.get_pixel(x,y)
					if color.a<0.5:
						continue
					if color.r>0.3 and color.r>color.g*1.5 and color.r>color.b*1.5:
						red += 1
					if color.b>0.3 and color.b>color.r*1.5 and color.b>color.g*1.1:
						blue += 1
			if capture == level.diorama.floor_reflection:
				check(red+blue>5 and capture.sources.has(level.diorama.disk_surface),"floor reflection includes visible figures and disk occlusion")
			else:
				check(red>5 and blue>5,"disk capture contains the real red and blue figures")
		var capture_frame := level.diorama.disk_reflection.viewport.get_texture().get_image().get_data()
		check(previous.is_empty() or previous!=capture_frame,"reflected figures update with disk rotation")
		previous = capture_frame
		var baseline := root.get_texture().get_image()
		floor_material.set_shader_parameter("reflection_strength",0.0)
		await settle()
		check(changed_pixels(baseline,root.get_texture().get_image(),Rect2i(0,535,540,270))>20,"floor reflection contributes to the final image")
		floor_material.set_shader_parameter("reflection_strength",floor_reflection_strength)
		disk_material.set_shader_parameter("reflection_strength",0.0)
		await settle()
		check(changed_pixels(baseline,root.get_texture().get_image(),Rect2i(150,620,330,180))>40,"disk reflection contributes to the final image")
		disk_material.set_shader_parameter("reflection_strength",0.4)
	await settle()
	var corner := Vector3(-3.6,DESIGN.FLOOR_Y,DESIGN.WALL_Z+0.15)
	var pixel := Vector2i(level.diorama.camera.unproject_position(corner))
	var shaded := luminance(root.get_texture().get_image().get_pixelv(pixel))
	floor_material.set_shader_parameter("corner_strength",0.0)
	wall_material.set_shader_parameter("corner_strength",0.0)
	await settle()
	var open_corner := luminance(root.get_texture().get_image().get_pixelv(pixel))
	check(open_corner-shaded>0.005,"wall-floor junction receives a soft local occlusion gradient")
	floor_material.set_shader_parameter("corner_strength",0.65)
	wall_material.set_shader_parameter("corner_strength",0.65)
	await check_reflection_frame(level.diorama.disk_reflection)
	await check_reflection_frame(level.diorama.floor_reflection)
	var turn := level.diorama.create_tween()
	turn.tween_method(level.diorama.set_angle, PI/2.0, PI, 0.2)
	var mirrors_follow := true
	while turn.is_running():
		await RenderingServer.frame_post_draw
		for capture: PlanarReflection in [level.diorama.disk_reflection, level.diorama.floor_reflection]:
			mirrors_follow = mirrors_follow and capture.proxies[0].global_transform.is_equal_approx(capture.sources[0].global_transform)
	check(mirrors_follow, "both mirrors follow the pose after each tween step")
	level.field.running = true
	await settle()
	var started := Time.get_ticks_usec()
	for i in 120:
		await RenderingServer.frame_post_draw
	var milliseconds := float(Time.get_ticks_usec()-started)/120000.0
	print("Native moving-scene frame time: ",snappedf(milliseconds,0.1)," ms")
	level.field.running = false
	await check_disk_motion()
	print("RESULT: ",failures," failures")
	quit(0 if failures==0 else 1)
