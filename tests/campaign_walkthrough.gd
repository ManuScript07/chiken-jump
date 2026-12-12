extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for course in GameEntry.DEFAULT_COURSES:
		for stage in course.stages:
			var id := stage.resource_path.get_file().get_basename()
			if OS.get_cmdline_user_args().is_empty() or id in OS.get_cmdline_user_args():
				await _play(course, stage, id)
	await create_timer(0.5).timeout
	print("RESULT: ", failures, " failures")
	quit(1 if failures else 0)

func _play(course: RunMode, stage: CourseStage, id: String) -> void:
	var level := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	level.mode = course.duplicate() as RunMode
	level.mode.stages = [stage]
	root.add_child(level)
	var times: Array[float] = []
	level.session.star_collected.connect(func(_i: int, _p: Vector2) -> void:
		times.append(snappedf(level.session.elapsed, 0.01)))
	var player := level.player
	if stage.ordered and level.session.collect(1):
		failures += 1
		printerr("FAIL: out-of-order pickup in ", id)
	for frame in 1800:
		await physics_frame
		if level.session.state == RunSession.State.FINISHED or level.session.mistakes > 0:
			break
		if level.session.state != RunSession.State.RUNNING:
			continue
		var index := level.session.collected.find(false)
		var offset := level.session.targets[index] - player.position
		level.hud.touch_actions.erase(21)
		if absf(offset.x) > 8.0:
			level.hud.touch_actions[21] = "right" if offset.x > 0 else "left"
		if player.is_on_floor() and (absf(offset.x) < 105.0 or player.is_on_wall()) and frame % 52 < 40:
			player.request_jump()
		elif player.air_jump_available and not player.is_on_floor() and player.velocity.y >= -70.0 and offset.y < -16.0 and absf(offset.x) < 110.0:
			player.request_jump()
	var won := level.session.end_reason == RunSession.EndReason.COURSE_COMPLETE
	if not won:
		failures += 1
	print("CHECK ", id, " ", "PASS" if won else "FAIL", " ", times, " pos ", player.position, " retries ", level.session.mistakes)
	paused = false
	level.queue_free()
	await process_frame
