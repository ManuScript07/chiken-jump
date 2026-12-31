class_name ArcadeTideTests
extends SceneTree
## The tide as an event of the endless mode.

const TICK := 1.0 / 60.0
var failures := 0
var level: ChickenLevel
var harbor: ArcadeFormation

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func wait(ticks: int) -> void:
	for i in ticks:
		await physics_frame

func _run() -> void:
	var rules := preload("res://assets/modes/arcade.tres") as ArcadeRules
	for shape in rules.formations:
		if shape.tide != null:
			harbor = shape
	check(harbor != null and rules.is_playable(), "one of the normal formations has a tide")
	_test_rules(rules)
	level = preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	level.mode = (load("res://assets/modes/timed.tres") as RunMode).duplicate()
	level.mode.arcade = _only(rules, harbor)
	root.add_child(level)
	level.feedback.sounds_enabled = false
	level.feedback.haptics_enabled = false
	await _test_event()
	await _test_end()
	_test_dry_steps()
	level.queue_free()
	await process_frame
	print("RESULT: ", failures, " failures")
	quit(1 if failures else 0)

func _only(rules: ArcadeRules, shape: ArcadeFormation) -> ArcadeRules:
	var profile := rules.duplicate() as ArcadeRules
	var set: Array[ArcadeFormation] = [shape]
	profile.formations = set
	return profile

func _test_rules(rules: ArcadeRules) -> void:
	var broken := harbor.duplicate() as ArcadeFormation
	broken.beats = 3
	broken.tide = harbor.tide.duplicate() as TidePattern
	broken.tide.high = 4.0
	check(not _only(rules, broken).is_playable(), "a tide longer than its formation is refused")
	broken = harbor.duplicate() as ArcadeFormation
	broken.countermove = rules.formations[1].countermove
	check(broken.countermove != null and not _only(rules, broken).is_playable(), "toys may not be rebuilt under the water")

func _until(condition: Callable, limit := 1200) -> bool:
	for i in limit:
		if condition.call():
			return true
		level.session.remaining = RunSession.DURATION
		await physics_frame
	return false

func _test_event() -> void:
	var arcade := level.arcade
	var view := level.diorama.projection_canvas.tide
	check(await _until(func() -> bool: return arcade.tide != null), "the formation brings its tide")
	check(arcade.tide_time == 0.0 and not level.field.arcade_rig.settled(), "the clock of the water waits for the toys")
	await wait(2)
	check(view.pattern == arcade.tide and view.visible and level.bombs.active.is_empty(), "the water is ready and the bombs leave")
	await _until(func() -> bool: return arcade.tide_time > 0.0)
	check(level.field.arcade_rig.settled(), "the water starts after the last toy has stopped")
	arcade.anchors = PackedVector2Array([Vector2(45.0, 558.0), Vector2(495.0, 558.0)])
	level.session.targets = arcade.anchors.duplicate()
	level.session.collected.resize(2)
	level.session.collected.fill(false)
	# Hold the hero above the water, away from the stars.
	level.player.enabled = false
	level.player.set_physics_process(false)
	level.player.position = Vector2(270.0, 250.0)
	await _until(func() -> bool: return arcade.tide_time > arcade.tide.calm + arcade.tide.rise)
	var dry := true
	for i in 2:
		var goal := level.session.targets[i]
		dry = dry and goal.y < arcade.tide.surface_at(arcade.tide_time) - 20.0 and LevelDesign.top_at(goal.x, level.field.polygons) < LevelDesign.WALL_ORIGIN.y - arcade.tide.height
	check(dry and absf(level.session.targets[0].x - level.session.targets[1].x) >= ArcadeDirector.GOAL_GAP - 1.0, "stars float to dry shadows and stay apart")
	var section := arcade.section
	level.arcade.advance_formation(level.rotation_phase + 40, level.field.arcade_rig)
	check(arcade.section == section, "the toys stay while the water is up")
	await _until(func() -> bool: return arcade.tide == null)
	await wait(2)
	check(not view.visible, "the water is gone")
	check(await _until(func() -> bool: return arcade.section > section), "the next formation follows")

	level.restart()
	arcade = level.arcade
	await _until(func() -> bool: return arcade.tide != null)
	section = arcade.section
	var tower := 0
	for i in level.field.pieces.size():
		if level.field.pieces[i].id == "RoundedRoof":
			tower = i
	# A hero who never leaves the roof of the tower holds it back.
	var held := func() -> bool:
		var roof := level.field.rectangles[tower]
		level.player.position = Vector2(roof.get_center().x, roof.position.y - 16.0)
		level.player.velocity = Vector2.ZERO
		return arcade.section > section
	check(await _until(held, 900) and level.session.state == RunSession.State.RUNNING, "a hero in the way of a toy cannot stop the run of the formations")
	check(arcade.tide_time == 0.0, "the tide of the blocked formation is skipped")

func _test_end() -> void:
	level.player.set_physics_process(true)
	level.player.enabled = true
	level.restart()
	await wait(5)
	var view := level.diorama.projection_canvas.tide
	check(level.arcade.tide == null and not view.visible, "a restart leaves no water")
	var arcade := level.arcade
	await _until(func() -> bool: return arcade.tide != null and arcade.tide_time > 0.0)
	level.player.position = Vector2(20.0, 584.0)
	arcade.tide_time = arcade.tide.calm + arcade.tide.rise * 0.5
	var before := arcade.tide.level_at(arcade.tide_time)
	arcade._drain()
	check(absf(arcade.tide.level_at(arcade.tide_time) - before) < 0.01 and arcade.tide.level_at(arcade.tide_time + 0.1) < before, "hard turns the water back without a jump")
	arcade.tide_time = arcade.tide.calm - 0.5
	arcade._drain()
	check(arcade.tide == null, "hard cancels water that has not come yet")
	level.restart()
	arcade = level.arcade
	await _until(func() -> bool: return arcade.tide != null and arcade.tide_time > 0.0)
	level.player.position = Vector2(20.0, 584.0)
	arcade.tide_time = arcade.tide.calm + arcade.tide.rise
	await wait(3)
	check(level.session.state == RunSession.State.FINISHED and level.session.end_reason == RunSession.EndReason.FLOOD, "the water ends the run")
	paused = false

## From every point of the floor a dry step is close and low enough for one jump.
func _test_dry_steps() -> void:
	var worst := 0.0
	for turn in 72:
		var dry := PackedFloat32Array()
		for piece in LevelDesign.describe_installation(level.diorama.installation):
			var shape := piece.duplicate()
			shape.transform = harbor.pose(piece, 0.8)
			if shape.transform.origin.y <= 0.01:
				continue
			var hull := LevelDesign.projected_polygon(shape, deg_to_rad(turn * 5.0))
			var box := LevelDesign.polygon_bounds(hull)
			var top := LevelDesign.WALL_ORIGIN.y - box.position.y
			if box.size.x >= 44.0 and top > harbor.tide.height + 14.0 and top < 112.0:
				dry.append(box.get_center().x)
		for x in range(30, 511, 40):
			var closest := INF
			for place in dry:
				closest = minf(closest, absf(place - x))
			worst = maxf(worst, closest)
	print("farthest dry step: ", worst)
	check(worst < SquarePlayer.SPEED * harbor.tide.warning, "a dry step is always within the warning time")
