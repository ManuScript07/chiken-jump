class_name GoalTests
extends SceneTree
## Rules of the stages that are not about collecting stars.

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func open(stage: CourseStage) -> ChickenLevel:
	var level := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	level.mode = RunMode.new()
	level.mode.card = preload("res://assets/catalog/spool.tres")
	level.mode.stages = [stage]
	root.add_child(level)
	return level

func close(level: ChickenLevel) -> void:
	paused = false
	level.queue_free()
	await process_frame

func wait(ticks: int) -> void:
	for i in ticks:
		await physics_frame

func _run() -> void:
	_test_session()
	_test_tide_rhythm()
	await _test_eggs()
	await _test_lanterns()
	await _test_beam()
	await _test_flood()
	await _test_sea()
	await _test_shade()
	await create_timer(0.3).timeout
	print("RESULT: ", failures, " failures")
	quit(1 if failures else 0)

func _test_session() -> void:
	var stage := CourseStage.new()
	stage.goal = CourseStage.Goal.EGGS
	stage.stars = PackedVector2Array([Vector2(1, 1), Vector2(2, 2)])
	stage.nest = Vector2(9, 9)
	check(stage.route() == PackedVector2Array([Vector2(1, 1), Vector2(9, 9), Vector2(2, 2), Vector2(9, 9)]) and stage.reward() == 2, "each egg is followed by the nest and gives one star")
	stage.goal = CourseStage.Goal.LANTERNS
	stage.fuse = 6.5
	check(stage.clock() == 6.5 and stage.route() == stage.stars, "lanterns replace the time limit with their own clock")
	stage.goal = CourseStage.Goal.BEAM
	stage.beam_seconds = 7
	stage.star_period = 4.0
	check(stage.route().size() == 7 and stage.reward() == 7, "each second in the light is a star")
	check(stage.beam_position(0.0) == Vector2(1, 1) and stage.beam_position(2.0) == Vector2(2, 2) and stage.beam_position(4.0) == Vector2(1, 1), "the light goes round its corners")

func _test_tide_rhythm() -> void:
	var tide := TidePattern.new()
	check(tide.level_at(0.0) == 0.0 and tide.level_at(tide.calm - 0.01) == 0.0, "calm water stays under the disk")
	check(tide.warning_at(tide.calm - tide.warning - 0.1) == 0.0 and tide.warning_at(tide.calm - 0.1) > 0.8, "ripples announce the water")
	check(is_equal_approx(tide.surface_at(tide.calm + tide.rise + 0.1), LevelDesign.WALL_ORIGIN.y - tide.height), "high water reaches its full height")
	check(tide.level_at(tide.period() + 0.1) == 0.0, "the rhythm repeats")
	for hz in [30, 60, 120]:
		for cycle in 2:
			var start := cycle * tide.period() + tide.calm
			var continuous := true
			for i in range(-1, int(hz * tide.rise)):
				var at: float = start + float(i) / hz
				continuous = continuous and maxf(tide.ripple_at(at), smoothstep(0.0, 0.2, tide.level_at(at))) > 0.95
			check(continuous, "the crest stays visible into the flood at %d Hz" % hz)
	tide.low = 30.0
	check(tide.depth_at(0.0) == 30.0 and is_equal_approx(tide.depth_at(tide.calm + tide.rise + 0.1), tide.height), "the tide comes and goes above water that stays")
	tide.low = tide.height
	check(tide.warning_at(tide.calm - 0.1) == 0.0, "a sea without a tide warns of nothing")

func _test_eggs() -> void:
	# The pickup must stay directly above the spawn, independent of moving perches.
	var stage := CourseStage.new()
	stage.installation = preload("res://scenes/levels/steps.tscn")
	stage.start = Vector2(44, 585)
	stage.rotation_degrees_per_second = 0.0
	stage.goal = CourseStage.Goal.EGGS
	stage.stars = PackedVector2Array([stage.start + Vector2(0, -40), stage.start])
	stage.nest = Vector2(270, 100)
	var level := open(stage)
	await wait(20)
	check(level.session.goal_stars == 2 and not level.session.collect(1), "an egg cannot reach the nest before it is picked up")
	level.player.request_jump()
	await wait(16)
	check(level.session.carrying and level.session.total_stars == 0, "touching an egg only picks it up")
	check(not level.hud._counts_stars() and level.hud.session.goal == CourseStage.Goal.EGGS, "the counter shows eggs during transport")
	check(not level.player.air_jump_available, "the hero with an egg has no second jump")
	level.player.position = stage.nest
	level.player.velocity = Vector2.ZERO
	await wait(2)
	check(not level.session.carrying and level.session.total_stars == 1, "the nest turns the egg into a star")
	check(level.player.allow_air_jump and not level.hud._counts_stars(), "delivery restores double jumps and keeps the egg counter")
	check(level.hud.star_flights.back().goal == CourseStage.Goal.EGGS, "the egg flies to its own counter")
	level.mode.stages.append(load("res://scenes/levels/engine.tres"))
	level.session.collect(2)
	level.session.collect(3)
	await wait(15)
	var targets := level.diorama.projection_canvas.goals
	check(level.session.awaiting_wave and not targets.visible and targets.stage == null and not targets.is_processing(), "the old nest retires before the next assembly")
	level.restart()
	await wait(12)
	check(targets.visible and targets.stage == stage, "restart during assembly cancels the previous fade")
	await close(level)

func _test_lanterns() -> void:
	var stage := (load("res://scenes/levels/wave.tres") as CourseStage).duplicate() as CourseStage
	stage.fuse = 1.5
	stage.stars = PackedVector2Array([Vector2(270, 100), Vector2(300, 100)])
	var level := open(stage)
	await wait(45)
	var before := level.session.remaining
	var origin := level.player.position
	level.player.position = stage.stars[0] + Vector2.UP * 30.0
	level._advance_targets(0.0)
	check(level.session.step == 0, "a lantern cannot light outside the star radius")
	level.player.position = stage.stars[0] + Vector2.UP * 25.0
	level._advance_targets(0.0)
	level.player.position = origin
	check(before < 1.0 and is_equal_approx(level.session.remaining, 1.5), "a lit lantern refills the clock")
	var view := level.diorama.projection_canvas.goals
	await wait(4)
	check(view._age > 0.0 and view._age < GoalView.APPEAR_TIME, "the second lantern starts its own reveal")
	await wait(96)
	check(level.session.end_reason == RunSession.EndReason.TIME and level.session.state == RunSession.State.FINISHED, "a lantern that goes out ends the stage")
	await close(level)

func _test_beam() -> void:
	var stage := (load("res://scenes/levels/beacon.tres") as CourseStage).duplicate() as CourseStage
	stage.stars = PackedVector2Array([stage.start, stage.start + Vector2(2, 0)])
	stage.beam_seconds = 2
	var level := open(stage)
	await wait(50)
	check(level.session.total_stars == 0 and level.session.beam_charge > 0.6, "the light charges a star gradually")
	var lamp := level.diorama.projection_canvas.goals.lamp
	check(lamp.distance_to(level.field.seats[StarSeat.LAMP]) < 0.1 and lamp.y < 500.0, "the light comes from the lamp of the lighthouse")
	level.player.position.x += 150.0
	var charge := level.session.beam_charge
	await wait(20)
	check(level.session.beam_charge < charge and level.session.beam_charge > charge - 0.25, "outside the light the charge drains slowly")
	level.player.position.x -= 150.0
	await wait(130)
	check(level.session.total_stars == 2 and level.session.end_reason == RunSession.EndReason.COURSE_COMPLETE, "the stage ends after the last second in the light")
	await close(level)

func _test_flood() -> void:
	var stage := (load("res://scenes/levels/beacon.tres") as CourseStage).duplicate() as CourseStage
	stage.goal = CourseStage.Goal.STARS
	stage.stars = PackedVector2Array([Vector2(270, 60)])
	stage.tide = TidePattern.new()
	stage.tide.calm = 2.0
	var level := open(stage)
	await wait(100)
	check(level.session.state == RunSession.State.RUNNING, "the warning does not hurt")
	await wait(60)
	check(level.session.end_reason == RunSession.EndReason.FLOOD and level.session.state == RunSession.State.FINISHED, "the water catches the hero on the disk")
	await close(level)

func _test_sea() -> void:
	var stage := (load("res://scenes/levels/ferry.tres") as CourseStage).duplicate() as CourseStage
	stage.stars = PackedVector2Array([Vector2(270, 60)])
	var level := open(stage)
	check(not level.diorama.projection_canvas.goals.lamp.is_finite(), "without a lighthouse there is no ray")
	await wait(200)
	check(level.session.state == RunSession.State.RUNNING and level.player.is_on_floor(), "the quay stands above the sea")
	level.player.position = Vector2(5, 500)
	await wait(40)
	check(level.session.end_reason == RunSession.EndReason.FLOOD and level.session.elapsed < 4.5, "the sea does not wait for a tide")
	await close(level)

func _test_shade() -> void:
	var stage := (load("res://scenes/levels/sitting.tres") as CourseStage).duplicate() as CourseStage
	stage.stars = PackedVector2Array([Vector2(284, 566), Vector2(415, 245)])
	var level := open(stage)
	await wait(40)
	check(is_equal_approx(level.session.star_opacity(0), RunSession.SHADED_OPACITY), "an egg under the hen is dim")
	check(level.session.star_opacity(2) == 1.0, "an egg in the open is bright")
	var bale := level.field.rectangles[-1]
	check(level.field.covers(bale.get_center(), 10.0) and not level.field.covers(Vector2(bale.get_center().x, bale.position.y + 4.0), 10.0), "a shadow covers its middle, not its edge")
	await close(level)
