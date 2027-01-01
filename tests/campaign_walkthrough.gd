extends SceneTree

const PEOPLE := 8
var failures := 0
var _losses: Dictionary[String, int] = {}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# --probe reports sensitivity to a late first input, --people the results of
	# pilots that react and press late, --still the way past toys that stand
	# still. None of them is a failed solvability check.
	var filters := OS.get_cmdline_user_args()
	var probe := filters.has("--probe")
	filters.erase("--probe")
	var people := filters.has("--people")
	filters.erase("--people")
	var still := filters.has("--still")
	filters.erase("--still")
	var full_course := filters.has("--course")
	filters.erase("--course")
	filters.erase("--capture")
	var runs := 0
	for chapter in GameEntry.CATALOG.chapters:
		for card in chapter.courses:
			var course := load(card.run_path) as RunMode
			if not course or course.card != card or course.preview().resource_path != card.preview_path:
				printerr("FAIL: invalid catalog link ", card.course_id)
				failures += 1
				continue
			if full_course:
				if filters.is_empty() or card.course_id in filters or chapter.id in filters:
					await _play(course, null, card.course_id, 0)
					runs += 1
				continue
			for stage in course.stages:
				var id := stage.resource_path.get_file().get_basename()
				if not filters.is_empty() and not id in filters and not card.course_id in filters and not chapter.id in filters:
					continue
				await _play(course, stage, id, 0)
				runs += 1
				if probe:
					for delay: int in [30, 60, 90]:
						await _play(course, stage, id, delay)
				if people:
					await _survey(course, stage, id)
				if still:
					_losses.clear()
					var seconds: float = await _play(course, stage, id, 0, 100, true)
					print("STILL %s: %s" % [id, "%.1f s" % seconds if seconds > 0.0 else _losses.keys()[0]])
			# Only the whole level shows whether several stages fit into one clock.
			var shares_clock := course.stages.any(func(stage: CourseStage) -> bool: return stage.keeps_clock)
			if shares_clock and (filters.is_empty() or card.course_id in filters or chapter.id in filters):
				await _play(course, null, card.course_id, 0)
				runs += 1
	if runs == 0:
		printerr("FAIL: no stages or courses matched ", filters)
		failures += 1
	await create_timer(0.5).timeout
	print("RESULT: ", failures, " failures")
	quit(1 if failures else 0)

func _survey(course: RunMode, stage: CourseStage, id: String) -> void:
	var spans: Array[float] = []
	_losses.clear()
	for n in PEOPLE:
		var seconds: float = await _play(course, stage, id, 0, 100 + n * 7)
		if seconds > 0.0:
			spans.append(seconds)
	spans.sort()
	print("PEOPLE %s: %d of %d, median %.1f s, losses %s" % [id, spans.size(), PEOPLE, spans[spans.size() / 2] if spans else 0.0, _losses])

## Seconds of a victory, or zero.
func _play(course: RunMode, stage: CourseStage, id: String, delay: int, person := 0, still := false) -> float:
	var level := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	level.mode = course.duplicate() as RunMode
	if stage:
		level.mode.stages = [stage]
	root.add_child(level)
	var times: Array[float] = []
	level.session.star_collected.connect(func(_i: int, _p: Vector2) -> void:
		times.append(snappedf(level.session.elapsed, 0.01)))
	if level.session.ordered and level.session.collect(1):
		failures += 1
		printerr("FAIL: out-of-order pickup in ", id)
	var capture := "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	var pilot := StagePilot.new(level, person)
	for tick in 2700 * level.mode.stages.size():
		if still:
			level.field.motion_time = 0.0
		await physics_frame
		if level.session.state == RunSession.State.FINISHED:
			break
		pilot.play(delay)
		if capture and pilot.frame in [33, 75, 110]:
			var filename := "res://.godot/run-%s-%d-%d.png" % [id, level.session.wave_index + 1, pilot.frame]
			root.get_texture().get_image().save_png(filename)
	var won := level.session.end_reason == RunSession.EndReason.COURSE_COMPLETE and level.session.state == RunSession.State.FINISHED
	if person == 0:
		if not won and delay == 0:
			failures += 1
		var outcome := "PASS" if won else "FAIL"
		if not won and delay > 0:
			outcome = "RETRY" if level.session.state == RunSession.State.FINISHED else "INCOMPLETE"
		print("CHECK ", id, " delay=", delay, " ", outcome, " ", times, " elapsed=", snappedf(level.session.elapsed, 0.01), " reason=", RunSession.EndReason.keys()[level.session.end_reason])
	elif not won:
		var reason: String = RunSession.EndReason.keys()[level.session.end_reason] if level.session.state == RunSession.State.FINISHED else "STUCK"
		_losses[reason] = _losses.get(reason, 0) + 1
	var seconds := level.session.elapsed if won else 0.0
	paused = false
	level.queue_free()
	await process_frame
	return seconds
