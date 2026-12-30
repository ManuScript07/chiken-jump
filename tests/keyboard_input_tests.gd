extends SceneTree

const CYRILLIC := {KEY_A: 0x0424, KEY_D: 0x0412, KEY_W: 0x0426}
var failures := 0
var level: ChickenLevel

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func send_key(physical: Key, logical: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = physical
	event.keycode = logical as Key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _run() -> void:
	level = load("res://scenes/main.tscn").instantiate()
	root.add_child(level)
	for i in 5:
		await physics_frame
	for cyrillic: bool in [false, true]:
		var layout := "Cyrillic" if cyrillic else "Latin"
		for key: Key in [KEY_A, KEY_D]:
			var logical: int = CYRILLIC[key] if cyrillic else key
			send_key(key, logical, true)
			check(level.hud.horizontal_input() == (1.0 if key == KEY_D else -1.0), "%s moves the cube on a %s layout" % [OS.get_keycode_string(key), layout])
			send_key(key, logical, false)
		check(level.hud.horizontal_input() == 0.0, "released keys stop the cube on a %s layout" % layout)
	send_key(KEY_W, CYRILLIC[KEY_W], true)
	await process_frame
	await process_frame
	check(level.hud.keys.jump.held, "W holds the jump key down")
	send_key(KEY_W, CYRILLIC[KEY_W], false)
	level.queue_free()
	await process_frame
	print("RESULT: ", failures, " failures")
	quit(0 if failures == 0 else 1)
