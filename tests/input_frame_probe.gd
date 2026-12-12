extends SceneTree
# Diagnostic only. Run graphically at --fixed-fps 60 --disable-vsync.
# Compare identical hardware, renderer, window size and power settings.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var level := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	level.record = ArcadeRecord.new("user://frame-probe-%d.cfg" % OS.get_process_id())
	root.add_child(level)
	level.session.start(PackedVector2Array(), true, true)
	level.field.running = false
	var samples := {"idle": [], "jump": [], "takeoff": [], "collect": [], "counter": []}
	var jumps := PackedInt32Array()
	level.player.jumped.connect(func(_air: bool) -> void: jumps.append(Engine.get_process_frames()))
	var previous := Time.get_ticks_usec()
	var last_score := ""
	var last_score_frame := -1
	for frame in 660:
		var action := "idle"
		var beat := frame % 56
		if beat == 0:
			level.hud._activate("jump")
			action = "jump"
		if beat == 16:
			level.session.collect_scheduled_star(frame, Vector2(220, 320))
			action = "collect"
		var previous_jumps := jumps.size()
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if last_score != level.hud.score_view.value:
			last_score_frame = frame
			last_score = level.hud.score_view.value
		if last_score_frame == frame or last_score_frame + 1 == frame:
			action = "counter"
		if frame >= 56:
			var duration := (now - previous) / 1000.0
			samples[action].append(duration)
			if jumps.size() > previous_jumps:
				samples.takeoff.append(duration)
		previous = now
	for action: String in samples:
		var times: Array = samples[action]
		times.sort()
		if not times.is_empty():
			print("FRAME ", action, " n=", times.size(), " median=", times[times.size()/2], " p90=", times[floori(times.size()*0.9)], " max=", times.back())
	print("JUMPS ", jumps.size(), " PICKUPS ", level.session.total_stars)
	var valid: bool = jumps.size() >= 11 and level.session.total_stars == 12 and samples.counter.size() >= 20
	DirAccess.remove_absolute(ProjectSettings.globalize_path(level.record.file_path))
	level.queue_free()
	await process_frame
	quit(0 if valid else 1)
