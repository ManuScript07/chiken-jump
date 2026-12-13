extends SceneTree

# Replay the same jump cadence across ten seeded formations. Sample the
# displayed world orientation, since the rotor and the beam can oppose
# each other even when the rotor's angular velocity is perfectly smooth.
const TICKS := 3600
const JUMP_PERIOD := 107
const MIN_TURN_TICKS := 18
const DEAD_ZONE := 0.001

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var level := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	level.mode = preload("res://assets/modes/timed.tres").duplicate()
	level.mode.arcade = preload("res://assets/modes/arcade.tres")
	level.arcade_order = ArcadeOrder.new(221)
	root.add_child(level)
	# Drive the director explicitly to isolate motion from the countdown.
	level.set_physics_process(false)
	level.feedback.sounds_enabled = false
	level.feedback.haptics_enabled = false
	var field := level.field
	var beam := level.diorama.installation.get_node("WoodenStick") as Node3D
	var renderer := DisplayServer.get_name() != "headless"
	var sample := RenderingServer.frame_post_draw if renderer else physics_frame
	for tick in 45:
		await sample
	var previous := _yaw(beam)
	var direction := 0
	var last_turn := -MIN_TURN_TICKS
	var short_turns := 0
	var phase := 0
	var beat := roundi(level.mode.arcade.beat_time * Engine.physics_ticks_per_second)
	for tick in TICKS:
		if tick % JUMP_PERIOD == 0:
			level.player.request_jump()
		if tick % beat == 0:
			phase += 1
			level.arcade.advance_formation(phase, field.arcade_rig)
			field.set_rotation_target(level.arcade.rotation_target(phase))
		await sample
		var current := _yaw(beam)
		var step := angle_difference(previous, current)
		previous = current
		if absf(step) > DEAD_ZONE and int(signf(step)) != direction:
			if tick - last_turn < MIN_TURN_TICKS:
				short_turns += 1
			direction = int(signf(step))
			last_turn = tick
	var ok := short_turns == 0 and last_turn > 0 and level.arcade.section == 10
	print("PASS: " if ok else "FAIL: ", "short reversals=", short_turns, " sections=", level.arcade.section)
	level.queue_free()
	await process_frame
	quit(0 if ok else 1)

func _yaw(beam: Node3D) -> float:
	var axis := beam.global_basis.x
	return atan2(-axis.z, axis.x)
