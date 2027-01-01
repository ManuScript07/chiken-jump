extends SceneTree
## Nobody touches the controls. Every stage leaves time to look around, and no
## light carries a standing hero through a stage.

const LOOK_AROUND := 3.0
const LONGEST_RIDE := 40.0

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	print("PASS: " if ok else "FAIL: ", message)
	failures += int(not ok)

func _run() -> void:
	var campaign: CampaignCatalog = load("res://assets/campaign.tres")
	for card in campaign.all_courses():
		var course: RunMode = load(card.run_path)
		for stage in course.stages:
			await _wait_on(stage, card)
	print("RESULT: %d failures" % failures)
	quit(failures)

func _wait_on(stage: CourseStage, card: CourseCard) -> void:
	var title := stage.resource_path.get_file().get_basename()
	var in_light := stage.goal == CourseStage.Goal.BEAM
	var level := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	level.mode = RunMode.new()
	level.mode.stages = [stage]
	level.mode.card = card
	root.add_child(level)
	var session := level.session
	for tick in int((LONGEST_RIDE if in_light else LOOK_AROUND) * Engine.physics_ticks_per_second):
		await physics_frame
		if session.state == RunSession.State.FINISHED:
			break
	var over := session.state == RunSession.State.FINISHED
	check(not over or session.elapsed >= LOOK_AROUND, "%s leaves time to look around%s" % [title, ", over at %.1f s" % session.elapsed if over else ""])
	if in_light:
		check(session.end_reason != RunSession.EndReason.COURSE_COMPLETE, title + " is not won by standing still")
	paused = false
	level.queue_free()
	await process_frame
