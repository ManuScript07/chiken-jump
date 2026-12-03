extends SceneTree

const LEVEL := preload("res://scenes/main.tscn")
const BOMB_FIELD := preload("res://scenes/bomb_field.tscn")
const TIMED := preload("res://assets/modes/timed.tres")
const COURSE := preload("res://assets/modes/course.tres")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func _run() -> void:
	_test_spawns()
	await _test_contact(TIMED)
	await _test_contact(COURSE)
	print("RESULT: ", failures, " failures")
	quit(0 if failures == 0 else 1)

func _test_spawns() -> void:
	var field := BOMB_FIELD.instantiate() as BombField
	root.add_child(field)
	var pattern := BombPattern.new()
	pattern.opening_lanes = PackedFloat32Array([40, 175, 300])
	pattern.surprise_lanes = PackedFloat32Array([466])
	pattern.surprise_delay = Vector2.ONE
	var player := Rect2(Vector2(25, 527), Vector2(30, 30))
	var goals := PackedVector2Array([Vector2(175, 542)])
	var platforms: Array[PackedVector2Array] = []
	field.begin_wave(pattern)
	field.advance(0.10, player, goals, platforms)
	check(field.active.size() == 1 and field.active[0].wall_point == Vector2(300, 542), "the opening bomb rejects the player's space and nearby stars")
	if field.active.size() != 1:
		field.queue_free()
		return
	var bomb := field.active[0]
	check(bomb.model.find_children("*", "MeshInstance3D", true, false).size() >= 3, "a placed bomb instantiates its authored model and wick")
	var overlapping := Rect2(bomb.wall_point - Vector2(15, 15), Vector2(30, 30))
	check(field.advance(0.40, overlapping, goals, platforms) == null and not bomb.armed, "a bomb waits for the player to leave its spawn before it arms")
	field.advance(0.49, player, goals, platforms)
	check(bomb.armed and field.active.size() == 1, "the bomb arms before the surprise spawn is due")
	check(field.advance(0.02, overlapping, goals, platforms) == bomb and field.active.size() == 2, "the delayed bomb appears and an armed body makes contact")
	field.begin_wave(null)
	check(field.active.is_empty() and not bomb.visible, "a new wave removes the old bombs immediately")
	field.queue_free()

func _test_contact(mode: RunMode) -> void:
	var label := "timed" if mode.is_timed() else "course"
	var level := LEVEL.instantiate() as ChickenLevel
	level.mode = mode
	root.add_child(level)
	var pulses: Array[Vector2] = []
	level.feedback.pulse_requested.connect(func(duration: int, strength: float) -> void: pulses.append(Vector2(duration, strength)))
	await _steps(2)
	check(level.bombs.active.size() == 1, "%s begins with a 3D bomb alongside the stars" % label)
	if level.bombs.active.size() != 1:
		level.queue_free()
		await process_frame
		return
	var bomb := level.bombs.active[0]
	await _steps(30)
	level.player.enabled = false
	level.player.position = bomb.wall_point
	await _steps(2)
	check(level.session.state == RunSession.State.FINISHED and level.session.end_reason == RunSession.EndReason.BOMB, "%s contact ends the run" % label)
	check(paused and level.bombs.active.is_empty() and not level.player.visible, "%s contact freezes the run and clears its bombs" % label)
	check(level.hud.bomb_burst.visible and not level.hud.menu.visible, "the burst plays before the result menu")
	check(pulses == [Vector2(75, 1.0)] and level.feedback.explosion.stream is AudioStreamWAV, "one explosion requests its sound and tactile cue")
	await _steps(34)
	check(level.hud.menu.visible and level.hud.menu.heading_key == &"BOMB_HIT", "the burst leads to the localized explosion result")
	level.hud._activate("jump")
	await _steps(2)
	check(not paused and level.session.state == RunSession.State.RUNNING and level.bombs.active.size() == 1, "restart begins a fresh run and bomb layout")
	paused = false
	level.queue_free()
	await process_frame

func _steps(count: int) -> void:
	for i in count:
		await physics_frame
