extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# --probe reports sensitivity to a late first input. A missed probe is not
	# a failed solvability check: the pilot follows one fixed jump policy.
	var filters := OS.get_cmdline_user_args()
	var probe := filters.has("--probe")
	filters.erase("--probe")
	for card in GameEntry.CATALOG.all_courses():
		var course := load(card.run_path) as RunMode
		if not course or course.card != card or course.preview().resource_path != card.preview_path:
			printerr("FAIL: invalid catalog link ", card.course_id)
			failures += 1
			continue
		for stage in course.stages:
			var id := stage.resource_path.get_file().get_basename()
			if filters.is_empty() or id in filters:
				await _play(course, stage, id, 0)
				if probe:
					for delay: int in [30, 60, 90]:
						await _play(course, stage, id, delay)
	await create_timer(0.5).timeout
	print("RESULT: ", failures, " failures")
	quit(1 if failures else 0)

func _play(course: RunMode, stage: CourseStage, id: String, delay: int) -> void:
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
		if level.session.state == RunSession.State.FINISHED:
			break
		if frame < delay or level.session.state != RunSession.State.RUNNING or level.session.awaiting_wave:
			continue
		var index := level.session.collected.find(false)
		var offset := level.session.targets[index] - player.position
		level.hud.touch_actions.erase(21)
		if absf(offset.x) > 8.0:
			level.hud.touch_actions[21] = "right" if offset.x > 0 else "left"
		if player.is_on_floor() and (absf(offset.x) < 105.0 or player.is_on_wall()) and (frame - delay) % 52 < 40:
			player.request_jump()
		elif player.air_jump_available and not player.is_on_floor() and player.velocity.y >= -70.0 and offset.y < -16.0 and absf(offset.x) < 110.0:
			player.request_jump()
	var won := level.session.end_reason == RunSession.EndReason.COURSE_COMPLETE
	if not won and delay == 0:
		failures += 1
	var outcome := "PASS" if won else "FAIL"
	if not won and delay > 0:
		outcome = "RETRY" if level.session.state == RunSession.State.FINISHED else "INCOMPLETE"
	print("CHECK ", id, " delay=", delay, " ", outcome, " ", times, " elapsed=", snappedf(level.session.elapsed, 0.01), " reason=", RunSession.EndReason.keys()[level.session.end_reason])
	paused = false
	level.queue_free()
	await process_frame
