class_name ArcadeWalkthrough
extends SceneTree
## Plays the endless mode like a person and prints how often each formation ends
## a run. Without names it plays the usual shuffle, with names every formation
## alone. The names are the resource ids in assets/modes/arcade.tres.
##
##   godot --headless --path . --fixed-fps 60 --script res://tests/arcade_walkthrough.gd -- Harbor Gate --runs=12
##
## --hard starts hard at once, --seconds=40 limits a run, --seed=7 repeats it.

const RULES := preload("res://assets/modes/arcade.tres")
var runs := 8
var seconds := 40
var first_seed := 7
var hard := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var names := PackedStringArray()
	for argument in OS.get_cmdline_user_args():
		var value := argument.get_slice("=", 1)
		match argument.get_slice("=", 0):
			"--runs": runs = value.to_int()
			"--seconds": seconds = value.to_int()
			"--seed": first_seed = value.to_int()
			"--hard": hard = true
			_: names.append(argument)
	if names.is_empty():
		await _measure("shuffle", RULES)
	for wanted in names:
		var shape := _find(wanted)
		if shape == null:
			printerr("FAIL: no formation ", wanted)
			quit(1)
			return
		await _measure(wanted, _only(shape))
	quit()

func _name(shape: ArcadeFormation) -> String:
	return shape.resource_path.get_slice("::", 1) if shape != null else "opening"

func _find(wanted: String) -> ArcadeFormation:
	for shape in RULES.formations + RULES.hard_formations:
		if _name(shape) == wanted:
			return shape
	return null

func _only(shape: ArcadeFormation) -> ArcadeRules:
	var profile := RULES.duplicate() as ArcadeRules
	var alone: Array[ArcadeFormation] = [shape]
	if hard:
		profile.hard_formations = alone
	else:
		profile.formations = alone
	return profile

func _measure(title: String, rules: ArcadeRules) -> void:
	var spent: Dictionary[String, float] = {}
	var ends: Dictionary[String, int] = {}
	var losses: Dictionary[String, int] = {}
	var times: Array[float] = []
	var stars: Array[int] = []
	for n in runs:
		var level := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
		level.mode = (load("res://assets/modes/timed.tres") as RunMode).duplicate()
		level.mode.arcade = rules
		level.arcade_order = ArcadeOrder.new(first_seed + n)
		root.add_child(level)
		level.bombs.repeat(first_seed + n)
		var pilot := StagePilot.new(level, first_seed + n * 13)
		var session := level.session
		for tick in seconds * Engine.physics_ticks_per_second:
			await physics_frame
			if session.state != RunSession.State.RUNNING:
				break
			# Without a countdown every formation gets the same time.
			if not session.hard:
				session.remaining = 0.001 if hard else RunSession.DURATION
			var where := _name(level.arcade.current_shape)
			spent[where] = spent.get(where, 0.0) + 1.0 / Engine.physics_ticks_per_second
			pilot.play()
		if session.state == RunSession.State.FINISHED:
			var where := _name(level.arcade.current_shape)
			ends[where] = ends.get(where, 0) + 1
			var reason: String = RunSession.EndReason.keys()[session.end_reason]
			losses[reason] = losses.get(reason, 0) + 1
		times.append(snappedf(session.elapsed, 0.1))
		stars.append(session.total_stars)
		paused = false
		level.queue_free()
		await process_frame
	times.sort()
	stars.sort()
	for where in spent:
		print("ARCADE %s %s: %.1f losses a minute in %d s" % [title, where, ends.get(where, 0) / spent[where] * 60.0, roundi(spent[where])])
	print("ARCADE %s: middle run %.1f s, %d stars, losses %s" % [title, times[times.size() / 2], stars[stars.size() / 2], losses])
