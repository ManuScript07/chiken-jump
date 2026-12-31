extends SceneTree

# Run with a real renderer, 540x960, fixed 60 fps. Keep the palette constant
# so a lighting change cannot conceal a missing frame of the reflected wall.
var failures := 0
var front := FrontRoom.new()

func _initialize() -> void:
	# Pixel checks compare a buffer of the size of the window.
	ProjectSettings.set_setting("game/rendering/desktop_density", 1)
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	print("PASS: " if ok else "FAIL: ", message)
	failures += int(not ok)

func _run() -> void:
	root.add_child(front)
	var modes: Array[RunMode] = []
	for card in GameEntry.CATALOG.all_courses():
		modes.append(load(card.run_path))
	front.show_modes(modes[0].preview())
	front.room.set_palette(modes[0].card)
	for i in 8:
		await RenderingServer.frame_post_draw
	for index in range(1, modes.size()):
		await _switch(modes[index], 1)
	for index in range(modes.size() - 2, -1, -1):
		await _switch(modes[index], -1)
	await _check_interpolated_frame()
	front.room.rotor.hide()
	for samples in [Viewport.MSAA_4X, Viewport.MSAA_2X, Viewport.MSAA_DISABLED]:
		front.room.scene_viewport.msaa_3d = samples
		for i in 4:
			await RenderingServer.frame_post_draw
		check(_junction_is_smooth(root.get_texture().get_image()), "the wall junction is smooth at sample mode %d" % samples)
	print("RESULT: ", failures, " failures")
	quit(0 if failures == 0 else 1)

func _check_interpolated_frame() -> void:
	var room := front.room
	room.set_pose(0.0, Vector3.ZERO, true)
	await RenderingServer.frame_post_draw
	await process_frame
	room.set_pose(1.0, Vector3(0.55, 0, 0), false)
	await RenderingServer.frame_post_draw
	var frame := room.scene_viewport.get_texture().get_image()
	var mirror := room.disk_reflection.viewport.get_texture().get_image()
	var offset := room.rotor.position - LevelDesign.RIG_CENTER
	room.set_pose(room.rotor.rotation.y, offset, true)
	for i in 3:
		await RenderingServer.frame_post_draw
	check(_delta(frame, room.scene_viewport.get_texture().get_image()) < 0.0005, "a moving frame matches its frozen pose")
	check(_delta(mirror, room.disk_reflection.viewport.get_texture().get_image()) < 0.0005, "the mirror shows the same pose without delay")

func _switch(mode: RunMode, direction: int) -> void:
	var room := front.room
	var floor_mirror := room.floor_reflection
	var before := _floor()
	front.switch_installation(mode.preview(), direction)
	var incoming := floor_mirror.extra_plain_disk
	var mirror_id := floor_mirror.proxies[floor_mirror.sources.find(incoming)].get_instance_id()
	await RenderingServer.frame_post_draw
	var first := _floor()
	await RenderingServer.frame_post_draw
	var second := _floor()
	check(_delta(first, before) < 0.003 and _delta(first, second) < 0.003, "reflection survives slide start " + mode.card.course_id)
	await front.slide.finished
	await RenderingServer.frame_post_draw
	var last := _floor()
	await RenderingServer.frame_post_draw
	check(_delta(last, _floor()) < 0.003, "reflection survives slide finish " + mode.card.course_id)
	var disk_index := floor_mirror.sources.find(room.disk_surface)
	check(floor_mirror.proxies[disk_index].get_instance_id() == mirror_id and floor_mirror.proxies.size() == room.piece_nodes.size() + 2, "only the incoming disk, pieces and wall remain " + mode.card.course_id)

func _floor() -> Image:
	return front.room.scene_viewport.get_texture().get_image().get_region(Rect2i(0, 540, 540, 40))

func _delta(a: Image, b: Image) -> float:
	var error := 0.0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			error += absf(a.get_pixel(x, y).get_luminance() - b.get_pixel(x, y).get_luminance())
	return error * 4.0 / (a.get_width() * a.get_height())

func _junction_is_smooth(frame: Image) -> bool:
	var center := Vector3(0, LevelDesign.FLOOR_Y, LevelDesign.WALL_Z)
	var row := roundi(front.room.camera.unproject_position(center).y)
	for y in range(row - 3, row + 4):
		for x in range(30, frame.get_width() - 30):
			if absf(frame.get_pixel(x, y).get_luminance() - frame.get_pixel(x - 1, y).get_luminance()) > 0.045:
				return false
	return true
