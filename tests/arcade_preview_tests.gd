extends SceneTree

var failures := 0
var level: ChickenLevel
var capture := false

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func wait_for_warning(limit: int) -> void:
	for i in limit:
		if not level.bombs.active.is_empty():
			return
		await physics_frame

func shot(label: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/arcade-%s-%d.png" % [label, root.size.y])

func _run() -> void:
	capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	TranslationServer.set_locale("ru")
	var app := load("res://scenes/arcade_preview.tscn").instantiate() as GameEntry
	var path := "user://arcade-playtest-%d" % OS.get_process_id()
	app.record = ArcadeRecord.new(path + ".record")
	app.progress = CourseProgress.new(path + ".progress")
	app.options = PlayerOptions.new(path + ".options")
	root.add_child(app)
	await frames(105)
	app._show_menu()
	await frames(28)
	app._open_modes()
	await frames(28)
	app._choose_mode(0)
	level = app.level
	var session := level.session
	var rules := level.mode.arcade
	check(rules != null and level.arcade != null and rules.waves.size() == 3, "preview uses three wave palettes")
	check((load("res://assets/modes/timed.tres") as RunMode).arcade == null, "preview leaves the classic mode intact")
	var room := level.diorama
	var wall := room.room_wall.material_override as ShaderMaterial
	var floor_surface := room.room_floor.material_override as ShaderMaterial
	var setup := room.installation
	var active_music := app.music.get_stream_playback() if app.music.playing else null
	await frames(45)
	await shot("start")
	for n in rules.waves.size():
		for i in session.targets.size():
			# Wait for a phased star rather than counting a transparent pickup.
			for tick in 240:
				if session.collect(i) or session.collected[i]:
					break
				await physics_frame
		await frames(96)
		var pattern := rules.wave(n)
		check(session.wave_index == n + 1 and session.targets.size() == pattern.lanes.size(), "target arrangement %d" % n)
		check(pattern.wall_color.is_equal_approx(wall.get_shader_parameter("base_color")) and pattern.floor_color.is_equal_approx(floor_surface.get_shader_parameter("base_color")), "room palette %d matches wave" % n)
		await shot("wave%d" % n)
	level.restart()
	await frames(5)
	check(session.total_stars == 0 and level.mode.wall_color.is_equal_approx(wall.get_shader_parameter("base_color")), "restart restores initial colors")
	var transitions: Array[int] = []
	session.hard_started.connect(func() -> void: transitions.append(1))
	session.remaining = 0.001
	session.targets[0] = level.player.position
	await frames(1)
	check(session.total_stars == 1 and not session.hard and session.remaining > 1.4, "pickup on the last tick beats the deadline")
	var before := level.player.position
	var angle := level.field.angle
	session.remaining = 0.001
	await frames(2)
	check(transitions.size() == 1 and session.total_stars == 1 and session.hard and session.timed and not session.has_countdown(), "one hard transition without resetting the score")
	check(level.player.position.distance_to(before) < 3 and absf(level.field.angle - angle) < 0.03 and room.installation == setup, "continuous scene, player and support")
	if active_music != null:
		check(app.music.get_stream_playback() == active_music and level.feedback.transition.playing, "the music continues under the hard cue")
	check(level.hud.meter_view.visible and level.hud.stage_hint.visible, "hard starts with a hint and a fading meter")
	await frames(40)
	check(not level.hud.meter_view.visible and level.hud.score_view.visible and not level.hud.menu.visible, "score stays and timer disappears")
	await shot("hard")
	var bank := app.progress.stars
	session.collect(1)
	check(session.total_stars == 2 and session.remaining == 0.0 and app.progress.stars == bank + 1, "hard pickups count once with no bonus time")
	await wait_for_warning(180)
	check(level.bombs.active.size() == 1, "one warning targets the idle player")
	if not level.bombs.active.is_empty():
		var drop := level.bombs.active[0]
		await frames(29)
		await shot("warning")
		var age := drop.age
		var point := drop.wall_point
		session.pause()
		await frames(40)
		check(drop.age == age and not drop.armed and level.hud.menu.visible, "pause freezes the warning")
		session.resume()
		session.collect(2)
		await frames(46)
		check(level.bombs.active.has(drop) and session.wave_index == 1 and not level.hud.meter_view.visible, "a new wave preserves the drop and never restores the timer")
		check(drop.armed and drop.wall_point.y > point.y and drop.wall_point.x == point.x, "warning becomes a vertical fall with fixed aim")
		await shot("drop")
		for i in 100:
			if session.state == RunSession.State.FINISHED:
				break
			await physics_frame
		check(is_instance_valid(drop) and drop.model_meshes[0].get_surface_override_material(0) == null, "hard explosion reuses opaque materials")
		await frames(48)
		check(session.state == RunSession.State.FINISHED and session.end_reason == RunSession.EndReason.BOMB and level.hud.menu.visible, "standing still ends in one explosion and one result")
		check(level.bombs.active.is_empty() and transitions.size() == 1, "the threat retires and hard starts once")
		await shot("result")
	level.restart()
	await frames(6)
	check(not session.hard and session.has_countdown() and session.remaining > 19 and level.hud.meter_view.visible, "restart leaves hard")
	session.remaining = 0.001
	level.player.position = Vector2(-60, 750)
	await frames(2)
	check(session.end_reason == RunSession.EndReason.FALL and transitions.size() == 1, "a lethal fall beats hard on the same tick")
	level.restart()
	# Allow the director to wait for an open lane beside the starting platform.
	await frames(1206)
	check(session.hard and transitions.size() == 2 and session.state == RunSession.State.RUNNING, "natural timeout starts hard at 20 seconds")
	await frames(474)
	check(session.end_reason == RunSession.EndReason.BOMB and session.state == RunSession.State.FINISHED and transitions.size() == 2, "idle play ends after a safe lane opens")
	level.restart()
	await frames(4)
	session.remaining = 0.001
	await frames(2)
	await wait_for_warning(180)
	if level.bombs.active.size() == 1:
		var incoming := level.bombs.active[0]
		var target := incoming.anchor_point
		await frames(18)
		level.hud.touch_actions[7] = "right"
		await frames(16)
		level.hud.touch_actions.erase(7)
		check(incoming.anchor_point == target and level.player.position.x > target.x + 34, "a short press escapes the locked lane")
		await frames(117)
		check(session.state == RunSession.State.RUNNING and level.bombs.active.is_empty(), "dodged drop retires without ending the run")
		await wait_for_warning(300)
		check(level.bombs.active.size() == 1 and level.bombs.active[0].drop_speed > rules.drop_speed.x, "a subsequent drop accelerates without a pickup")
	else:
		check(false, "first warning is reachable in the dodge test")
	check(app.record.best == 9 and ArcadeRecord.new(path + ".record").best == 9, "previous best survives hard and restart")
	paused = false
	app.music.stop()
	app.queue_free()
	await frames(12)
	for suffix in [".record", ".progress"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("RESULT: ", failures, " failures")
	quit(0 if failures == 0 else 1)
