extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	print("PASS: " if ok else "FAIL: ", message)
	failures += int(not ok)

func _run() -> void:
	await _test_course()
	await _test_ride()
	print("RESULT: ", failures, " failures")
	quit(1 if failures else 0)

func _test_course() -> void:
	var level := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	level.mode = preload("res://assets/modes/spool.tres")
	root.add_child(level)
	var field := level.field
	var room := level.diorama
	var initial := field.polygons.duplicate()
	var matching := true
	for frame in 96:
		await physics_frame
		if frame % 8 != 0:
			continue
		room.part_motion.display(1.0)
		var pieces := LevelDesign.describe_installation(room.installation)
		for i in pieces.size():
			var expected := LevelDesign.projected_polygon_at(pieces[i], field.angle, field.offset)
			matching = matching and expected == field.polygons[i]
	check(matching and field.polygons != initial, "spool mesh and collision hulls share the same sampled pose")
	var clock := field.motion_time
	var frozen := field.polygons.duplicate()
	level.session.pause()
	for frame in 8:
		await physics_frame
	check(field.motion_time == clock and field.polygons == frozen, "pause freezes all moving pieces")
	level.session.resume()
	level.restart()
	check(field.motion_time == 0.0 and field.polygons == initial, "restart restores every hull and phase")
	for stage in level.mode.stages:
		for i in stage.stars.size():
			level.session.collect(i)
		for frame in 200:
			await physics_frame
			if level.session.state == RunSession.State.FINISHED or level.active_stage != stage:
				break
		if level.session.state == RunSession.State.FINISHED:
			break
		check(level.field.part_motion == room.part_motion and room.part_motion != null, "assembly replaces the active motion tracks")
	check(level.session.end_reason == RunSession.EndReason.COURSE_COMPLETE, "three-stage handoff reaches the result screen")
	paused = false
	level.queue_free()
	await process_frame

func _test_ride() -> void:
	var scene := Node3D.new()
	var group := MovingPart.new()
	group.travel = Vector3(0.26, 0.38, 0)
	group.position.y = 1.1
	group.period = 3.0
	group.axis = Vector3.BACK
	group.swing_degrees = 7.0
	group.pivot = Vector3(-0.2, 0, 0)
	scene.add_child(group)
	var beam := PrimitivePiece.new()
	beam.dimensions = Vector3(2.6, 0.2, 0.35)
	group.add_child(beam)
	var hazard := PrimitivePiece.new()
	hazard.hazardous = true
	hazard.position = Vector3(-1.1, 0.28, 0)
	hazard.dimensions = Vector3.ONE * 0.35
	group.add_child(hazard)
	root.add_child(scene)
	var field := ShadowField.new()
	root.add_child(field)
	field.use_installation(LevelDesign.describe_installation(scene))
	field.course = CourseStage.new()
	field.course.rotation_degrees_per_second = 0.0
	field.part_motion = InstallationMotion.bind_scene(scene, [beam, hazard])
	field.reset(0, 0)
	var player := SquarePlayer.new()
	player.shadow_field = field
	root.add_child(player)
	var x := 350.0
	player.reset_to(Vector2(x, LevelDesign.top_at(x, field.polygons) - SquarePlayer.BODY_SIZE.y * 0.5 - 1.0))
	var carried := true
	var bodies := field.platform_bodies.duplicate()
	var left := x
	var right := x
	var contact_error := 0.0
	var danger := field.rectangles[1].get_center()
	var moving_hazard := false
	for frame in 230:
		await physics_frame
		if frame < 5:
			continue
		var feet := player.bounds()
		var surface := minf(LevelDesign.top_at(feet.position.x, [field.polygons[0]]), LevelDesign.top_at(feet.end.x, [field.polygons[0]]))
		contact_error = maxf(contact_error, absf(surface - feet.end.y))
		carried = carried and player.is_on_floor() and player.support == bodies[0]
		left = minf(left, player.position.x)
		right = maxf(right, player.position.x)
		var center := field.rectangles[1].get_center()
		if center.distance_to(danger) > 25.0:
			moving_hazard = field.touches_hazard(Rect2(center - Vector2.ONE, Vector2.ONE * 2.0))
	check(moving_hazard and bodies == field.platform_bodies and bodies.size() == 1, "moving hazard uses its own hull without allocating a solid")
	check(carried and right - left > 40 and contact_error < 0.5, "cube follows a moving beam at its outer edge, worst gap %.2f px" % contact_error)
	player.request_jump()
	await physics_frame
	await physics_frame
	check(not player.is_on_floor() and player.support == null, "jump detaches from moving support")
	player.free()
	field.free()
	scene.free()
