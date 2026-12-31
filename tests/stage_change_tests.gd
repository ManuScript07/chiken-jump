extends SceneTree
## What the player sees between two stages and behind a pause.

const TICK := 1.0 / 60.0
const CATALOG: CampaignCatalog = preload("res://assets/campaign.tres")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func _run() -> void:
	await _test_first_pose()
	await _test_picker_pose()
	await _test_water_leaves()
	await _test_wind_leaves()
	await _test_hidden_prizes()
	_test_shown_targets()
	print("RESULT: ", failures, " failures")
	quit(1 if failures else 0)

func open(stages: Array[CourseStage]) -> ChickenLevel:
	var level := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	level.mode = RunMode.new()
	level.mode.card = preload("res://assets/catalog/spool.tres")
	level.mode.stages = stages
	root.add_child(level)
	level.feedback.sounds_enabled = false
	level.player.enabled = false
	return level

## Holds the hero above everything that could end the attempt.
func hold(level: ChickenLevel, ticks: int) -> void:
	for i in ticks:
		level.player.position = Vector2(270, 100)
		await physics_frame

func close(level: ChickenLevel) -> void:
	paused = false
	level.queue_free()
	await process_frame

## The farthest way of a toy between two moments, in pixels of the wall.
func _leap(before: Dictionary[Node3D, Transform3D]) -> float:
	var worst := 0.0
	for part in before:
		for corner: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.UP]:
			worst = maxf(worst, (part.transform * corner).distance_to(before[part] * corner) * LevelDesign.UNIT)
	return worst

func _poses(room: DiskDiorama) -> Dictionary[Node3D, Transform3D]:
	var poses: Dictionary[Node3D, Transform3D] = {}
	for child in room.installation.get_children():
		var part := child as MovingPart
		if part != null:
			poses[part] = part.transform
	return poses

func _test_first_pose() -> void:
	var room := DiskDiorama.new()
	root.add_child(room)
	var jumps := PackedStringArray()
	var machines := 0
	for card in CATALOG.all_courses():
		for stage in (load(card.run_path) as RunMode).stages:
			room._assemble_installation(stage.installation, 0.0, 0.1, func() -> void: pass, stage)
			if room.part_motion == null:
				continue
			machines += 1
			var shown := _poses(room)
			room.part_motion.sample(TICK, false)
			room.part_motion.display(1.0)
			var leap := _leap(shown)
			if leap > 12.0:
				jumps.append("%s %.0f px" % [stage.resource_path.get_file().get_basename(), leap])
	check(machines > 30 and jumps.is_empty(), "toys of %d stages are assembled where they start to move %s" % [machines, jumps])
	room.queue_free()
	await process_frame

func _test_picker_pose() -> void:
	var front := FrontRoom.new()
	root.add_child(front)
	await process_frame
	front.switch_installation(load("res://scenes/levels/slope.tscn"), 1)
	front.switch_installation(load("res://scenes/levels/engine.tscn"), 1)
	var motion_kept := true
	while front.is_sliding():
		await process_frame
	var shown := _poses(front.room)
	front.advance_preview(TICK)
	motion_kept = not shown.is_empty() and _leap(shown) < 12.0
	check(motion_kept, "a card does not jump when its slide is over")
	front.queue_free()
	await process_frame

func _test_water_leaves() -> void:
	var raft := load("res://scenes/levels/raft.tres") as CourseStage
	var level := open([raft, load("res://scenes/levels/slope.tres")])
	var view := level.diorama.tide
	var tide := raft.tide
	level.field.motion_time = tide.calm + tide.rise + tide.high * 0.5
	await hold(level, 3)
	check(view.visible and view.sea.visible, "the flood is on the wall and on the disk")
	for i in level.session.targets.size():
		level.session.collect(i)
	var frames := 0
	while view.visible and frames < 200:
		frames += 1
		await process_frame
	check(frames > 10 and frames < 50 and not view.sea.visible and level.active_stage == raft, "the water goes back before the next toys stand, in %d frames" % frames)
	level.restart()
	level.field.motion_time = tide.calm + tide.rise
	await hold(level, 3)
	check(view.visible and view.pattern == tide, "a restart during the change brings the tide back")
	await close(level)

func _test_wind_leaves() -> void:
	var stage := load("res://scenes/levels/breeze.tres") as CourseStage
	var level := open([stage, load("res://scenes/levels/slope.tres")])
	var streaks := level.diorama.projection_canvas.wind
	level.field.motion_time = stage.wind.calm + stage.wind.gust * 0.5
	await hold(level, 3)
	var force := absf(streaks._drift)
	for i in level.session.targets.size():
		level.session.collect(i)
	for i in 30:
		await process_frame
	check(force > 1.0 and streaks._drift == 0.0, "the streaks of the wind fade with the stage")
	await close(level)

func _test_hidden_prizes() -> void:
	var level := open([load("res://scenes/levels/perch.tres")])
	var drawn := [0]
	level.diorama.projection_canvas.goals.draw.connect(func() -> void: drawn[0] += 1)
	for i in 5:
		await process_frame
	drawn[0] = 0
	level.session.pause()
	for i in 5:
		await process_frame
	check(drawn[0] == 1, "a pause clears the eggs and the nest from the wall")
	await close(level)

## Between two ticks a star stands on its toy, and it never sweeps over the wall.
func _test_shown_targets() -> void:
	var run := RunSession.new()
	run.start(PackedVector2Array([Vector2(100, 100), Vector2(200, 100)]), false)
	check(run.shown_target(1) == Vector2(200, 100), "a new target is drawn where it is")
	run.keep_targets()
	run.targets[0] = Vector2(104, 100)
	run.targets[1] = Vector2(400, 300)
	var place := run.shown_target(0)
	check(place.x >= 100.0 and place.x <= 104.0 and place.y == 100.0, "a gliding target is drawn between two ticks")
	check(run.shown_target(1) == Vector2(400, 300), "a target that starts its way again jumps with its toy")
