extends SceneTree
# Diagnostic, no timing threshold. Use --fixed-fps 60 --disable-vsync.
# Measure the real moving room separately from a deterministic sweep of its hulls.
func _initialize() -> void:
	call_deferred("_run")

func _summary(values: Array[float]) -> String:
	if values.is_empty():
		return "n/a"
	values.sort()
	return "%.3f/%.3f/%.3f" % [values[values.size() / 2], values[floori(values.size() * 0.95)], values.back()]

func _run() -> void:
	for index in [0, 3, 4]:
		var course := load(GameEntry.CATALOG.chapters[0].courses[index].run_path) as RunMode
		for stage in course.stages:
			await _sample(course, stage)
	quit()

func _sample(course: RunMode, stage: CourseStage) -> void:
	var level := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	level.mode = course.duplicate() as RunMode
	level.mode.stages = [stage]
	root.add_child(level)
	# Match the splash warm-up. Otherwise the first bomb fade includes shader
	# compilation that normally happens before the player reaches the menu.
	if course.card.course_id == "light" and stage == course.stages[0]:
		await BombField.prepare_rendering(level.diorama.scene_viewport, level.diorama.camera)
	var sweep: Array[float] = []
	var field := level.field
	for i in 240:
		field.angle = TAU * i / 240.0
		field.offset_x = stage.disk_travel * sin(field.angle)
		var start := Time.get_ticks_usec()
		field.update_projection(false)
		sweep.append((Time.get_ticks_usec() - start) * 0.001)
	level.restart()
	var frames: Array[float] = []
	var airborne: Array[float] = []
	var worst_step := 0.0
	var result_frame := 0.0
	var last := Time.get_ticks_usec()
	var direction := 1 if level.player.position.x < 270 else -1
	var jumps := PackedInt32Array()
	level.player.jumped.connect(func(_air: bool) -> void: jumps.append(Engine.get_physics_frames()))
	for i in 264:
		if level.session.state == RunSession.State.FINISHED:
			break
		if i % 74 == 0:
			level.hud.touch_actions[7] = "right" if direction > 0 else "left"
			direction = -direction
		if i % 74 in [4, 25]:
			level.hud._activate("jump")
		var before := level.player.position
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i >= 24 and level.session.state == RunSession.State.RUNNING:
			var ms := (now - last) * 0.001
			frames.append(ms)
			if ms > 19.0:
				print("SLOW ", stage.resource_path.get_file(), " frame=", i, " ms=", snappedf(ms, 0.1), " clock=", snappedf(level.session.elapsed, 0.01), " pickups=", level.session.total_stars, " bombs=", level.bombs.active.size(), " hint=", level.hud.stage_hint.visible)
			if not level.player.is_on_floor():
				airborne.append(ms)
			worst_step = maxf(worst_step, absf(level.player.position.x - before.x))
		elif level.session.state == RunSession.State.FINISHED:
			result_frame = (now - last) * 0.001
		last = now
	print("STAGE ", stage.resource_path.get_file(), " projection=", _summary(sweep), " frame=", _summary(frames), " air=", _summary(airborne), " result_ms=", result_frame, " jumps=", jumps.size(), " max_dx=", snappedf(worst_step, 0.01))
	paused = false
	level.queue_free()
	await process_frame
