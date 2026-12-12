class_name TempoFeedbackTests
extends SceneTree
var failures := 0
var level: ChickenLevel
var pulses: Array[Vector2] = []
func _initialize() -> void:
	call_deferred("_run")
func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ",message)
	else:
		failures += 1
		printerr("FAIL: ",message)
func steps(count: int) -> void:
	for i in count:
		await physics_frame
func send_click(action: String, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = level.hud.action_rect(action).get_center()
	event.pressed = pressed
	root.push_input(event,true)
func _run() -> void:
	var run := RunSession.new()
	run.start(PackedVector2Array([Vector2.ZERO,Vector2.ONE]))
	run.tick(19)
	check(run.remaining==1,"full bar lasts exactly 20 seconds")
	run.collect(0)
	check(run.remaining==2.5,"a late pickup buys only 1.5 seconds")
	run.tick(2.5)
	check(run.state==RunSession.State.FINISHED,"insufficient collection exhausts the bar")
	level = load("res://scenes/main.tscn").instantiate()
	root.add_child(level)
	level.feedback.pulse_requested.connect(func(duration: int, strength: float) -> void: pulses.append(Vector2(duration,strength)))
	await steps(3)
	send_click("pause", true)
	var pause_key: SculptedKey = level.hud.keys.pause
	check(pause_key.pressure == 1.0,"the pause key fully depresses on contact")
	check(paused and level.session.state==RunSession.State.PAUSED,"pause takes effect before the button is released")
	check(level.feedback.button.stream == GameFeedback.PRESS_SOUND and pulses.size()==1 and pulses[0].x==22,"pause selects the press sound and requests a short tactile click")
	if AudioServer.get_driver_name() != "Dummy":
		check(level.feedback.button.playing, "pause audio starts on press")
	var elapsed := level.session.elapsed
	var projection := level.diorama.projection_canvas
	var paused_star_clock := projection.star_clock
	await steps(15)
	check(pause_key.pressure == 1.0,"the pause key stays down while held in the pause menu")
	check(level.session.elapsed==elapsed,"paused time does not consume the shorter budget")
	check(projection.star_clock == paused_star_clock, "paused stars hold their visual pose")
	send_click("pause", false)
	await steps(6)
	check(pause_key.pressure == 0.0 and paused and pulses.size()==1,"releasing pause raises the key without activating it again")
	send_click("pause", true)
	check(not paused,"the same pause button resumes the run")
	send_click("pause", false)
	var count := pulses.size()
	level.session.collect(0)
	check(pulses.size()==count+1 and pulses.back().x>pulses[0].x and pulses.back().y>pulses[0].y,"star collection requests a stronger and longer tactile pulse")
	check(projection.pickups.size() == 1, "collecting a star adds one visual burst")
	await steps(30)
	check(projection.pickups.is_empty(), "the visual burst expires")
	level.restart()
	level.player.enabled = false
	var previous := level.field.angular_velocity
	var max_step := 0.0
	for i in 570:
		await physics_frame
		max_step = maxf(max_step,absf(level.field.angular_velocity-previous))
		previous = level.field.angular_velocity
	check(level.session.waves_completed==0 and level.rotation_phase==2 and level.field.target_angular_velocity<0,"acceleration and reversal occur on the clock without collecting a wave")
	check(max_step<=ShadowField.ANGULAR_ACCELERATION/60.0+0.0001,"faster rotation still changes speed continuously")
	level.session.finish(RunSession.EndReason.TIME)
	check(not level.hud.keys.pause.visible,"game over does not show a pause control that cannot act")
	var preset := ConfigFile.new()
	check(preset.load("res://export_presets.cfg")==OK and not preset.get_value("preset.0.options","permissions/vibrate",false),"Android preset uses system haptics without requesting motor vibration permission")
	print("RESULT: ",failures," failures")
	quit(0 if failures==0 else 1)
