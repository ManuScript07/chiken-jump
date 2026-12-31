extends SceneTree

const THEME := MusicPlayer.MENU
const SAMPLE_SECONDS := 126.0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var room := FrontRoom.new()
	root.add_child(room)
	room.set_showcase(true)
	var pilot := room.pilot
	var previous := pilot.player.position
	var supports := {}
	var visits_before_loop := 0
	var visits_after_loop := 0
	var last_route := pilot.route_index
	var largest_step := 0.0
	var lowest_y := 0.0
	var rotation_reversals := 0
	var previous_direction := 1.0
	var loop_seconds := THEME.stream.get_length()
	for tick in int(SAMPLE_SECONDS * 60.0):
		var time := tick / 60.0
		var loops := floori(time / loop_seconds)
		room.advance_intro(loops * THEME.beats + THEME.position(fposmod(time, loop_seconds)), THEME.beats_per_phrase)
		await physics_frame
		var point := pilot.player.position
		largest_step = maxf(largest_step, point.distance_to(previous))
		lowest_y = maxf(lowest_y, point.y)
		previous = point
		if pilot.player.is_on_floor():
			var index := pilot.field.platform_bodies.find(pilot.player.support)
			if index >= 0:
				supports[pilot.field.pieces[index].id] = true
		if pilot.route_index != last_route:
			visits_before_loop += int(time < loop_seconds)
			visits_after_loop += int(time >= 2.0 * loop_seconds)
			last_route = pilot.route_index
		var direction := signf(pilot.field.target_angular_velocity)
		if direction != previous_direction:
			rotation_reversals += 1
			previous_direction = direction
	var passed := supports.has_all(["BeigeCube", "WoodenStick", "RoundedRoof"])
	passed = passed and largest_step < 30.0 and lowest_y < LevelDesign.WALL_ORIGIN.y
	passed = passed and visits_before_loop >= 8 and visits_after_loop >= 3
	passed = passed and rotation_reversals >= 20
	print("Supports: ", supports.keys(), " largest position step: ", largest_step)
	print("RESULT: ", 0 if passed else 1, " failures")
	room.queue_free()
	await process_frame
	quit(0 if passed else 1)
