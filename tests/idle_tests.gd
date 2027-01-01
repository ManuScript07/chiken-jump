extends SceneTree
## Nobody touches the controls. Every stage leaves time to look around, and nothing
## carries a standing hero through it. Nor does the light come to one who climbs a toy
## and stays there.

const LOOK_AROUND := 3.0
const IDLE := 15.0
const PLACES: Array[float] = [0.15, 0.5, 0.85]
const HALF := 15.0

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
	var level := _open(stage, card)
	var session := level.session
	for tick in int(IDLE * Engine.physics_ticks_per_second):
		await physics_frame
		if session.state == RunSession.State.FINISHED or session.awaiting_wave:
			break
	var over := session.state == RunSession.State.FINISHED
	check(not over or session.elapsed >= LOOK_AROUND, "%s leaves time to look around%s" % [title, ", over at %.1f s" % session.elapsed if over else ""])
	check(session.waves_completed == 0, title + " is not won without the player")
	if stage.goal == CourseStage.Goal.BEAM:
		_stand_on_toys(stage, level, title)
	paused = false
	level.queue_free()
	await process_frame

func _open(stage: CourseStage, card: CourseCard) -> ChickenLevel:
	var level := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	level.mode = RunMode.new()
	level.mode.stages = [stage]
	level.mode.card = card
	root.add_child(level)
	return level

## One hero on each part of each toy, until the time is over. Water ends the stay.
func _stand_on_toys(stage: CourseStage, level: ChickenLevel, title: String) -> void:
	var field := level.field
	field.reset(deg_to_rad(stage.start_angle_degrees), stage.rotation_at(0.0))
	var stays: Dictionary[Vector2, RunSession] = {}
	for index in field.pieces.size():
		for place in PLACES:
			if not field.polygons[index].is_empty():
				stays[Vector2(index, place)] = RunSession.new()
				stays[Vector2(index, place)].start(stage.route(), false)
	var step := 1.0 / Engine.physics_ticks_per_second
	var most := 0
	for tick in int(stage.time_limit / step):
		field._physics_process(step)
		var light := stage.beam_position(field.motion_time)
		for key: Vector2 in stays.keys():
			var box := field.rectangles[int(key.x)]
			var x := lerpf(box.position.x, box.end.x, key.y)
			var feet := Vector2(x, ShadowField.support_height(field.polygons[int(key.x)], x - HALF, x + HALF))
			if stage.tide != null and feet.y > stage.tide.surface_at(field.motion_time) + ChickenLevel.TIDE_TOLERANCE:
				stays.erase(key)
				continue
			stays[key].stay_in_beam(step, (feet + Vector2.UP * HALF).distance_to(light) < CourseStage.BEAM_RADIUS)
			most = maxi(most, stays[key].total_stars)
	check(most < stage.beam_seconds, "%s is not won by standing on a toy: %d of %d seconds" % [title, most, stage.beam_seconds])
